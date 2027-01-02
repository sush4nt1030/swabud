/// SWABUD accounts on Supabase: the same accounts, profiles and saved lists as swabud.tech.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://qzyugqgoqzsovimaezjc.supabase.co';
// Publishable key: safe in apps, every table is protected by row level security (supabase/schema.sql).
const supabaseKey = 'sb_publishable_NtFEQAVpfflCXxYMijQiig_2yz7nHEW';

class Account extends ChangeNotifier {
  bool ready = false;
  Map<String, dynamic>? profile;
  StreamSubscription<AuthState>? _sub;
  final _signedIn = <VoidCallback>[];

  SupabaseClient get _c => Supabase.instance.client;
  User? get user => ready ? _c.auth.currentUser : null;
  bool get signedIn => user != null;
  String get email => user?.email ?? '';

  /// Called after every sign-in (used to sync the saved list).
  void onSignedIn(VoidCallback f) => _signedIn.add(f);

  Future<void> init() async {
    try {
      await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
      ready = true;
    } catch (_) {
      ready = false;
      return;
    }
    _sub = _c.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedIn) {
        loadProfile();
        for (final f in _signedIn) {
          f();
        }
      }
      if (s.event == AuthChangeEvent.signedOut) profile = null;
      notifyListeners();
    });
    if (user != null) unawaited(loadProfile());
    notifyListeners();
  }

  String get name {
    final p = profile?['full_name'];
    if (p is String && p.trim().isNotEmpty) return p.trim();
    final m = user?.userMetadata ?? const {};
    for (final k in ['full_name', 'name']) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return email.split('@').first;
  }

  String get firstName => name.split(' ').first;

  String get initials {
    final parts = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (parts.isEmpty) return 'S';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  DateTime? get memberSince => DateTime.tryParse(user?.createdAt ?? '');

  List<String> get interests => [for (final x in (profile?['interests'] as List? ?? const [])) x.toString()];

  String _friendly(Object e) {
    final m = e is AuthException ? e.message : e.toString();
    final l = m.toLowerCase();
    if (l.contains('invalid login')) return 'That email and password don\'t match. Try again or reset your password.';
    if (l.contains('email not confirmed')) return 'Confirm your email first: enter the code we sent you.';
    if (l.contains('already registered') || l.contains('already been registered')) {
      return 'This email already has an account. Sign in instead.';
    }
    if (l.contains('expired') || l.contains('invalid') && l.contains('token')) {
      return 'That code is wrong or has expired. Ask for a new one.';
    }
    if (l.contains('password') && l.contains('characters')) return 'Use a password with at least 8 characters.';
    if (l.contains('rate') || l.contains('too many')) return 'Too many tries. Wait a minute and try again.';
    if (l.contains('socket') || l.contains('failed host') || l.contains('network') || l.contains('clientexception')) {
      return 'No internet connection. Connect and try again.';
    }
    return m;
  }

  Future<String?> _run(Future<void> Function() f) async {
    if (!ready) return 'Accounts can\'t be reached right now. Check your connection and restart the app.';
    try {
      await f();
      return null;
    } catch (e) {
      return _friendly(e);
    }
  }

  Future<String?> signIn(String email, String password) =>
      _run(() => _c.auth.signInWithPassword(email: email.trim(), password: password));

  /// Returns (error, needsCode). Supabase emails a 6-digit code to confirm the address.
  Future<(String?, bool)> signUp(String name, String email, String password) async {
    var needsCode = true;
    final err = await _run(() async {
      final r = await _c.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': name.trim(), 'interests': <String>[]},
      );
      needsCode = r.session == null;
    });
    return (err, needsCode);
  }

  Future<String?> verifySignup(String email, String code) => _run(() async {
        try {
          await _c.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.email);
        } catch (_) {
          await _c.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.signup);
        }
      });

  Future<String?> resendSignup(String email) => _run(() => _c.auth.resend(type: OtpType.signup, email: email.trim()));

  Future<String?> sendReset(String email) => _run(() => _c.auth.resetPasswordForEmail(email.trim()));

  Future<String?> finishReset(String email, String code, String password) => _run(() async {
        await _c.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.recovery);
        await _c.auth.updateUser(UserAttributes(password: password));
      });

  bool _googleReady = false;

  /// Google sign-in with the phone's own account picker (no browser). [webClientId] is the
  /// web OAuth client that Supabase uses for Google; it comes from the app feed.
  /// Returns null when signed in, '' when the person closed the picker, or a message.
  Future<String?> google(String webClientId) async {
    if (!ready) return 'Accounts can\'t be reached right now. Check your connection and restart the app.';
    try {
      final g = GoogleSignIn.instance;
      if (!_googleReady) {
        await g.initialize(serverClientId: webClientId);
        _googleReady = true;
      }
      final acct = await g.authenticate(scopeHint: const ['email', 'profile']);
      final idToken = acct.authentication.idToken;
      if (idToken == null) return 'Google didn\'t finish signing you in. Try again, or use your email.';
      await _c.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return '';
      return 'Google sign-in isn\'t working on this phone right now. Sign in with your email instead.';
    } catch (e) {
      return _friendly(e);
    }
  }

  /// Send a new opportunity for the SWABUD team to check (supabase/schema.sql: submissions).
  Future<String?> submitOpportunity(Map<String, dynamic> row) async {
    final u = user;
    if (u == null) return 'Sign in first.';
    return _run(() => _c.from('submissions').insert({'user_id': u.id, ...row}));
  }

  /// This member's earlier submissions, newest first.
  Future<List<Map<String, dynamic>>> mySubmissions() async {
    if (user == null) return const [];
    try {
      final r = await _c
          .from('submissions')
          .select('id,title,category,status,created_at')
          .order('created_at', ascending: false)
          .limit(30);
      return [for (final x in r) Map<String, dynamic>.from(x)];
    } catch (_) {
      return const [];
    }
  }

  Future<void> signOut() async {
    if (!ready) return;
    try {
      await _c.auth.signOut();
    } catch (_) {}
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    profile = null;
    notifyListeners();
  }

  Future<void> loadProfile() async {
    final u = user;
    if (u == null) return;
    try {
      profile = await _c.from('profiles').select().eq('id', u.id).maybeSingle();
      notifyListeners();
    } catch (_) {}
  }

  Future<String?> saveProfile(Map<String, dynamic> fields) async {
    final u = user;
    if (u == null) return 'Sign in first.';
    final err = await _run(() async {
      profile = await _c
          .from('profiles')
          .upsert({'id': u.id, ...fields, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .select()
          .single();
      if (fields['full_name'] is String) {
        await _c.auth.updateUser(UserAttributes(data: {'full_name': fields['full_name']}));
      }
    });
    notifyListeners();
    return err;
  }

  SupabaseClient? get client => ready ? _c : null;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
