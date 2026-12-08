import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> voicePath(String ext) async => '${(await getTemporaryDirectory()).path}/suara_${DateTime.now().millisecondsSinceEpoch}.$ext';

Future<List<int>> voiceBytes(String path) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  await file.delete();
  return bytes;
}
