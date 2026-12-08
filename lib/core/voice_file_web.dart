import 'package:http/http.dart' as http;

/// The web recorder ignores the path.
Future<String> voicePath(String ext) async => '';

Future<List<int>> voiceBytes(String path) async => (await http.get(Uri.parse(path))).bodyBytes;
