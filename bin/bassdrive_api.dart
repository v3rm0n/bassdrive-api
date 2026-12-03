import 'dart:io';

import 'package:bassdrive_api/bassdrive_api.dart' as bassdrive_api;

Future<void> main(List<String> arguments) async {
  if (arguments.isEmpty) {
    print(await bassdrive_api.generateJSON());
    return;
  }
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart run bin/bassdrive_api.dart [output-directory]');
    exitCode = 64;
    return;
  }

  final output = Directory(arguments.single).absolute.uri;
  final files = await bassdrive_api.generateSiteFiles();
  for (final MapEntry(key: path, value: json) in files.entries) {
    final file = File.fromUri(output.resolve(path));
    await file.parent.create(recursive: true);
    await file.writeAsString('$json\n');
  }
}
