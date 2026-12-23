import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show stillness;

/// The website's motion. A section rises into place the first time it is
/// actually on screen, and the bars, rings, numbers and charts inside it wait
/// for that moment, so nothing below the fold plays before it is seen.

const _ease = Cubic(.2, .8, .2, 1);

/// Tells the sections under it when the page has moved, and spaces out the
/// ones that arrive together.
class RevealHost extends StatefulWidget {
  const RevealHost({super.key, required this.child});

  final Widget child;

  @override
  State<RevealHost> createState() => RevealHostState();
}

class RevealHostState extends State<RevealHost> {
  final moved = _Bell();
  DateTime _batch = DateTime.fromMillisecondsSinceEpoch(0);
  int _order = 0;

  int nextDelay() {
    final now = DateTime.now();
    if (now.difference(_batch).inMilliseconds > 90) _order = 0;
    _batch = now;
    return (_order++).clamp(0, 7) * 75;
  }

  @override
  void dispose() {
    moved.dispose();
    super.dispose();
  }

  bool _ring() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) moved.ring();
    });
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) => _ring(),
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) => _ring(),
          child: _HostScope(host: this, child: widget.child),
        ),
      );
}

class _Bell extends ChangeNotifier {
  void ring() => notifyListeners();
}

class _HostScope extends InheritedWidget {
  const _HostScope({required this.host, required super.child});

  final RevealHostState host;

  static RevealHostState? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HostScope>()?.host;

  @override
  bool updateShouldNotify(_HostScope old) => old.host != host;
}

/// One section of a page. See [RevealHost].
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child});

  final Widget child;

  /// Whether the section around [context] has arrived. True outside one, so
  /// a figure in a dialog simply plays.
  static ValueListenable<bool> seenOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SeenScope>()?.seen ??
      const AlwaysStoppedAnimation(true);

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static const _rise = 28.0;
  static const _time = 720;

  final _seen = ValueNotifier(false);
  late final _c = AnimationController(vsync: this);
  Animation<double> _t = const AlwaysStoppedAnimation(0);
  RevealHostState? _host;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = _HostScope.of(context);
    if (host != _host) {
      _host?.moved.removeListener(_check);
      _host = host;
      if (!_started) _host?.moved.addListener(_check);
    }
    if (stillness(context) && !_started) _show();
    if (!_started) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  void _show() {
    _started = true;
    _seen.value = true;
    _t = const AlwaysStoppedAnimation(1);
  }

  void _check() {
    if (!mounted || _started) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top > MediaQuery.sizeOf(context).height * .94) return;

    _started = true;
    _host?.moved.removeListener(_check);
    final delay = _host?.nextDelay() ?? 0;
    final total = delay + _time;
    _c.duration = Duration(milliseconds: total);
    final inside = (delay + 120) / total;
    void arrive() {
      if (_c.value < inside) return;
      _seen.value = true;
      _c.removeListener(arrive);
    }

    _c.addListener(arrive);
    setState(
      () => _t = CurvedAnimation(
        parent: _c,
        curve: Interval(delay / total, 1, curve: _ease),
      ),
    );
    _c.forward();
  }

  @override
  void dispose() {
    _host?.moved.removeListener(_check);
    _c.dispose();
    _seen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _SeenScope(
      seen: _seen,
      child: AnimatedBuilder(
        animation: _t,
        child: widget.child,
        builder: (context, child) => Opacity(
          opacity: _t.value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, _rise * (1 - _t.value)),
            child: Transform.scale(scale: .985 + .015 * _t.value, child: child),
          ),
        ),
      ),
    );
  }

  /// A section keeps its place once it has arrived, so scrolling back up a
  /// long page does not play it again.
  @override
  bool get wantKeepAlive => true;
}

class _SeenScope extends InheritedWidget {
  const _SeenScope({required this.seen, required super.child});

  final ValueNotifier<bool> seen;

  @override
  bool updateShouldNotify(_SeenScope old) => old.seen != seen;
}

/// Runs 0 → 1 once its section has arrived. Bars, rings and charts are all
/// drawn from this one value.
class OnSeen extends StatelessWidget {
  const OnSeen({
    super.key,
    required this.builder,
    this.duration = const Duration(milliseconds: 1100),
    this.child,
  });

  final Widget Function(BuildContext, double, Widget?) builder;
  final Duration duration;
  final Widget? child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Reveal.seenOf(context),
    child: child,
    builder: (context, seen, child) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: seen ? 1 : 0),
      duration: stillness(context) ? Duration.zero : duration,
      curve: _ease,
      builder: builder,
      child: child,
    ),
  );
}

/// A number that counts up when it is first on screen and glides to its new
/// value when the data refreshes. "64/100" counts the 64; anything that does
/// not start with a number, such as the dash for no data, is shown as it is.
class Figure extends StatelessWidget {
  const Figure(this.value, {super.key, required this.style});

  final Object? value;
  final TextStyle style;

  static final _number = RegExp(r'^(-?\d+(?:\.(\d+))?)([\s\S]*)$');

  @override
  Widget build(BuildContext context) {
    final text = '${value ?? '–'}';
    final m = _number.firstMatch(text);
    if (m == null) return Text(text, style: style);
    final target = double.parse(m[1]!);
    final places = m[2]?.length ?? 0;
    return ValueListenableBuilder(
      valueListenable: Reveal.seenOf(context),
      builder: (context, seen, _) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: seen ? target : 0),
        duration: stillness(context)
            ? Duration.zero
            : const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text(
          '${v.toStringAsFixed(places)}${m[3]}',
          style: style,
          semanticsLabel: text,
        ),
      ),
    );
  }
}

/// A page's heading. Its words rise into place one after another.
class RisingTitle extends StatefulWidget {
  const RisingTitle(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<RisingTitle> createState() => _RisingTitleState();
}

class _RisingTitleState extends State<RisingTitle>
    with SingleTickerProviderStateMixin {
  static const _delay = 160, _step = 80, _run = 700;
  late final _c = AnimationController(vsync: this);
  bool _ready = false;

  List<String> get _words => widget.text.trim().split(RegExp(r'\s+'));
  int get _total => _delay + _step * (_words.length - 1) + _run;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _c.duration = Duration(milliseconds: _total);
    stillness(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: widget.text,
    excludeSemantics: true,
    child: Wrap(
      spacing: (widget.style.fontSize ?? 16) * .26,
      children: [
        for (final (i, word) in _words.indexed)
          ClipRect(
            child: AnimatedBuilder(
              animation: _c,
              child: Text(word, style: widget.style),
              builder: (context, child) {
                final from = ((_delay + i * _step) / _total).clamp(0.0, 1.0);
                final to = ((_delay + i * _step + _run) / _total).clamp(
                  from,
                  1.0,
                );
                final t = Interval(from, to, curve: _ease).transform(_c.value);
                return FractionalTranslation(
                  translation: Offset(0, 1.1 * (1 - t)),
                  child: child,
                );
              },
            ),
          ),
      ],
    ),
  );
}

/// A page change that glides: the new page slides in from the right and
/// settles just past its place, while the one underneath drifts left. Going
/// back lets it slide off again.
class PageGlide extends PageTransitionsBuilder {
  const PageGlide();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 440);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => stillness(context)
      ? FadeTransition(opacity: animation, child: child)
      : _Glide(
          animation: animation,
          secondary: secondaryAnimation,
          child: child,
        );
}

class _Glide extends StatefulWidget {
  const _Glide({
    required this.animation,
    required this.secondary,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondary;
  final Widget child;

  @override
  State<_Glide> createState() => _GlideState();
}

class _GlideState extends State<_Glide> {
  static const _curve = Cubic(.18, .9, .24, 1.05);

  late CurvedAnimation _in;
  late CurvedAnimation _out;

  @override
  void initState() {
    super.initState();
    _wire();
  }

  void _wire() {
    _in = CurvedAnimation(
      parent: widget.animation,
      curve: _curve,
      reverseCurve: Curves.easeInCubic,
    );
    _out = CurvedAnimation(
      parent: widget.secondary,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  void _drop() {
    _in.dispose();
    _out.dispose();
  }

  @override
  void didUpdateWidget(_Glide old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation ||
        old.secondary != widget.secondary) {
      _drop();
      _wire();
    }
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_in, _out]),
    child: widget.child,
    builder: (context, child) => FractionalTranslation(
      translation: Offset(.32 * (1 - _in.value) - .08 * _out.value, 0),
      child: Opacity(
        opacity: Curves.easeOut.transform(
          (widget.animation.value * 2.2).clamp(0, 1),
        ),
        child: child,
      ),
    ),
  );
}
