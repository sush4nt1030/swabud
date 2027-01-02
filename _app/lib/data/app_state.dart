/// One place that holds the app's services.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'reminders.dart';
import 'repo.dart';
import 'saved.dart';

class Settings extends ChangeNotifier {
  String theme = 'system'; // system, dark, light
  bool reminders = true;
  bool askedNotifications = false;
  bool onboarded = false;
  List<String> interests = []; // category ids picked at first launch
  String place = ''; // where they can join from: '', valley, outside, a province id, or anywhere
  SharedPreferences? _p;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    theme = _p!.getString('theme') ?? 'system';
    reminders = _p!.getBool('reminders') ?? true;
    askedNotifications = _p!.getBool('asked_notifications') ?? false;
    onboarded = _p!.getBool('onboarded') ?? false;
    interests = _p!.getStringList('interests') ?? [];
    place = _p!.getString('place') ?? '';
  }

  void finishOnboarding({required List<String> interests, required String place, required bool reminders}) {
    this.interests = interests;
    this.place = place;
    this.reminders = reminders;
    onboarded = true;
    _p?.setStringList('interests', interests);
    _p?.setString('place', place);
    _p?.setBool('reminders', reminders);
    _p?.setBool('onboarded', true);
    notifyListeners();
  }

  void setInterests(List<String> v) {
    interests = v;
    _p?.setStringList('interests', v);
    notifyListeners();
  }

  void setPlace(String v) {
    place = v;
    _p?.setString('place', v);
    notifyListeners();
  }

  void setTheme(String t) {
    theme = t;
    _p?.setString('theme', t);
    notifyListeners();
  }

  void setReminders(bool v) {
    reminders = v;
    _p?.setBool('reminders', v);
    notifyListeners();
  }

  void markAsked() {
    askedNotifications = true;
    _p?.setBool('asked_notifications', true);
  }
}

class AppState {
  final data = AppData();
  final account = Account();
  final settings = Settings();
  final reminders = Reminders();
  late final SavedStore saved = SavedStore(account);

  Future<void> init() async {
    await settings.init();
    await Future.wait([data.init(), account.init()]);
    await saved.init();
    await reminders.init();
    saved.onChanged(rescheduleReminders);
    data.addListener(_onData);
    settings.addListener(rescheduleReminders);
    rescheduleReminders();
  }

  String _lastBuilt = '';
  void _onData() {
    final b = data.feed?.built ?? '';
    if (b != _lastBuilt) {
      _lastBuilt = b;
      rescheduleReminders();
    }
  }

  void rescheduleReminders() {
    unawaited(reminders.reschedule(
      enabled: settings.reminders,
      saved: [for (final it in saved.items.values) MapEntry(it.slug, it.status)],
      feed: data.feed,
    ));
  }
}

final app = AppState();
