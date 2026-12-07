import 'dart:convert';

import 'package:flutter/services.dart';

import 'api.dart';
import 'data.dart';
import 'settings.dart';
import 'zmanim.dart';

/// Talks to the Android side (widget, lock screen wallpaper, notification).
class NativeBridge {
  static const _ch = MethodChannel('torah_daily/native');

  static Future<void> sync(Settings s, List<Period> periods) async {
    final payload = {
      'location': s.place.name,
      'version': '${s.placeIndex}-${s.candleMins}-${s.havdalah}',
      'autoWallpaper': s.autoWallpaper,
      'notify': s.fridayNotify,
      'periods': periods.map((p) => p.toJson()).toList(),
      'days': zmanimRange(s.place.lat, s.place.lon).map((z) => z.toJson()).toList(),
      'quotes': quotes.map((q) => '${q.text}\n- ${q.source}').toList(),
    };
    try {
      await _ch.invokeMethod('saveData', {'json': jsonEncode(payload)});
    } catch (_) {}
  }

  static Future<bool> setWallpaperNow() async {
    try {
      return (await _ch.invokeMethod<bool>('setWallpaperNow')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestNotifications() async {
    try {
      await _ch.invokeMethod('requestNotifications');
    } catch (_) {}
  }
}
