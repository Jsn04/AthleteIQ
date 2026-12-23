// Whether the code is running under `flutter test` (animations that loop
// forever are turned off there). Always false on the web.
export 'test_env_web.dart' if (dart.library.io) 'test_env_io.dart';
