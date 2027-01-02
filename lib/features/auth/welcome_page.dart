import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../data/problem.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/server.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

enum _Step { start, signIn, signUp, confirm, forgot, resetCode, newPassword }

class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});
  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  var _step = _Step.start;
  bool _artist = false, _busy = false, _hidden = true;
  final _name = TextEditingController(), _email = TextEditingController(), _password = TextEditingController(), _code = TextEditingController();
  String? _error, _info;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(_Step step, {String? info}) => setState(() {
        _step = step;
        _error = null;
        _info = info;
        _code.clear();
        if (step == _Step.newPassword || step == _Step.start) _password.clear();
      });

  Future<void> _run(Future<void> Function(AppStore s) action) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await action(ref.read(storeProvider));
    } on SignInCancelled {
      // They changed their mind.
    } on EmailNotConfirmed {
      if (mounted) _go(_Step.confirm, info: 'This email is not confirmed yet. Enter the code we emailed you, or ask for a new one.');
    } catch (e) {
      if (mounted) setState(() => _error = problem(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  String get _mail => _email.text.trim();
  bool _check(bool ok, String message) {
    if (!ok) setState(() => _error = message);
    return ok;
  }
  bool _mailOk() => _check(RegExp(r'^\S+@\S+\.\S+$').hasMatch(_mail), 'Enter your email address.');
  bool _passwordOk() => _check(_password.text.length >= 8, 'Use at least 8 characters for the password.');
  bool _codeOk() => _check(RegExp(r'^\d{6,10}$').hasMatch(_code.text.trim()), 'Enter the code from the email.');

  void _signIn() {
    if (_mailOk() && _check(_password.text.isNotEmpty, 'Enter your password.')) _run((s) => s.signIn(_mail, _password.text));
  }

  void _signUp() {
    if (!_check(_name.text.trim().length >= 2, 'Enter your name.') || !_mailOk() || !_passwordOk()) return;
    _run((_) async {
      await ref.read(accountRepositoryProvider).signUp(name: _name.text.trim(), email: _mail, password: _password.text, artist: _artist);
      if (mounted) _go(_Step.confirm);
    });
  }

  void _forgot() {
    if (!_mailOk()) return;
    _run((_) async {
      await ref.read(accountRepositoryProvider).requestPasswordReset(_mail);
      if (mounted) _go(_Step.resetCode);
    });
  }

  void _confirmReset() {
    if (!_codeOk()) return;
    _run((_) async {
      await ref.read(accountRepositoryProvider).confirmPasswordReset(_mail, _code.text.trim());
      if (mounted) _go(_Step.newPassword);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _step == _Step.start,
        onPopInvokedWithResult: (popped, _) { if (!popped && !_busy) _go(_Step.start); },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: AutofillGroup(
                  child: ListView(padding: const EdgeInsets.all(24), children: [
                    const SizedBox(height: 12),
                    Row(children: [Image.asset('assets/logo.png', width: 44, height: 44), const SizedBox(width: 10), Text('MAMBANDA', style: display(18, color: C.lime))]),
                    const SizedBox(height: 36),
                    ..._body(),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );

  List<Widget> _body() => switch (_step) {
        _Step.start => [
            Text('Music from Cameroon.\nPaid fairly.', style: display(32)),
            const SizedBox(height: 14),
            const Text('Listen free, get tickets to shows, or release your own music and get paid in FCFA.', style: TextStyle(color: C.mute, fontSize: 16, height: 1.5)),
            const SizedBox(height: 32),
            _button('Sign in', () => _go(_Step.signIn)),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: OutlinedButton(onPressed: _busy ? null : () => _go(_Step.signUp), child: const Text('Create an account'))),
            if (!kIsWeb) ...[
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: _busy ? null : () => _run((s) => s.signInWithGoogle()), icon: const _GoogleMark(), label: const Text('Continue with Google'))),
            ],
            ..._messages(),
            const SizedBox(height: 14),
            const Text('One Mambanda account works in both Mambanda Music and Mambanda Market.', textAlign: TextAlign.center, style: TextStyle(color: C.mute, fontSize: 13)),
            TextButton(onPressed: _busy ? null : () => _run((s) => s.continueAsGuest()), child: const Text('Look around as a guest', style: TextStyle(color: C.mute))),
            _legal(),
          ],
        _Step.signIn => [
            ..._title('Sign in', 'Use your Mambanda account. The one you use in Mambanda Market works here.'),
            _input('Email', _email, type: TextInputType.emailAddress, hints: const [AutofillHints.username, AutofillHints.email]),
            _passwordInput('Password', const [AutofillHints.password], _signIn),
            ..._messages(),
            _button('Sign in', _signIn),
            _link('I forgot my password, or I use Google', () => _go(_Step.forgot)),
            _link('Create an account', () => _go(_Step.signUp)),
            _back(),
          ],
        _Step.signUp => [
            ..._title('Create your account', 'It also works in Mambanda Market.'),
            _choice(false, Icons.headphones, 'I want to listen', 'Find music and shows'),
            const SizedBox(height: 10),
            _choice(true, Icons.mic, 'I make music', 'You will set up your artist profile next'),
            const SizedBox(height: 18),
            _input('Your name', _name, hints: const [AutofillHints.name], capital: TextCapitalization.words),
            _input('Email', _email, type: TextInputType.emailAddress, hints: const [AutofillHints.newUsername, AutofillHints.email]),
            _passwordInput('Password, at least 8 characters', const [AutofillHints.newPassword], _signUp),
            ..._messages(),
            _button('Create account', _signUp),
            _link('I already have an account', () => _go(_Step.signIn)),
            _back(),
            _legal(),
          ],
        _Step.confirm => [
            ..._title('Check your email', 'We sent a code to $_mail. If it is not there, look in spam.'),
            _codeInput(_confirm),
            ..._messages(),
            _button('Confirm and start', _confirm),
            _link('Send a new code', () { if (_mailOk()) _run((_) async { await ref.read(accountRepositoryProvider).resendCode(_mail); if (mounted) setState(() => _info = 'New code sent.'); }); }),
            _link('I opened the link in the email', () => _go(_Step.signIn, info: 'Your email is confirmed. Sign in to continue.')),
            _back(),
          ],
        _Step.forgot => [
            ..._title('Set a new password', 'We will email you a code. If you signed up with Google, this adds a password to the same account.'),
            _input('Email', _email, type: TextInputType.emailAddress, hints: const [AutofillHints.email], onDone: _forgot),
            ..._messages(),
            _button('Send code', _forgot),
            _back(),
          ],
        _Step.resetCode => [
            ..._title('Check your email', 'If $_mail has a Mambanda account, a code is on its way. Look in spam too.'),
            _codeInput(_confirmReset),
            ..._messages(),
            _button('Continue', _confirmReset),
            _link('Send a new code', () => _go(_Step.forgot)),
            _back(),
          ],
        _Step.newPassword => [
            ..._title('Choose a new password', 'It changes your password in Mambanda Market too.'),
            _passwordInput('New password, at least 8 characters', const [AutofillHints.newPassword], _setPassword),
            ..._messages(),
            _button('Save and sign in', _setPassword),
            _back(),
          ],
      };

  void _confirm() { if (_codeOk()) _run((s) => s.confirmSignUp(_mail, _code.text.trim())); }
  void _setPassword() { if (_passwordOk()) _run((s) => s.setNewPassword(_password.text)); }

  List<Widget> _title(String t, String sub) => [Text(t, style: display(24)), const SizedBox(height: 8), Text(sub, style: const TextStyle(color: C.mute, height: 1.4)), const SizedBox(height: 20)];

  List<Widget> _messages() => [
        for (final (text, color) in [(_error, C.bad), (_info, C.lime)])
          if (text != null) Padding(padding: const EdgeInsets.only(top: 4, bottom: 14), child: Semantics(liveRegion: true, child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700)))),
      ];

  Widget _button(String label, VoidCallback onTap) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy ? null : onTap,
          child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.limeInk)) : Text(label),
        ),
      );
  Widget _link(String label, VoidCallback onTap) => Center(child: TextButton(onPressed: _busy ? null : onTap, child: Text(label)));
  /// For accounts made with an email address and with Google alike.
  Widget _legal() {
    const quiet = TextStyle(color: C.mute, fontSize: 12);
    Widget page(String name, String path) => TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 44)),
          onPressed: () => openPage(context, '${Server.site}/$path'),
          child: Text(name, style: quiet.copyWith(decoration: TextDecoration.underline)),
        );
    return Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
      const Text('Creating an account means you accept our', style: quiet), page('terms', 'terms'), const Text('and', style: quiet), page('privacy policy', 'privacy'),
    ]);
  }

  Widget _back() => Center(child: TextButton(onPressed: _busy ? null : () => _go(_Step.start), child: const Text('Back', style: TextStyle(color: C.mute))));

  Widget _input(String label, TextEditingController c, {TextInputType? type, List<String>? hints, TextCapitalization capital = TextCapitalization.none, VoidCallback? onDone, bool secret = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c, keyboardType: type, autofillHints: hints, textCapitalization: capital, enabled: !_busy,
          obscureText: secret && _hidden, autocorrect: false, enableSuggestions: !secret,
          textInputAction: onDone == null ? TextInputAction.next : TextInputAction.done, onSubmitted: onDone == null ? null : (_) => onDone(),
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: secret ? IconButton(tooltip: _hidden ? 'Show password' : 'Hide password', onPressed: () => setState(() => _hidden = !_hidden), icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: C.mute)) : null,
          ),
        ),
      );
  Widget _passwordInput(String label, List<String> hints, VoidCallback onDone) => _input(label, _password, hints: hints, onDone: onDone, secret: true);
  Widget _codeInput(VoidCallback onDone) => _input('Code', _code, type: TextInputType.number, hints: const [AutofillHints.oneTimeCode], onDone: onDone);

  Widget _choice(bool artist, IconData icon, String t, String sub) {
    final on = _artist == artist;
    return Semantics(
      selected: on, button: true,
      child: Panel(
        color: on ? C.lime.withAlpha(25) : C.s1, border: on ? C.lime : C.line, onTap: () => setState(() => _artist = artist),
        child: Row(children: [
          Icon(icon, color: on ? C.lime : C.mute), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w900)), Text(sub, style: const TextStyle(color: C.mute, fontSize: 13))])),
          if (on) const Icon(Icons.check_circle, color: C.lime),
        ]),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 22,
        child: Center(child: Text('G', style: TextStyle(color: Color(0xFF4285F4), fontSize: 19, fontWeight: FontWeight.w900))),
      );
}
