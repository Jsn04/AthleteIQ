import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/utils/test_env.dart';

/// The background music and the spoken guidance for a session. Each exercise
/// has its own looping track in assets/mindlab/music/. Every call is
/// best-effort: a phone without a voice or sound simply stays quiet.
class MindLabAudio {
  AudioPlayer? _player;
  AudioPlayer? _voice;
  FlutterTts? _tts;
  Timer? _fade;
  StreamSubscription<void>? _voiceDone;
  double _volume = 1;

  /// The music dips to this share of its level while the voice speaks, so
  /// every word is clear, and comes back up in the pauses.
  static const _duckTo = 0.3;
  bool _ducked = false;
  bool _stopping = false;

  /// Starts [asset] (relative to assets/), fading in over a few seconds.
  Future<void> startMusic(String asset, double volume) async {
    if (inFlutterTest) return;
    _volume = volume;
    _stopping = false;
    _ducked = false;
    try {
      _fade?.cancel();
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(0);
      await player.play(AssetSource(asset));
      _rampTo(_volume, const Duration(seconds: 4));
    } catch (_) {}
  }

  void setVolume(double v) {
    _volume = v;
    _ducked = false;
    _fade?.cancel();
    _player?.setVolume(v).catchError((_) {});
  }

  /// Fades the music out, then stops it.
  void stopMusic() {
    final player = _player;
    if (player == null) return;
    _stopping = true;
    _rampTo(
      0,
      const Duration(seconds: 2),
      then: () {
        player.stop().catchError((_) {});
      },
    );
  }

  /// Dips the music under the voice ([on]) or brings it back.
  void _duck(bool on) {
    if (_player == null || _stopping || _ducked == on) return;
    _ducked = on;
    _rampTo(
      on ? _volume * _duckTo : _volume,
      Duration(milliseconds: on ? 350 : 1200),
    );
  }

  void _rampTo(double target, Duration over, {VoidCallback? then}) {
    _fade?.cancel();
    final player = _player;
    if (player == null) return;
    final start = player.volume;
    const steps = 25;
    var i = 0;
    _fade = Timer.periodic(over ~/ steps, (t) {
      i++;
      final v = start + (target - start) * (i / steps);
      player.setVolume(v.clamp(0, 1)).catchError((_) {});
      if (i >= steps) {
        t.cancel();
        then?.call();
      }
    });
  }

  /// Plays the recorded guidance [clip] (relative to assets/); if it can't,
  /// the phone reads [text] instead.
  Future<void> speak(String clip, String text) async {
    if (inFlutterTest) return;
    try {
      _tts?.stop().catchError((_) {});
      var voice = _voice;
      if (voice == null) {
        voice = _voice = AudioPlayer();
        // Plays alongside the music instead of taking audio focus from it
        // (which would pause the music on Android).
        await voice.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build(),
        );
        _voiceDone = voice.onPlayerComplete.listen((_) => _duck(false));
      }
      await voice.stop();
      await voice.setReleaseMode(ReleaseMode.stop);
      await voice.setVolume(1);
      _duck(true);
      await voice.play(AssetSource(clip));
    } catch (_) {
      _duck(false);
      await _read(text);
    }
  }

  /// Reads [text] slowly and calmly with the phone's own voice.
  Future<void> _read(String text) async {
    try {
      final tts = _tts ??= FlutterTts();
      await tts.stop();
      await tts.setSpeechRate(0.38);
      await tts.setPitch(0.9);
      await tts.setVolume(1);
      await tts.speak(text);
    } catch (_) {}
  }

  /// The app went to the background: nothing keeps playing behind it.
  void pauseAll() {
    _fade?.cancel();
    _player?.pause().catchError((_) {});
    _voice?.pause().catchError((_) {});
    _tts?.stop().catchError((_) {});
  }

  /// Back in the app: the music carries on where it stopped. The voice
  /// does not; the session restarts the step when it resumes.
  void resumeMusic() {
    if (_stopping) return;
    _voice?.stop().catchError((_) {});
    _duck(false);
    _player?.resume().catchError((_) {});
  }

  void stopSpeaking() {
    _duck(false);
    _voice?.stop().catchError((_) {});
    _tts?.stop().catchError((_) {});
  }

  Future<void> dispose() async {
    _fade?.cancel();
    await _voiceDone?.cancel();
    _voiceDone = null;
    _stopping = true;
    stopSpeaking();
    try {
      await _player?.dispose();
      await _voice?.dispose();
    } catch (_) {}
    _player = null;
    _voice = null;
  }
}
