import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark, light, or whatever the phone is set to. Kept on the phone, and read
/// before the first frame so the app never opens in the wrong one.
class Appearance extends Notifier<ThemeMode> {
  Appearance([this._first = ThemeMode.dark]);

  static const _key = 'appearance';
  final ThemeMode _first;

  static Future<ThemeMode> stored() async {
    final p = await SharedPreferences.getInstance();
    return ThemeMode.values.asNameMap()[p.getString(_key)] ?? ThemeMode.dark;
  }

  @override
  ThemeMode build() => _first;

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, mode.name);
  }
}

final appearanceProvider = NotifierProvider<Appearance, ThemeMode>(
  Appearance.new,
);

/// Marks everything under [root] to be built again. Colours are read from
/// the current look and not from the theme, so a const widget would
/// otherwise keep the old ones.
void rebuildAll(Element root) {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  root.visitChildren(visit);
}
