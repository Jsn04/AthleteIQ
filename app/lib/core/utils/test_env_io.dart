import 'dart:io' show Platform;

final bool inFlutterTest = Platform.environment.containsKey('FLUTTER_TEST');
