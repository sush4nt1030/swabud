/// Deadline reminders for saved opportunities: 3 days and 1 day before the deadline,
/// and on the morning it closes, at 9 AM Nepal time. Scheduled on the phone, nothing is sent to a server.
library;

import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'status.dart';

class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  void Function(String slug)? onOpen;

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_swabud')),
        onDidReceiveNotificationResponse: (r) {
          final s = r.payload;
          if (s != null && s.isNotEmpty) onOpen?.call(s);
        },
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final p = launch?.notificationResponse?.payload;
      if (launch?.didNotificationLaunchApp == true && p != null && p.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 600), () => onOpen?.call(p));
      }
    } catch (_) {
      _ready = false;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks Android 13+ for permission to show notifications. Returns true when allowed.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      return await _android?.requestNotificationsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> reschedule({required bool enabled, required Iterable<MapEntry<String, String>> saved, required Feed? feed}) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!enabled || feed == null) return;
      final now = nowMs();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'deadlines',
          'Deadline reminders',
          channelDescription: 'Reminders before saved opportunities close',
          importance: Importance.high,
          priority: Priority.high,
          color: Color(0xFFC6F36A),
        ),
      );
      var n = 0;
      for (final e in saved) {
        if (e.value != 'saved' && e.value != 'preparing') continue;
        final o = feed.bySlug[e.key];
        if (o == null) continue;
        final ph = phase(o, now);
        if (ph.v != 'Closes' || ph.t == null) continue;
        final dlDay = sod(o.deadline);
        if (dlDay == null) continue;
        final slots = <(int, String)>[
          (3, 'closes in 3 days'),
          (1, 'closes tomorrow'),
          (0, 'closes today at 11:59 PM'),
        ];
        for (final (i, s) in slots.indexed) {
          final at = dlDay - s.$1 * kDay + 9 * 3600000; // 9 AM Nepal time
          if (at <= now + 60000) continue;
          await _plugin.zonedSchedule(
            id: (o.slug.hashCode & 0x3FFFFFF) * 4 + i,
            title: o.title,
            body: 'Applications ${s.$2}. Open SWABUD to apply on the official site.',
            scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, at),
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: o.slug,
          );
          if (++n >= 60) return; // Android allows a limited number of alarms per app
        }
      }
    } catch (_) {}
  }
}
