import 'package:archive/archive.dart';

/// Файлы архива [zip]: имя → содержимое.
///
/// Не zip, повтор имени, имя без обычного файла или чужая контрольная сумма —
/// [FormatException]. Имена — по оглавлению архива: из файлов с одним именем
/// [Archive] держит только первый, а другая программа прочитала бы последний.
Map<String, List<int>> readZipFiles(List<int> zip) {
  final decoder = ZipDecoder();
  final Archive archive;
  try {
    archive = decoder.decodeBytes(zip);
  } on Exception catch (e) {
    throw FormatException('the archive does not unpack: $e');
  }
  final files = {
    for (final file in archive)
      if (file.isFile) file.name: file,
  };
  final headers = [
    for (final header in decoder.directory.fileHeaders)
      if (!header.filename.endsWith('/')) header,
  ];
  final names = <String>{};
  for (final header in headers) {
    final name = header.filename;
    if (!names.add(name) || files[name] == null) {
      throw FormatException('$name is in the archive twice or is not a file');
    }
  }

  return {
    for (final header in headers)
      header.filename: _checked(files[header.filename]!, header.crc32),
  };
}

// Содержимое [file]: у файла две суммы — в своём заголовке и [crc32]
// в оглавлении, сойтись обязаны обе.
List<int> _checked(ArchiveFile file, int crc32) {
  final content = zipFileContent(file);
  if (getCrc32(content) != crc32) {
    throw FormatException('${file.name} is damaged: its checksum differs');
  }

  return content;
}

/// Содержимое файла архива [file]; контрольная сумма не сошлась —
/// [FormatException]. `ZipDecoder` её не сверяет и с `verify: true`: проверка
/// там отключена.
List<int> zipFileContent(ArchiveFile file) {
  final List<int> content;
  try {
    content = file.content;
  } on Exception catch (e) {
    throw FormatException('${file.name} does not unpack: $e');
  }
  if (getCrc32(content) != file.crc32) {
    throw FormatException('${file.name} is damaged: its checksum differs');
  }

  return content;
}
