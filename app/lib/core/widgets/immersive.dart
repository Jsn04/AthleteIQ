import 'package:flutter/foundation.dart';

/// True while a screen wants the whole display (a MindLab session): the
/// tab bar hides until it is false again.
final immersiveMode = ValueNotifier<bool>(false);
