/// Listings: shown at once from the copy on the phone (or the copy built into the app),
/// then refreshed from swabud.tech whenever there is a connection.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'status.dart';

const feedUrl = 'https://www.swabud.tech/api/app.json';

class AppData extends ChangeNotifier {
  Feed? feed;
  DateTime? updatedAt; // when the listings on screen were last fetched from swabud.tech
  bool offline = false;
  bool refreshing = false;

  /// Ticks every 30 seconds so statuses and countdowns stay current.
  final clock = ValueNotifier<int>(nowMs());
  Timer? _timer;

  Future<File?> _cacheFile() async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/app.json');
  }

  Feed? _parse(String body) {
    try {
      final j = jsonDecode(body);
      if (j is! Map || j['v'] != 1) return null;
      final f = Feed.fromJson(j.cast<String, dynamic>());
      return f.listings.isEmpty ? null : f;
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final file = await _cacheFile();
    if (file != null && await file.exists()) {
      feed = _parse(await file.readAsString());
      final t = prefs.getInt('feed_updated');
      if (feed != null && t != null) updatedAt = DateTime.fromMillisecondsSinceEpoch(t);
    }
    feed ??= _parse(await rootBundle.loadString('assets/data/app.json'));
    notifyListeners();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => clock.value = nowMs());
    unawaited(refresh());
  }

  /// Fetch the latest listings. Returns false when offline or the site can't be reached.
  Future<bool> refresh() async {
    if (refreshing) return false;
    refreshing = true;
    notifyListeners();
    try {
      final r = await http
          .get(Uri.parse('$feedUrl?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}'))
          .timeout(const Duration(seconds: 20));
      final f = r.statusCode == 200 ? _parse(utf8.decode(r.bodyBytes)) : null;
      if (f == null) throw const HttpException('bad feed');
      feed = f;
      offline = false;
      updatedAt = DateTime.now();
      final file = await _cacheFile();
      await file?.writeAsBytes(r.bodyBytes, flush: true);
      (await SharedPreferences.getInstance()).setInt('feed_updated', updatedAt!.millisecondsSinceEpoch);
      clock.value = nowMs();
      return true;
    } catch (_) {
      offline = true;
      return false;
    } finally {
      refreshing = false;
      notifyListeners();
    }
  }

  List<Opp> get all => feed?.listings ?? const [];

  /// When the app comes back to the screen: fetch again if the listings are over 10 minutes old.
  void refreshIfStale() {
    final t = updatedAt;
    if (t == null || DateTime.now().difference(t) > const Duration(minutes: 10)) unawaited(refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
