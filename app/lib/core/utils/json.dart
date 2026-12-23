typedef Json = Map<String, dynamic>;

/// The rows in an answer, whether or not the endpoint wrapped them.
List<Json> rowsOf(Object? answer, [String? key]) {
  final rows = answer is Map && key != null ? answer[key] : answer;
  return rows is List ? rows.whereType<Json>().toList() : [];
}

/// A name as it is compared: the server and the phone keyboard do not agree
/// on capitals or trailing spaces.
String norm(Object? name) => '${name ?? ''}'.trim().toLowerCase();
