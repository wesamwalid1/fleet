/// FNV-1a 32-bit hash of [value]'s UTF-16 code units, masked to a positive
/// 31-bit integer.
///
/// Dart's [String.hashCode] is not stable across runs, so the Android tray
/// id is derived here instead. The same string always yields the same id.
/// A zero hash becomes 1, which is still inside the signed 32-bit range the
/// plugin accepts.
int androidNotificationId(String value) {
  const offset = 0x811C9DC5;
  const prime = 0x01000193;
  var hash = offset;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * prime) & 0xFFFFFFFF;
  }
  final positive = hash & 0x7FFFFFFF;
  return positive == 0 ? 1 : positive;
}
