import 'dart:io';

/// Android [Build.VERSION.SDK_INT] from the public system property.
///
/// Returns 0 when the property cannot be read, which selects the pre-API-33
/// permission check.
int readAndroidSdkInt() {
  if (!Platform.isAndroid) return 0;
  try {
    final result = Process.runSync('/system/bin/getprop', const [
      'ro.build.version.sdk',
    ]);
    if (result.exitCode != 0) return 0;
    return int.tryParse('${result.stdout}'.trim()) ?? 0;
  } catch (_) {
    return 0;
  }
}
