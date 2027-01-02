/// Saved opportunities and the application tracker. Kept on the phone, and in the student's
/// SWABUD account when signed in (the same "saved" table the website uses).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';

const trackerStages = ['saved', 'preparing', 'applied', 'accepted', 'rejected'];
const stageLabels = {
  'saved': 'Saved',
  'preparing': 'Preparing',
  'applied': 'Applied',
  'accepted': 'Accepted',
  'rejected': 'Not selected',
};

class SavedItem {
  final String slug;
  String status;
  String note;
  List<dynamic> checklist;
  DateTime created;
  DateTime updated;

  SavedItem(this.slug, {this.status = 'saved', this.note = '', List<dynamic>? checklist, DateTime? created, DateTime? updated})
      : checklist = checklist ?? [],
        created = created ?? DateTime.now().toUtc(),
        updated = updated ?? DateTime.now().toUtc();

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'status': status,
        'note': note,
        'checklist': checklist,
        'created_at': created.toIso8601String(),
        'updated_at': updated.toIso8601String(),
      };

  factory SavedItem.fromJson(Map<String, dynamic> j) => SavedItem(
        j['slug'].toString(),
        status: trackerStages.contains(j['status']) ? j['status'] as String : 'saved',
        note: (j['note'] ?? '').toString(),
        checklist: (j['checklist'] as List?)?.toList() ?? [],
        created: DateTime.tryParse('${j['created_at']}')?.toUtc(),
        updated: DateTime.tryParse('${j['updated_at']}')?.toUtc(),
      );
}

class SavedStore extends ChangeNotifier {
  final Account account;
  SavedStore(this.account);

  final Map<String, SavedItem> items = {};
  final Set<String> _pendingDelete = {};
  bool syncing = false;
  final _changed = <VoidCallback>[];

  /// Called after every change (used to reschedule reminders).
  void onChanged(VoidCallback f) => _changed.add(f);

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    try {
      for (final j in (jsonDecode(p.getString('saved_v1') ?? '[]') as List)) {
        final it = SavedItem.fromJson((j as Map).cast());
        items[it.slug] = it;
      }
      _pendingDelete.addAll(p.getStringList('saved_deleted') ?? const []);
    } catch (_) {}
    account.onSignedIn(() => unawaited(sync()));
    if (account.signedIn) unawaited(sync());
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('saved_v1', jsonEncode([for (final it in items.values) it.toJson()]));
    await p.setStringList('saved_deleted', _pendingDelete.toList());
  }

  void _after() {
    notifyListeners();
    unawaited(_persist());
    for (final f in _changed) {
      f();
    }
  }

  bool isSaved(String slug) => items.containsKey(slug);
  SavedItem? operator [](String slug) => items[slug];

  /// Returns true when the listing is now saved.
  bool toggle(String slug) {
    if (items.remove(slug) != null) {
      _pendingDelete.add(slug);
      _after();
      unawaited(_pushDelete(slug));
      return false;
    }
    final it = SavedItem(slug);
    items[slug] = it;
    _pendingDelete.remove(slug);
    _after();
    unawaited(_push(it));
    return true;
  }

  void setStatus(String slug, String status) {
    final it = items[slug] ?? (items[slug] = SavedItem(slug));
    it.status = status;
    it.updated = DateTime.now().toUtc();
    _pendingDelete.remove(slug);
    _after();
    unawaited(_push(it));
  }

  void setNote(String slug, String note) {
    final it = items[slug];
    if (it == null) return;
    it.note = note.length > 1000 ? note.substring(0, 1000) : note;
    it.updated = DateTime.now().toUtc();
    _after();
    unawaited(_push(it));
  }

  Future<void> _push(SavedItem it) async {
    final c = account.client, u = account.user;
    if (c == null || u == null) return;
    try {
      await c.from('saved').upsert({
        'user_id': u.id,
        'slug': it.slug,
        'status': it.status,
        'note': it.note,
        'checklist': it.checklist,
        'updated_at': it.updated.toIso8601String(),
      }, onConflict: 'user_id,slug');
    } catch (_) {}
  }

  Future<void> _pushDelete(String slug) async {
    final c = account.client, u = account.user;
    if (c == null || u == null) return;
    try {
      await c.from('saved').delete().eq('user_id', u.id).eq('slug', slug);
      _pendingDelete.remove(slug);
      unawaited(_persist());
    } catch (_) {}
  }

  /// Merge the phone's list with the account's list: the newer change wins, nothing is lost.
  Future<void> sync() async {
    final c = account.client, u = account.user;
    if (c == null || u == null || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      for (final s in _pendingDelete.toList()) {
        await c.from('saved').delete().eq('user_id', u.id).eq('slug', s);
        _pendingDelete.remove(s);
      }
      final rows = await c.from('saved').select('slug,status,note,checklist,created_at,updated_at');
      final remote = {for (final r in rows) r['slug'].toString(): SavedItem.fromJson(r)};
      remote.forEach((slug, r) {
        final l = items[slug];
        if (l == null || r.updated.isAfter(l.updated)) items[slug] = r;
      });
      for (final it in items.values.toList()) {
        final r = remote[it.slug];
        if (r == null || it.updated.isAfter(r.updated)) await _push(it);
      }
    } catch (_) {
    } finally {
      syncing = false;
      _after();
    }
  }
}
