"""Собирает lib/src/versification/greek_order_vrs.dart из таблиц этой папки
и lib/src/versification/vulgate_vrs.dart из таблиц tool/vulgate,
а dutch_vrs.dart — из таблиц tool/dutch.

Запуск из packages/hisbible_format:

    python3 tool/greek_order/generate.py           # записать файлы
    python3 tool/greek_order/generate.py --check   # сверить файлы с таблицами

    python3 tool/greek_order/generate.py --lines <таблица.tsv> [<код>:<глава>]

Последнее печатает строки `.vrs` одной таблицы — так собраны строки Послания
Иеремии и 3 Ездры в eng_deutero_vrs.dart и rso_deutero_vrs.dart; второй
аргумент ставит слева другую книгу и главу (Варух 6).

Порядок строк важен: у стиха действует первая строка, где он слева, а обратно
— первая, где он справа. Поэтому сначала идут места без скобок, потом все
в круглых и лишь затем все в квадратных. Место в квадратных скобках пишется через `~`: текста
его в греческом нет, стих его только открывает.
"""

import re
import sys
from pathlib import Path

HERE = Path(__file__).parent
LIB = HERE.parent.parent / 'lib/src/versification'
TARGET = LIB / 'greek_order_vrs.dart'
VULGATE = HERE.parent / 'vulgate'
VULGATE_TARGET = LIB / 'vulgate_vrs.dart'
DUTCH = HERE.parent / 'dutch'
DUTCH_TARGET = LIB / 'dutch_vrs.dart'
# S3Y и BEL — раньше DAN: место Песни трёх отроков и Вила — в их книгах, а
# в Данииле его ищут отдельно (`fromCanonical`, within). Одна схема может
# держать и книгу, и главу Даниила: это разные издания.
BOOKS = [
    'GEN', 'EXO', 'LEV', 'NUM', 'DEU', 'JOS', '1SA', '1KI', 'EZR', 'NEH',
    'JOB', 'PSA', 'PRO', 'ISA', 'JER', 'LAM', 'EZK', 'HOS', 'HAG', 'ZEC', 'S3Y',
    'BEL', 'DAN', 'TOB', 'JDT', 'WIS', 'SIR', '1ES', '2MA', 'LJE', 'BAR', 'JHN',
    'ROM',
]
# Послание Иеремии хорватский и сербский переводы держат шестой главой Варуха,
# а стихи считают так же: код → таблица и глава, под которой она стоит.
SAME = {'BAR': ('LJE', 6)}
VULGATE_BOOKS = [
    'EXO', 'NUM', 'EST', 'ISA', 'HOS', 'DAN', 'TOB', 'JDT', 'SIR', 'BAR',
    '1TH', '2TH',
]
DUTCH_BOOKS = [
    'TOB', 'JDT', 'ESG', 'WIS', 'SIR', 'BAR', 'S3Y', 'BEL', '1MA', '3MA',
    '1ES', '2ES', 'MAN',
]
# Книги, где главы `greek` и `greekalt` — разные издания: главы 30–36
# Септуагинты делили бы места KJV с главами Crampon, и обратно стих вёл бы
# в главу, которой у издания в этой схеме нет. То же с Притч 31: у греческой
# каталога этой главы нет, а у Брентона её конец — под своими номерами.
ALT_ALONE = {'SIR', 'PRO'}
# Последние стихи глав в изданиях: по ним приложение узнаёт конец главы. Глава,
# которой здесь нет, кончается последним стихом своей таблицы.
LENGTHS = {
    'EXO': {36: 38, 37: 21, 38: 27, 39: 23, 40: 38},
    'NUM': {1: 54, 25: 18, 26: 65},
    'JOS': {24: 34},
    '1KI': {7: 50, 11: 43, 20: 29, 21: 43},
    'EZK': {7: 27},
    'DAN': {3: 97},
    'TOB': {7: 17, 10: 13, 11: 19},
    '1ES': {2: 26},
    'S3Y': {1: 67},
    'LJE': {1: 72},
    'BAR': {6: 72},
}
ALT_LENGTHS = {
    'EXO': {**LENGTHS['EXO'], 36: 40, 40: 32},
    '1KI': {**LENGTHS['1KI'], 11: 44},
    'DAN': LENGTHS['DAN'],
    'S3Y': LENGTHS['S3Y'],
    'TOB': {10: 14, 11: 18},
}
PLACE = re.compile(r'(?:([A-Z0-9]{3}) )?(\d+):(\d+)(?:-(\d+))?')


def places(book, text):
    """Стихи списка мест: `38:4-7`, `36:24 36:26`, `BAR 6:2`."""
    found = []
    rest = PLACE.sub('', text).strip()
    if rest:
        raise ValueError(f'{book}: непонятное место «{text}»')
    for m in PLACE.finditer(text):
        first, last = int(m[3]), int(m[4] or m[3])
        if last < first:
            raise ValueError(f'{book}: обратный диапазон «{text}»')
        found += [(m[1] or book, int(m[2]), v) for v in range(first, last + 1)]
    return found


def rows(path):
    """Строки таблицы: стих, места без скобок, в круглых и в квадратных."""
    book = path.name.split('.')[0]
    for line in path.read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        cells = line.split('\t')
        if cells[1] == '-':
            continue
        left = places(book, cells[0])
        weak = places(book, ' '.join(re.findall(r'\(([^)]*)\)', cells[1])))
        absent = places(book, ' '.join(re.findall(r'\[([^]]*)\]', cells[1])))
        bare = re.sub(r'\([^)]*\)|\[[^]]*\]', '', cells[1])
        strong = places(book, bare)
        if len(left) == 1:
            yield left[0], strong, weak, absent
        elif len(left) == len(strong) and not weak and not absent:
            for verse, place in zip(left, strong):
                yield verse, [place], [], []
        else:
            raise ValueError(f'{path.name}: диапазоны разной длины: {line}')


def pairs(table):
    """Тройки «стих, место, делят ли текст» в порядке строк `.vrs`, с началами
    глав."""
    forward = {}
    inverse = {}
    found = []

    def add(a, b, linked=True):
        found.append((a, b, linked))
        forward.setdefault(a, b)
        inverse.setdefault(b, a)

    for verse, strong, _, _ in table:
        if strong:
            add(verse, strong[0])
    for verse, strong, _, _ in table:
        for place in strong[1:]:
            add(verse, place)
    # Часть текста — раньше вставок: иначе место открывалось бы на стихе,
    # где его текста нет (Иудифь 4:13).
    for verse, _, weak, _ in table:
        for place in weak:
            add(verse, place)
    for verse, _, _, absent in table:
        for place in absent:
            add(verse, place, linked=False)
    # Начало главы (стих 0) ведёт туда, где начинается её текст.
    for book, chapter in dict.fromkeys(row[0][:2] for row in table):
        start = (book, chapter, 0)
        if start not in forward and (book, chapter, 1) in forward:
            b = forward[(book, chapter, 1)]
            add(start, (*b[:2], 0) if b[2] == 1 else b)
    for book, chapter in dict.fromkeys(b[:2] for b in list(inverse)):
        start = (book, chapter, 0)
        if start not in inverse and (book, chapter, 1) in inverse:
            add(inverse[(book, chapter, 1)], start)
    return found


def vrs(found):
    """Строки `.vrs`: соседние пары подряд идущих стихов — диапазоном."""
    lines = []
    for a, b, linked in found:
        if lines:
            (a1, a2), (b1, b2), last = lines[-1]
            if (
                linked == last
                and a[:2] == a2[:2]
                and b[:2] == b2[:2]
                and a[2] == a2[2] + 1
                and b[2] == b2[2] + 1
                and a1[2]
                and b1[2]
            ):
                lines[-1] = ((a1, a), (b1, b), linked)
                continue
        lines.append(((a, a), (b, b), linked))

    def side(first, last):
        tail = '' if first == last else f'-{last[2]}'
        return f'{first[0]} {first[1]}:{first[2]}{tail}'

    return [
        f"{side(*a)} {'=' if linked else '~'} {side(*b)}"
        for a, b, linked in lines
    ]


def block(book, table, lengths):
    """Строки книги; без длин глав, если [lengths] — `None`."""
    if lengths is None:
        return vrs(pairs(table))
    ends = {}
    for (_, chapter, verse), *_ in table:
        ends[chapter] = max(verse, ends.get(chapter, 0))
    ends |= lengths
    ends = ' '.join(f'{c}:{ends[c]}' for c in sorted(ends))
    return [f'{book} {ends}', *vrs(pairs(table))]


def moved(table, code, chapter):
    """Та же таблица, но слева — другая книга и глава."""
    return [((code, chapter, a[2]), *rest) for a, *rest in table]


def generate():
    greek = []
    alt = []
    for book in BOOKS:
        source, chapter = SAME.get(book, (book, None))
        path = HERE / f'{source}.tsv'
        table = list(rows(path)) if path.exists() else []
        if chapter:
            table = moved(table, book, chapter)
        if table:
            greek += block(book, table, LENGTHS.get(book, {}))
        path = HERE / f'{book}.alt.tsv'
        if path.exists():
            own = list(rows(path))
            chapters = {row[0][1] for row in own}
            rest = [] if book in ALT_ALONE else [
                row for row in table if row[0][1] not in chapters
            ]
            alt += block(book, own + rest, ALT_LENGTHS.get(book, {}))
    return '\n'.join([
        '// Собрано `tool/greek_order/generate.py` из таблиц',
        '// `tool/greek_order/<КНИГА>.tsv`; руками не править. Слева место',
        '// греческого порядка, справа — сразу каноническое (`eng`),',
        '// а не еврейское, как в файлах SIL.',
        '',
        '/// Таблица схемы `greek`.',
        "const String greekOrderVrs = '''",
        *greek,
        "''';",
        '',
        '/// Таблица схемы `greekalt`: главы с другим счётом стоят в ней вместо',
        '/// глав `greek`, остальные главы книги — те же, кроме Сираха: там только',
        '/// свои.',
        "const String greekAltOrderVrs = '''",
        *alt,
        "''';",
        '',
        '/// Третий счёт глав, у которых заняты и `greek`, и `greekalt`, — для схемы',
        '/// `lxx`, сразу в канонический: Нав 9 Септуагинты каталога и Дан 14',
        '/// хорватского перевода.',
        "const String lxxOwnVrs = '''",
        *block('JOS', list(rows(HERE / 'JOS.lxx.tsv')), {}),
        # Без длин: по ним у Даниила узнавали бы схему `lxx`.
        *block('DAN', list(rows(HERE / 'DAN.lxx.tsv')), None),
        "''';",
        '',
        '/// Таблица схемы `engalt`: главы, которые книга считает общим счётом',
        '/// или почти так, а издание поставило или разделило их стихи иначе.',
        "const String engAltVrs = '''",
        *own_chapters('engalt'),
        "''';",
        '',
        '/// Таблица схемы `engalt2`: то же для глав, у которых `engalt` занята',
        '/// другим изданием.',
        "const String engAlt2Vrs = '''",
        *own_chapters('engalt2'),
        "''';",
        '',
    ])


def own_chapters(scheme):
    """Строки таблиц `<КНИГА>.<схема>.tsv` по порядку книг [BOOKS]."""
    lines = []
    for book in BOOKS:
        path = HERE / f'{book}.{scheme}.tsv'
        if path.exists():
            lines += block(book, list(rows(path)), {})
    return lines


def vulgate():
    lines = []
    for book in VULGATE_BOOKS:
        lines += block(book, list(rows(VULGATE / f'{book}.tsv')), {})
    return '\n'.join([
        '// Собрано `tool/greek_order/generate.py` из таблиц',
        '// `tool/vulgate/<КНИГА>.tsv`; руками не править. Слева место Вульгаты,',
        '// справа — сразу каноническое (`eng`), а не еврейское, как в файлах SIL.',
        '',
        '/// Дополнение к схеме `vul`: главы, которых в `vulVrs` нет или где он',
        '/// расходится с текстом.',
        "const String vulgateVrs = '''",
        *lines,
        "''';",
        '',
    ])


def dutch():
    lines = []
    for book in DUTCH_BOOKS:
        lines += block(book, list(rows(DUTCH / f'{book}.tsv')), {})
    return '\n'.join([
        '// Собрано `tool/greek_order/generate.py` из таблиц',
        '// `tool/dutch/<КНИГА>.tsv`; руками не править. Слева место',
        '// нидерландского издания, справа — сразу каноническое (`eng`),',
        '// а не еврейское, как в файлах SIL.',
        '',
        '/// Таблица схемы `dutch`: неканонические главы OpenVertaling',
        '/// и OpenWoord.',
        "const String dutchVrs = '''",
        *lines,
        "''';",
        '',
    ])


FILES = {
    TARGET: generate,
    VULGATE_TARGET: vulgate,
    DUTCH_TARGET: dutch,
}


def main(args):
    if args[:1] == ['--lines']:
        table = list(rows(Path(args[1])))
        if len(args) > 2:
            code, chapter = args[2].split(':')
            table = moved(table, code, int(chapter))
        print('\n'.join(vrs(pairs(table))))
    elif args == ['--check']:
        for target, text in FILES.items():
            if target.read_text() != text():
                sys.exit(
                    f'{target.name}: не сходится с таблицами, собери заново'
                )
    elif not args:
        for target, text in FILES.items():
            target.write_text(text())
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
