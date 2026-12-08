// Where a voice recording is written and how its bytes are read back.
// Android/iOS record to a temporary file; the web recorder returns a blob URL.
export 'voice_file_io.dart' if (dart.library.js_interop) 'voice_file_web.dart';
