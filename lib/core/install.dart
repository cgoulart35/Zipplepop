import 'package:flutter/services.dart';

const _channel = MethodChannel('zipplepop/install');

/// App stores that deliver updates themselves. Google Play forbids its apps
/// from updating any other way, so the GitHub link must never show there.
const _stores = {
  'com.android.vending',
  'com.amazon.venezia',
  'com.sec.android.app.samsungapps',
  'com.huawei.appmarket',
  'com.xiaomi.mipicks',
  'org.fdroid.fdroid',
};

/// The installed version if this copy came from a downloaded APK, or null if
/// an app store looks after it.
Future<String?> sideloadedVersion() async {
  try {
    final info = await _channel.invokeMapMethod<String, String?>('info');
    if (info == null || _stores.contains(info['installer'])) return null;
    return info['version'];
  } on MissingPluginException {
    return null; // iOS and the web, where this can't happen.
  } on PlatformException {
    return null;
  }
}

/// Opens the newest release in the browser. Returns whether that worked.
Future<bool> openReleases() async =>
    await _channel.invokeMethod<bool>('openReleases') ?? false;
