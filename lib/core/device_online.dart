// Whether the device has a network connection at all (before looking at our own server).
// Web reads navigator.onLine; Android/iOS try to resolve a public host name.
export 'device_online_io.dart' if (dart.library.js_interop) 'device_online_web.dart';
