import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the generated tables match their sources', () {
    final result = Process.runSync('python3', [
      'tool/greek_order/generate.py',
      '--check',
    ]);

    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });
}
