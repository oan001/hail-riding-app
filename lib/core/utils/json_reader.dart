/// Typed JSON access. Shape mismatches throw [FormatException], which the
/// network layer reports as `UnexpectedResponseException`.
extension JsonReader on Map<String, dynamic> {
  T req<T>(String key) {
    final value = this[key];
    if (value is T) return value;
    throw FormatException('Expected "$key" to be $T, got ${value.runtimeType}');
  }

  T? opt<T>(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is T) return value;
    throw FormatException('Expected "$key" to be $T?, got ${value.runtimeType}');
  }

  double reqDouble(String key) {
    final value = this[key];
    if (value is num) return value.toDouble();
    throw FormatException('Expected "$key" to be a number, got $value');
  }

  double? optDouble(String key) =>
      this[key] == null ? null : reqDouble(key);

  int reqInt(String key) {
    final value = this[key];
    if (value is num) return value.toInt();
    throw FormatException('Expected "$key" to be an integer, got $value');
  }

  int? optInt(String key) => this[key] == null ? null : reqInt(key);

  Map<String, dynamic> reqMap(String key) {
    final value = this[key];
    if (value is Map) return Map<String, dynamic>.from(value);
    throw FormatException('Expected "$key" to be an object, got $value');
  }

  Map<String, dynamic>? optMap(String key) =>
      this[key] == null ? null : reqMap(key);

  List<Map<String, dynamic>> reqList(String key) {
    final value = this[key];
    if (value is! List) {
      throw FormatException('Expected "$key" to be a list, got $value');
    }
    return [
      for (final item in value)
        if (item is Map)
          Map<String, dynamic>.from(item)
        else
          throw FormatException('Expected items of "$key" to be objects'),
    ];
  }

  DateTime reqDate(String key) {
    final raw = req<String>(key);
    return DateTime.tryParse(raw) ??
        (throw FormatException('Invalid date for "$key": $raw'));
  }

  DateTime? optDate(String key) => this[key] == null ? null : reqDate(key);
}
