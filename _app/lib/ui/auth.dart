import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import 'theme.dart';
import 'widgets.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class _AuthFrame extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  const _AuthFrame({required this.title, required this.subtitle, required this.children});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Scaffold(
      appBar: AppBar(leading: const CloseButton()),
      body: SafeArea(
        top: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: s.dark ? lime : navy, borderRadius: BorderRadius.circular(18)),
              child: Icon(Icons.school_rounded, size: 30, color: s.dark ? navy : lime),
            ),
          ),
          const SizedBox(height: 22),
          Text(title, style: display(32, color: s.ink, height: 1.1)),
          const SizedBox(height: 8),
          Text(subtitle, style: txt(16, FontWeight.w500, s.muted, 1.45)),
          const SizedBox(height: 26),
          ...children,
        ]),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const _GoogleButton({this.onPressed});
  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Text('G', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF4285F4))),
          ),
          const SizedBox(width: 10),
          const Text('Continue with Google'),
        ]),
      );
}

class _Or extends StatelessWidget {
  const _Or();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(children: [
          Expanded(child: Divider(color: context.sw.line)),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or with email', style: TextStyle(fontSize: 13, color: context.sw.muted))),
          Expanded(child: Divider(color: context.sw.line)),
        ]),
      );
}

class _Error extends StatelessWidget {
  final String? msg;
  const _Error(this.msg);
  @override
  Widget build(BuildContext context) {
    if (msg == null) return const SizedBox.shrink();
    final s = context.sw;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: s.crimson.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: s.crimson.withValues(alpha: 0.35)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline_rounded, size: 19, color: s.crimson),
        const SizedBox(width: 8),
        Expanded(child: Text(msg!, style: TextStyle(fontSize: 14, color: s.ink))),
      ]),
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: navy));
}

/// Google sign-in uses the phone's own Google account picker (no browser).
/// It shows only when the SWABUD feed says Google is set up for the app.
bool get _googleOn => (app.data.feed?.googleClientId ?? '').isNotEmpty;

Future<void> _google(BuildContext context, void Function(bool) setBusy, void Function(String?) setErr) async {
  setBusy(true);
  setErr(null);
  final err = await app.account.google(app.data.feed!.googleClientId);
  if (!context.mounted) return;
  setBusy(false);
  if (err == '') return; // the person closed the account picker
  if (err != null) {
    setErr(err);
    return;
  }
  toast(context, 'Signed in as ${app.account.name}');
  Navigator.of(context).popUntil((r) => r.isFirst);
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController(), _pw = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false, _hide = true;
  String? _err;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    final err = await app.account.signIn(_email.text, _pw.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = err;
    });
    if (err == null) {
      Navigator.pop(context, true);
      toast(context, 'Signed in. Welcome back, ${app.account.firstName}.');
    } else if (err.startsWith('Confirm your email')) {
      await app.account.resendSignup(_email.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => VerifyScreen(email: _email.text.trim())));
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        title: 'Welcome back',
        subtitle: 'Sign in to see official links, how to apply, and your saved list.',
        children: [
          if (_googleOn) ...[
            _GoogleButton(
                onPressed: _busy ? null : () => _google(context, (b) => setState(() => _busy = b), (e) => setState(() => _err = e))),
            const _Or(),
          ],
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => _emailRe.hasMatch(v?.trim() ?? '') ? null : 'Enter your email address',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pw,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: IconButton(
                      tooltip: _hide ? 'Show password' : 'Hide password',
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResetScreen(email: _email.text.trim()))),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: 6),
                _Error(_err),
                FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Busy() : const Text('Sign in')),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('New to SWABUD?', style: TextStyle(color: context.sw.ink2)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const SignUpScreen())),
                    child: const Text('Create a free account'),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      );
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController(), _email = TextEditingController(), _pw = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false, _hide = true, _agree = false;
  String? _err;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_agree) {
      setState(() => _err = 'Please agree to the terms and privacy policy.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final (err, needsCode) = await app.account.signUp(_name.text, _email.text, _pw.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = err;
    });
    if (err != null) return;
    if (needsCode) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => VerifyScreen(email: _email.text.trim())));
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        title: 'Create your free account',
        subtitle: 'Unlock official links and how to apply, save opportunities, and get reminders before they close.',
        children: [
          if (_googleOn) ...[
            _GoogleButton(
                onPressed: _busy ? null : () => _google(context, (b) => setState(() => _busy = b), (e) => setState(() => _err = e))),
            const _Or(),
          ],
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => _emailRe.hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email address',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pw,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText: 'At least 8 characters',
                    suffixIcon: IconButton(
                      tooltip: _hide ? 'Show password' : 'Hide password',
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agree,
                  onChanged: (v) => setState(() => _agree = v ?? false),
                  title: Text('I agree to the SWABUD terms and privacy policy', style: TextStyle(fontSize: 14, color: context.sw.ink2)),
                ),
                const SizedBox(height: 8),
                _Error(_err),
                FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Busy() : const Text('Create account')),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Already a member?', style: TextStyle(color: context.sw.ink2)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const SignInScreen())),
                    child: const Text('Sign in'),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      );
}

class _CodeField extends StatelessWidget {
  final TextEditingController ctl;
  final VoidCallback? onDone;
  const _CodeField(this.ctl, {this.onDone});
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: ctl,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        maxLength: 8,
        textAlign: TextAlign.center,
        style: display(26, color: context.sw.ink).copyWith(letterSpacing: 8, fontFeatures: tabular),
        decoration: const InputDecoration(counterText: '', hintText: '••••••'),
        onChanged: (v) {
          if (v.trim().length == 6) onDone?.call();
        },
        validator: (v) => RegExp(r'^\d{6,8}$').hasMatch(v?.trim() ?? '') ? null : 'Enter the 6-digit code from the email',
      );
}

class VerifyScreen extends StatefulWidget {
  final String email;
  const VerifyScreen({super.key, required this.email});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _err, _info;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    final err = await app.account.verifySignup(widget.email, _code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = err;
    });
    if (err == null) {
      Navigator.pop(context, true);
      toast(context, 'Your account is ready. Welcome to SWABUD!');
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        title: 'Check your email',
        subtitle: 'We sent a 6-digit code to ${widget.email}. Enter it to confirm your account. It can take a minute, and may land in spam.',
        children: [
          Form(key: _form, child: _CodeField(_code, onDone: _submit)),
          const SizedBox(height: 16),
          _Error(_err),
          if (_info != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_info!, style: TextStyle(color: context.sw.ok))),
          FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Busy() : const Text('Confirm')),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () async {
              final e = await app.account.resendSignup(widget.email);
              if (mounted) setState(() => e == null ? _info = 'A new code is on its way.' : _err = e);
            },
            child: const Text('Send a new code'),
          ),
        ],
      );
}

class ResetScreen extends StatefulWidget {
  final String email;
  const ResetScreen({super.key, this.email = ''});
  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends State<ResetScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController(), _pw = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false, _sent = false;
  String? _err;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    final err = _sent ? await app.account.finishReset(_email.text, _code.text, _pw.text) : await app.account.sendReset(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = err;
      if (err == null && !_sent) _sent = true;
    });
    if (err == null && app.account.signedIn) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      toast(context, 'Password changed. You\'re signed in.');
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        title: _sent ? 'Choose a new password' : 'Reset your password',
        subtitle: _sent
            ? 'Enter the 6-digit code we sent to ${_email.text.trim()} and your new password.'
            : 'Enter your account email and we\'ll send you a code.',
        children: [
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!_sent)
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => _emailRe.hasMatch(v?.trim() ?? '') ? null : 'Enter your email address',
                )
              else ...[
                _CodeField(_code),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pw,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters'),
                  validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
                ),
              ],
              const SizedBox(height: 18),
              _Error(_err),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy ? const _Busy() : Text(_sent ? 'Change password' : 'Send code'),
              ),
            ]),
          ),
        ],
      );
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final p = app.account.profile ?? const {};
  late final _name = TextEditingController(text: app.account.name);
  late final _college = TextEditingController(text: '${p['college'] ?? ''}');
  late final _programme = TextEditingController(text: '${p['programme'] ?? ''}');
  late final _city = TextEditingController(text: '${p['city'] ?? ''}');
  late final Set<String> _interests = {...app.account.interests};
  bool _busy = false;
  String? _err;

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _err = 'Enter your name.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final err = await app.account.saveProfile({
      'full_name': _name.text.trim(),
      'college': _college.text.trim(),
      'programme': _programme.text.trim(),
      'city': _city.text.trim(),
      'interests': _interests.toList(),
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = err;
    });
    if (err == null) {
      Navigator.pop(context);
      toast(context, 'Profile saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final cats = app.data.feed?.categories ?? const [];
    Widget field(TextEditingController c, String l, {TextCapitalization cap = TextCapitalization.words}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(controller: c, textCapitalization: cap, decoration: InputDecoration(labelText: l)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        field(_name, 'Full name'),
        field(_college, 'College or school'),
        field(_programme, 'Programme, e.g. BSc CSIT'),
        field(_city, 'City'),
        const SizedBox(height: 6),
        Text('What are you looking for?', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in cats)
            FilterChip(
              label: Text(c.short),
              selected: _interests.contains(c.id),
              side: BorderSide(color: _interests.contains(c.id) ? s.accent : s.lineStrong),
              onSelected: (v) => setState(() => v ? _interests.add(c.id) : _interests.remove(c.id)),
            ),
        ]),
        const SizedBox(height: 24),
        _Error(_err),
        FilledButton(onPressed: _busy ? null : _save, child: _busy ? const _Busy() : const Text('Save profile')),
      ]),
    );
  }
}
