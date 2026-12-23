// Сборка каталога HisBible. Запускается из корня репозитория.
//
// Прогон каталога:
//   dart run catalog_builder:build [--csv <путь или адрес>] [--limit <N>]
//       [--deadline <минуты>] [--rebuild <id>]...
//       [--rebuild-before <YYYY-MM-DD>] [--allow-mass-withdrawal] [--dry-run]
//       [--work <каталог>]
// Таблица переводов по умолчанию —
// https://ebible.org/Scriptures/translations.csv. Читает `index/index.json`,
// `sources/sources.lock.json`, `sources/pending-deletions.json`,
// `sources/crosswire.lock.json`, `sources/commentaries.lock.json`,
// `sources/editions.lock.json`,
// `overrides.json`, `fonts/fonts.lock.json` (нет файла — пусто) и издания
// из `editions/`. Сначала
// удаляет файлы из `sources/pending-deletions.json`, записанные прошлым
// прогоном, потом собирает модули через `runCatalogBuild`, выкладывает их
// через `gh release` и пишет `index/index.json`,
// `sources/sources.lock.json`, `sources/pending-deletions.json` — файлы
// выпусков, на которые новый указатель больше не ссылается, их удалит
// следующий прогон, — `sources/editions.lock.json` и `out/report.md`.
// Издания из `editions/<id>/` идут первыми и в `--limit` не считаются;
// строка таблицы переводов с id издания не берётся. Издание
// пересобирается, когда его отпечаток не тот, что в
// `sources/editions.lock.json`, когда его запись в указателе ещё не из
// издания, или по `--rebuild` и `--rebuild-before`; версия — дата прогона,
// а если дата прежней версии та же или позже — её следующая правка.
// Несобранное или нечитаемое издание оставляет прежнюю запись.
// Толкования из `sources/commentaries.lock.json` идут за изданиями по тем же
// правилам: отпечаток — sha256 архива, версия — версия архива или следующая
// правка прежней.
// Модули толкований CrossWire из `sources/crosswire.lock.json` (id
// `crosswire-<модуль строчными>`) идут первыми и в `--limit`
// не считаются: архив качается с CrossWire и сверяется с записью; другой
// архив — неудача модуля, прежняя запись остаётся; новый архив принимает
// только `--crosswire <модуль> <out.hb> --accept-new-source`.
// `--limit` — не больше N сборок переводов; пустое значение — без предела.
// `--deadline` — через столько минут от запуска новые переводы не берутся.
// `--rebuild <id>` (можно повторять) — пересобрать модуль перевода или
// CrossWire, даже если его `UpdateDate` или архив не изменился,
// и выпустить следующей правкой версии: `<дата>.1`, `<дата>.2`…; исходник
// перевода — своя копия из `sources/sources.lock.json`. `--rebuild-before <дата>` — то же для взятых
// переводов, чей модуль собран раньше даты (по выпуску `build-<дата>`
// в адресе): после явных `--rebuild` и новых, в пределах `--limit` и срока;
// не дошедшие не считаются ошибкой, тот же ключ в следующем прогоне
// продолжает с них. `--allow-mass-withdrawal` — отозвать
// модули, даже если их больше предела массового отзыва. Прогон, который
// отказался от отзыва, не собрал id из `--rebuild` или издание, пишет свои
// файлы как обычно и выходит с кодом 3. `--dry-run` ничего не выкладывает
// и не удаляет и пишет те же пять файлов в `out/dry-run/`. Скачанные архивы
// и собранные модули лежат в `--work`, по умолчанию `out/work`;
// в настоящем прогоне архив удаляется после сборки, модуль — после
// выкладки, `--dry-run` их оставляет.
//
// Удаление файлов из списка вручную:
//   dart run catalog_builder:build --apply-deletions <deletions.json>
//
// Один модуль:
//   dart run catalog_builder:build --one <zip> --csv <translations.csv>
//       [--out <file>]
// Перевод ищется в `translations.csv` по имени архива:
// `<translationId>_usfm.zip` или `<translationId>-<UpdateDate>_usfm.zip`.
// Без `--out` модуль `<translationId>-<UpdateDate>.hb` пишется рядом
// с архивом.
//
// Встроенный модуль перекрёстных ссылок OpenBible.info:
//   dart run catalog_builder:build --openbible <out.hb> [--accept-new-source]
// Качает https://a.openbible.info/data/cross-references.zip, сверяет его
// sha256 с `sources/openbible.lock.json` (первый прогон пишет файл; другой
// архив — ошибка, принять его — `--accept-new-source`), берёт из архива
// `cross_references.txt` и пишет модуль ссылок в `<out.hb>`. Версия модуля —
// дата `Last-Modified` архива. Ничего не выкладывает.
//
// Модуль толкований CrossWire:
//   dart run catalog_builder:build --crosswire <модуль> <out.hb>
//       [--accept-new-source]
// Модули — Clarke и KD. Качает
// https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/<модуль>.zip,
// сверяет его sha256 с записью модуля в `sources/crosswire.lock.json` (первый
// прогон модуля пишет её; другой архив — ошибка, принять его —
// `--accept-new-source`; записи других модулей не меняются), читает из архива
// в памяти `.conf` и файлы zCom или zCom4 и пишет модуль толкований
// в `<out.hb>`: разметка OSIS — в HTML, введения из записи стиха 1 — статьями
// к книге и главе. Версия модуля — `SwordVersionDate` из `.conf`. Печатает
// число толкований и статей. Ничего не выкладывает.
//
// Модуль из архива толкования:
//   dart run catalog_builder:build --commentary <zip> <out.hb>
// Архив — `commentary.json` и `<КОД>.jsonl` на книгу. Собирает модуль
// толкований в `<out.hb>` и печатает итог. Статья к месту, которого нет
// в нумерации архива, лишний тег, ссылка в никуда или число статей
// не то, что в `commentary.json`, — модуль не пишется: причины и код 1.
// Ничего не выкладывает.
//
// Выкладка архива толкования:
//   dart run catalog_builder:build --publish-commentary <zip> [--dry-run]
// Собирает из архива модуль для проверки, выкладывает архив в выпуск
// `commentaries` через `gh release` и пишет его в
// `sources/commentaries.lock.json`, а прежний архив —
// в `sources/pending-deletions.json`. Другой архив под тем же именем
// не заменяет: нужна новая версия. Модуль собирает прогон каталога.
//
// Закончено ли изъятие книг из толкования:
//   dart run catalog_builder:build --check-withdrawal <id>
// Только читает: прежние адреса модуля и архивов из истории git отвечают
// 404, в выпусках нет других файлов этого id, а в нынешних нет изъятых книг.
// Не закончено — что осталось и код 1.
//
// Модуль из издания:
//   dart run catalog_builder:build --edition <папка издания> <out.hb>
// Собирает модуль Библии из `editions/<id>/` в `<out.hb>` и печатает итог:
// стихи, книги, замены написания, ссылки, схемы нумерации, затем
// предупреждения. Модуль, который потерял бы текст, оставил бы разметку
// или разошёлся бы с числом `\v`, не пишется: причины и код 1. Ничего
// не выкладывает.
//
// Код выхода: 0 — готово, 1 — не собрано или не всё удалено, 3 — файлы
// прогона записаны, но массовый отзыв отклонён, `--rebuild` или издание
// не собраны, 64 — неверные аргументы.

import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';

Future<void> main(List<String> args) async {
  exitCode = await runBuildCli(args);
}
