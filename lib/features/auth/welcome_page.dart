import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});
  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  int step = 0; // 0 intro, 1 details, 2 otp
  String role = 'listener';
  bool creatingAccount = false;
  final name = TextEditingController(), phone = TextEditingController(), otp = TextEditingController();
  String? err;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    otp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.read(storeProvider);
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 12),
          Row(children: [Image.asset('assets/logo.png', width: 44, height: 44), const SizedBox(width: 10), Text('MAMBANDA', style: display(18, color: C.lime))]),
          const SizedBox(height: 36),
          if (step == 0) ...[
            Text('Music from Cameroon.\nPaid fairly.', style: display(32)),
            const SizedBox(height: 14),
            const Text('Stream free with short ads, buy songs and albums, get tickets, or release your own music to every store and get paid in FCFA.', style: TextStyle(color: C.mute, fontSize: 16, height: 1.5)),
            const SizedBox(height: 28),
            _role('listener', Icons.headphones, 'I want to listen', 'Stream, buy music, book shows'),
            const SizedBox(height: 10),
            _role('artist', Icons.mic, 'I make music', 'Distribute, boost and get paid'),
            const SizedBox(height: 24),
            const Text('Choose how to continue', style: TextStyle(color: C.mute, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _continueWithGoogleDemo,
                icon: const _GoogleMark(),
                label: const Text('Continue with Google'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => setState(() { creatingAccount = false; step = 1; err = null; }),
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Continue with Mambanda Market account'),
              ),
            ),
            Center(child: TextButton(
              onPressed: () => setState(() { creatingAccount = true; step = 1; err = null; }),
              child: const Text('Create a Mambanda Market account'),
            )),
            const Center(child: Text('Google and phone verification are simulated; no external account or SMS service is contacted.', textAlign: TextAlign.center, style: TextStyle(color: C.dim, fontSize: 12))),
            TextButton(onPressed: () => s.signIn(AppUser('Guest', '', 'listener')), child: const Text('Look around as a guest', style: TextStyle(color: C.mute))),
          ],
          if (step == 1) ...[
            Text(creatingAccount ? 'Create your Market account' : 'Mambanda Market account', style: display(24)),
            const SizedBox(height: 6),
            Text(
              creatingAccount
                  ? 'Choose a name and use your Cameroon phone number. Verification is simulated.'
                  : 'Use the name and Cameroon phone number for your Market account. Verification is simulated.',
              style: const TextStyle(color: C.mute),
            ),
            const SizedBox(height: 18),
            field('Name', name, hint: role == 'artist' ? 'Artist or stage name' : 'Your name'),
            field('Phone number', phone, hint: '6X XXX XX XX', type: TextInputType.phone, prefix: '+237  '),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
            FilledButton(
              onPressed: () {
                if (name.text.trim().length < 2) { setState(() => err = 'Add your name.'); return; }
                if (!validPhone(phone.text, 'MTN MoMo') && !validPhone(phone.text, 'Orange Money')) { setState(() => err = 'Enter a valid Cameroon number, like 670 123 456.'); return; }
                setState(() { err = null; step = 2; });
              },
              child: const Text('Continue with demo code'),
            ),
            TextButton(onPressed: () => setState(() { step = 0; err = null; }), child: const Text('Back')),
          ],
          if (step == 2) ...[
            Text('Verify your account', style: display(24)),
            const SizedBox(height: 8),
            Text('Demo code: 123456. No SMS is sent to +237 ${phone.text}.', style: const TextStyle(color: C.mute)),
            const SizedBox(height: 18),
            field('Code', otp, hint: '123456', type: TextInputType.number),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
            FilledButton(
              onPressed: () {
                if (otp.text != '123456') { setState(() => err = 'That code is not right. Try again.'); return; }
                s.signIn(AppUser(name.text.trim(), phone.text.trim(), role));
              },
              child: const Text('Verify and start'),
            ),
            TextButton(onPressed: () => setState(() => step = 1), child: const Text('Change number')),
          ],
        ]),
      ),
    );
  }

  Future<void> _continueWithGoogleDemo() async {
    final demoName = role == 'artist' ? 'Demo Artist' : 'Demo Listener';
    await ref.read(storeProvider).signIn(AppUser(demoName, '', role));
  }

  Widget _role(String id, IconData icon, String t, String sub) => Panel(
        color: role == id ? C.lime.withAlpha(25) : C.s1, border: role == id ? C.lime : C.line, onTap: () => setState(() => role = id),
        child: Row(children: [
          Icon(icon, color: role == id ? C.lime : C.mute), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w900)), Text(sub, style: const TextStyle(color: C.mute, fontSize: 13))])),
          if (role == id) const Icon(Icons.check_circle, color: C.lime),
        ]),
      );
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 22,
        child: Center(child: Text('G', style: TextStyle(color: Color(0xFF4285F4), fontSize: 19, fontWeight: FontWeight.w900))),
      );
}
