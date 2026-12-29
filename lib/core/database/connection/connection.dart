// This file will be overridden by either connection_web.dart or connection_native.dart
// based on the platform during compilation
export 'unsupported.dart'
    if (dart.library.html) 'connection_web.dart'
    if (dart.library.io) 'connection_native.dart';
