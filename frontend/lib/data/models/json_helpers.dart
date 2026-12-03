/// Shared JSON parsing helpers for backend payloads.
///
/// SQLite returns boolean columns as `0` / `1` integers while JSON mocks or
/// Postgres may return `true` / `false`. [parseBool] handles both cleanly.
bool parseBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  return fallback;
}
