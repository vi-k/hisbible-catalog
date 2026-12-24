import 'dart:convert';
import 'dart:io';

import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/fetcher.dart';
import 'package:catalog_builder/src/catalog/publisher.dart';
import 'package:catalog_builder/src/commentary/commentaries_lock.dart';
import 'package:catalog_builder/src/commentary/commentary_build.dart';
import 'package:catalog_builder/src/zip_files.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;

/// Адрес указателя, который читают приложения.
final liveIndexUrl = Uri.parse(
  'https://raw.githubusercontent.com/$catalogRepo/main/index/index.json',
);

const _indexPath = 'index/index.json';

/// Что ещё держит изъятое из толкования [id]; пусто — изъятие закончено.
///
/// Проверяется в копии репозитория [root], где отправлено всё, что нужно:
/// - приложения получают тот же указатель, что лежит в [root];
/// - каждый прежний адрес модуля и архива — из истории `index/index.json`
///   и `sources/commentaries.lock.json` в git — отвечает 404;
/// - в выпусках нет других архивов и модулей с этим id, в том числе
///   выложенных прогоном, который не дошёл до записи;
/// - нынешний архив называет изъятые книги (`withdrawn`), и ни в нём,
///   ни в нынешнем модуле нет статей этих книг и всех, которые записи
///   в истории git называли изъятыми раньше. Модуль, отозванный целиком,
///   этой части не требует.
///
/// Только читает; [run] запускает `git` и `gh`.
Future<List<String>> checkWithdrawal(
  String id, {
  required Directory root,
  required Fetcher fetcher,
  required ProcessRunner run,
}) async {
  final problems = <String>[];
  Future<String> output(String program, List<String> arguments) async {
    final result = await run(program, arguments);
    if (result.exitCode != 0) {
      throw PublishException(
        '$program ${arguments.join(' ')}: exit ${result.exitCode}: '
        '${'${result.stderr}'.trim()}',
      );
    }

    return '${result.stdout}';
  }

  Future<String> git(List<String> arguments) =>
      output('git', ['-C', root.path, ...arguments]);

  if ((await git(['rev-parse', '--is-shallow-repository'])).trim() != 'false') {
    throw const PublishException(
      'the clone is shallow: its history does not name every former file',
    );
  }

  // Строки из всей истории файла [path], которые называет [values]: адреса
  // и коды книг.
  Future<Set<String>> former(
    String path,
    Iterable<Object?> Function(Map<String, Object?> root) values,
  ) async {
    final commits = await git([
      'log',
      '--full-history',
      '--diff-filter=AM',
      '--format=%H',
      '--',
      path,
    ]);

    return {
      for (final commit in const LineSplitter().convert(commits))
        if (jsonDecode(await git(['show', '$commit:$path']))
            case final Map<String, Object?> root)
          ...values(root).whereType<String>(),
    };
  }

  // Книги, которые запись когда-либо называла изъятыми.
  final withdrawnBefore = await former(
    commentariesLockPath,
    (root) => switch (root[id]) {
      {'withdrawn': final List<Object?> codes} => codes,
      _ => const [],
    },
  );
  final known = {
    ...await former(
      _indexPath,
      (root) => switch (root['modules']) {
        final List<Object?> modules => [
          for (final module in modules)
            if (module case {'id': final String name, 'url': final Object? url}
                when name == id)
              url,
        ],
        _ => const [],
      },
    ),
    ...await former(
      commentariesLockPath,
      (root) => [if (root[id] case {'url': final Object? url}) url],
    ),
  };
  if (known.isEmpty) {
    throw PublishException('no module $id in the history of the catalog');
  }

  IndexModule? entryOf(String json) =>
      CatalogIndex.parse(json).modules
          .where((module) => module.id == id)
          .firstOrNull;
  final module = entryOf(
    File(p.join(root.path, _indexPath)).readAsStringSync(),
  );
  final live = entryOf(utf8.decode(await fetcher.get(liveIndexUrl)));
  if (live?.url != module?.url) {
    problems.add(
      'the index the apps read names ${live?.url ?? 'no module'}, this '
      'copy ${module?.url ?? 'no module'}: pull or push, wait ten minutes',
    );
  }
  final lockFile = File(p.join(root.path, commentariesLockPath));
  final source = lockFile.existsSync()
      ? parseCommentariesLock(lockFile.readAsStringSync())[id]
      : null;
  if ((module == null) != (source == null)) {
    problems.add(
      'the module is ${module == null ? 'not ' : ''}in the index, its '
      'archive is ${source == null ? 'not ' : ''}in $commentariesLockPath: '
      'run the catalog build',
    );
  }

  final current = {?module?.url, ?source?.url};
  for (final url in known.difference(current).toList()..sort()) {
    try {
      await fetcher.get(Uri.parse(url));
      problems.add('still served: $url');
    } on FetchException catch (e) {
      if (e.status != 404) {
        problems.add('$e');
      }
    }
  }

  final own = RegExp(
    '^${RegExp.escape(id)}-'
    r'\d{4}-\d{2}-\d{2}(\.\d+)?\.(zip|hb)$',
  );
  final listed = await output('gh', [
    'api',
    '--paginate',
    'repos/$catalogRepo/releases?per_page=100',
    '--jq',
    r'.[] | .tag_name as $tag | .assets[] | "\($tag)\t\(.name)"',
  ]);
  for (final line in const LineSplitter().convert(listed)) {
    if (line.split('\t') case [final release, final asset]
        when own.hasMatch(asset) &&
            !current.contains(releaseAssetUrl(release, asset).toString())) {
      problems.add('still in the releases: $release/$asset');
    }
  }

  if (module != null && source != null) {
    problems.addAll(
      await _checkCurrent(module, source, withdrawnBefore, fetcher),
    );
  }

  return problems;
}

// Нет ли статей изъятых книг — названных нынешним архивом [source]
// и прежними [before] — в этом архиве и модуле [module].
Future<List<String>> _checkCurrent(
  IndexModule module,
  CommentarySource source,
  Set<String> before,
  Fetcher fetcher,
) async {
  final problems = <String>[];
  Future<List<int>?> download(String url, String sha256) async {
    final bytes = await fetcher.get(Uri.parse(url));
    if (crypto.sha256.convert(bytes).toString() != sha256) {
      problems.add('$url: sha256 is not the recorded one');

      return null;
    }

    return bytes;
  }

  final zip = await download(source.url, source.sha256);
  final hb = await download(module.url, module.sha256);
  if (zip == null || hb == null) {
    return problems;
  }
  final files = readZipFiles(zip);
  final withdrawn = readWithdrawnBooks(files[commentaryAboutFile]);
  if (withdrawn.isEmpty) {
    problems.add('${source.url} names no withdrawn books');
  }
  final temp = Directory.systemTemp.createTempSync('withdrawal_check');
  try {
    final file = File(p.join(temp.path, 'm.hb'))..writeAsBytesSync(hb);
    final text = CommentaryModule.open(file.path);
    try {
      for (final code in {...withdrawn, ...before}) {
        if (files.containsKey('$code.jsonl')) {
          problems.add('$code is in the archive ${source.url}');
        }
        final book = BookCatalog.bySilCode(code)?.number;
        if (book == null) {
          problems.add('$commentariesLockPath: unknown book $code');
          continue;
        }
        // Глав в книге не больше 150 — у Псалтири; 151 — псалом 151.
        if ([
          for (var chapter = 0; chapter <= 151; chapter++)
            ...text.comments(book, chapter),
        ].isNotEmpty) {
          problems.add('$code is in the module ${module.url}');
        }
      }
    } finally {
      text.close();
    }
  } finally {
    temp.deleteSync(recursive: true);
  }

  return problems;
}
