import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import 'passes.dart';

/// Raised when the backend answers with something we can show the user.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// The academy's trial or subscription has lapsed.
  bool get isPaymentRequired => statusCode == 402;

  /// The endpoint is not on the deployed backend yet.
  bool get isMissing => statusCode == 404;

  /// The pass is missing or no longer good.
  bool get needsSignIn =>
      statusCode == 401 && message == Passes.signInAgain;

  /// Groq's free tier is rate-limited; the UI says so rather than inventing
  /// an answer.
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

/// One HTTP client for the whole app. Every screen goes through this, so
/// timeouts, error messages and the "no connection" wording are consistent.
class ApiClient {
  ApiClient({http.Client? client, this.onReachable, this.onPaymentRequired})
    : _client = client ?? http.Client();

  final http.Client _client;

  /// Told true when a request comes back from the server at all, false when
  /// the socket never opened. This is what drives the offline banner: the
  /// platform's connectivity flag lies often enough — on emulators, on
  /// captive portals, on a phone holding a bar of signal and no route — that
  /// a real request is the only evidence worth showing a red bar over.
  final void Function(bool reachable)? onReachable;

  /// The academy's plan has lapsed. Every screen can meet this, so it is
  /// answered in one place.
  final void Function()? onPaymentRequired;

  static Map<String, String> _headers(
    String path, {
    String type = 'application/json',
    String? pass,
  }) {
    final mine = pass ?? Passes.forPath(path);
    return {
      'Accept': 'application/json',
      'Content-Type': type,
      if (mine.isNotEmpty) 'Authorization': 'Bearer $mine',
    };
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = query?.map((k, v) => MapEntry(k, '$v'))
      ?..removeWhere((_, v) => v.isEmpty || v == 'null');
    return Uri.parse('${AppConfig.apiBaseUrl}$path')
        .replace(queryParameters: q == null || q.isEmpty ? null : q);
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    Duration? timeout,
  }) => _send(
    'GET',
    path,
    () => _client.get(_uri(path, query), headers: _headers(path)),
    timeout,
  );

  Future<dynamic> post(
    String path,
    Object? body, {
    Map<String, dynamic>? query,
    Duration? timeout,
    String? pass,
  }) => _send(
    'POST',
    path,
    () => _client.post(
      _uri(path, query),
      headers: _headers(path, pass: pass),
      body: jsonEncode(body ?? const {}),
    ),
    timeout,
  );

  /// Sends a file as it is, such as a finished PDF.
  Future<dynamic> postBytes(
    String path,
    List<int> bytes, {
    required String type,
    Map<String, dynamic>? query,
  }) => _send(
    'POST',
    path,
    () => _client.post(
      _uri(path, query),
      headers: _headers(path, type: type),
      body: bytes,
    ),
  );

  Future<dynamic> patch(
    String path,
    Object? body, {
    Map<String, dynamic>? query,
  }) => _send(
    'PATCH',
    path,
    () => _client.patch(
      _uri(path, query),
      headers: _headers(path),
      body: jsonEncode(body ?? const {}),
    ),
  );

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) =>
      _send(
        'DELETE',
        path,
        () => _client.delete(_uri(path, query), headers: _headers(path)),
      );

  Future<dynamic> _send(
    String method,
    String path,
    Future<http.Response> Function() run, [
    Duration? timeout,
  ]) async {
    final sent = Passes.forPath(path);
    try {
      final res = await run().timeout(timeout ?? AppConfig.requestTimeout);
      onReachable?.call(true);
      if (res.statusCode == 402) onPaymentRequired?.call();
      final body = _decode(res);
      if (body is Map &&
          body['pass'] is String &&
          Passes.renews(method, path)) {
        Passes.renewed?.call(body['pass'] as String);
      }
      return body;
    } on ApiException catch (e) {
      // Somebody who has already left is not signed out again.
      if (e.needsSignIn && sent == Passes.forPath(path)) Passes.expired?.call();
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'The server took too long. It may be waking up. Try again.',
      );
    } on SocketException {
      onReachable?.call(false);
      throw ApiException('No connection. Check your network and try again.');
    } on http.ClientException {
      onReachable?.call(false);
      throw ApiException('No connection. Check your network and try again.');
    }
  }

  dynamic _decode(http.Response res) {
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    // FastAPI puts the readable message in "detail".
    final detail = body is Map && body['detail'] is String
        ? body['detail'] as String
        : switch (res.statusCode) {
            401 => 'Those credentials did not work.',
            402 => 'This academy needs an active plan.',
            404 => 'Not found.',
            429 => 'Too many requests. Wait a moment and try again.',
            _ => 'Something went wrong. Try again.',
          };
    throw ApiException(detail, statusCode: res.statusCode);
  }

  void close() => _client.close();
}

/// False only once a request has actually failed to reach the server, true
/// again as soon as one gets through. Starts optimistic: nothing has failed
/// yet, so nothing is claimed.
class Reachability extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool reachable) {
    if (state != reachable) state = reachable;
  }
}

final reachabilityProvider = NotifierProvider<Reachability, bool>(
  Reachability.new,
);

/// Why the academy's access is paused, or null while it is not. Set by any
/// request the server refuses, and by a screen that can see the trial is over.
class AccessPaused extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String why) => state = why;
  void clear() => state = null;
}

final accessPausedProvider = NotifierProvider<AccessPaused, String?>(
  AccessPaused.new,
);

final apiProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    onReachable: (ok) => ref.read(reachabilityProvider.notifier).set(ok),
    onPaymentRequired: () => ref
        .read(accessPausedProvider.notifier)
        .show('Your access has expired.'),
  );
  ref.onDispose(client.close);
  return client;
});
