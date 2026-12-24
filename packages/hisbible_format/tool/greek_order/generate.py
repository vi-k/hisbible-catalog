"""Собирает lib/src/versification/greek_order_vrs.dart из таблиц этой папки.

Запуск из packages/hisbible_format:

    python3 tool/greek_order/generate.py           # записать файл
    python3 tool/greek_order/generate.py --check   # сверить файл с таблицами

    python3 tool/greek_order/generate.py --lines <таблица.tsv> [<код>:<глава>]

Последнее печатает строки `.vrs` одной таблицы — так собраны строки Послания
Иеремии и 3 Ездры в eng_deutero_vrs.dart и rso_deutero_vrs.dart; второй
аргумент ставит слева другую книгу и главу (Варух 6).

Порядок строк важен: у стиха действует первая строка, где он слева, а обратно
— первая, где он справа. Поэтому сначала идут места без скобок, потом
в скобках.
"""

import re
import sys
from pathlib import Path

HERE = Path(__file__).parent
TARGET = HERE.parent.parent / 'lib/src/versification/greek_order_vrs.dart'
BOOKS = ['EXO', 'NUM', 'JOS', '1KI', 'EZK', 'TOB', '1ES', 'LJE']
# Последние стихи глав в изданиях: по ним приложение узнаёт конец главы.
LENGTHS = {
    'EXO': {36: 38, 37: 21, 38: 27, 39: 23, 40: 38},
    'NUM': {1: 54, 25: 18, 26: 65},
    'JOS': {24: 34},
    '1KI': {7: 50, 11: 43, 20: 29, 21: 43},
    'EZK': {7: 27},
    'TOB': {7: 17},
    '1ES': {2: 26},
    'LJE': {1: 72},
}
ALT_LENGTHS = {
    'EXO': {**LENGTHS['EXO'], 36: 40, 40: 32},
    '1KI': {**LENGTHS['1KI'], 11: 44},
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
    """Строки таблицы: стих, места без скобок, места в скобках."""
    book = path.name.split('.')[0]
    for line in path.read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        cells = line.split('\t')
        if cells[1] == '-':
            continue
        left = places(book, cells[0])
        weak = ' '.join(re.findall(r'\(([^)]*)\)', cells[1]))
        strong = places(book, re.sub(r'\([^)]*\)', '', cells[1]))
        weak = places(book, weak)
        if len(left) == 1:
            yield left[0], strong, weak
        elif len(left) == len(strong) and not weak:
            for verse, place in zip(left, strong):
                yield verse, [place], []
        else:
            raise ValueError(f'{path.name}: диапазоны разной длины: {line}')


def pairs(table):
    """Пары «стих — место» в порядке строк `.vrs`, с началами глав."""
    forward = {}
    inverse = {}
    found = []

    def add(a, b):
        found.append((a, b))
        forward.setdefault(a, b)
        inverse.setdefault(b, a)

    for verse, strong, weak in table:
        if strong:
            add(verse, strong[0])
    for verse, strong, weak in table:
        for place in strong[1:]:
            add(verse, place)
    for verse, strong, weak in table:
        for place in weak:
            add(verse, place)
    # Начало главы (стих 0) ведёт туда, где начинается её текст.
    for book, chapter in dict.fromkeys(a[:2] for a, _, _ in table):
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
    for a, b in found:
        if lines:
            (a1, a2), (b1, b2) = lines[-1]
            if (
                a[:2] == a2[:2]
                and b[:2] == b2[:2]
                and a[2] == a2[2] + 1
                and b[2] == b2[2] + 1
                and a1[2]
                and b1[2]
            ):
                lines[-1] = ((a1, a), (b1, b))
                continue
        lines.append(((a, a), (b, b)))

    def side(first, last):
        tail = '' if first == last else f'-{last[2]}'
        return f'{first[0]} {first[1]}:{first[2]}{tail}'

    return [f'{side(*a)} = {side(*b)}' for a, b in lines]


def block(book, table, lengths):
    ends = ' '.join(f'{c}:{v}' for c, v in lengths.items())
    return [f'{book} {ends}', *vrs(pairs(table))]


def generate():
    greek = []
    alt = []
    for book in BOOKS:
        table = list(rows(HERE / f'{book}.tsv'))
        greek += block(book, table, LENGTHS[book])
        path = HERE / f'{book}.alt.tsv'
        if path.exists():
            own = list(rows(path))
            chapters = {row[0][1] for row in own}
            rest = [row for row in table if row[0][1] not in chapters]
            alt += block(book, own + rest, ALT_LENGTHS[book])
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
        '/// глав `greek`, остальные главы книги — те же.',
        "const String greekAltOrderVrs = '''",
        *alt,
        "''';",
        '',
    ])


def main(args):
    if args[:1] == ['--lines']:
        table = list(rows(Path(args[1])))
        if len(args) > 2:
            code, chapter = args[2].split(':')
            table = [((code, int(chapter), a[2]), s, w) for a, s, w in table]
        print('\n'.join(vrs(pairs(table))))
    elif args == ['--check']:
        if TARGET.read_text() != generate():
            sys.exit(f'{TARGET.name}: не сходится с таблицами, собери заново')
    elif not args:
        TARGET.write_text(generate())
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
