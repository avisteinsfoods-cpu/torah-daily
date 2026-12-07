import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

class Settings extends ChangeNotifier {
  late SharedPreferences _p;

  int placeIndex = 0;
  int candleMins = 18;
  int havdalah = 0;
  int nusachIndex = 0; // Ashkenaz
  bool showEnglish = true;
  bool autoWallpaper = false;
  bool fridayNotify = true;

  Place get place => places[placeIndex];
  Nusach get nusach => nusachim[nusachIndex];

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    placeIndex = (_p.getInt('place') ?? 0).clamp(0, places.length - 1);
    candleMins = _p.getInt('candles') ?? 18;
    havdalah = _p.getInt('havdalah') ?? 0;
    nusachIndex = (_p.getInt('nusach') ?? 0).clamp(0, nusachim.length - 1);
    showEnglish = _p.getBool('english') ?? true;
    autoWallpaper = _p.getBool('wallpaper') ?? false;
    fridayNotify = _p.getBool('notify') ?? true;
  }

  Future<void> update({
    int? placeIndex,
    int? candleMins,
    int? havdalah,
    int? nusachIndex,
    bool? showEnglish,
    bool? autoWallpaper,
    bool? fridayNotify,
  }) async {
    if (placeIndex != null) {
      this.placeIndex = placeIndex;
      await _p.setInt('place', placeIndex);
    }
    if (candleMins != null) {
      this.candleMins = candleMins;
      await _p.setInt('candles', candleMins);
    }
    if (havdalah != null) {
      this.havdalah = havdalah;
      await _p.setInt('havdalah', havdalah);
    }
    if (nusachIndex != null) {
      this.nusachIndex = nusachIndex;
      await _p.setInt('nusach', nusachIndex);
    }
    if (showEnglish != null) {
      this.showEnglish = showEnglish;
      await _p.setBool('english', showEnglish);
    }
    if (autoWallpaper != null) {
      this.autoWallpaper = autoWallpaper;
      await _p.setBool('wallpaper', autoWallpaper);
    }
    if (fridayNotify != null) {
      this.fridayNotify = fridayNotify;
      await _p.setBool('notify', fridayNotify);
    }
    notifyListeners();
  }
}
