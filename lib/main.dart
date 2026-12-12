import 'dart:async';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'data.dart';
import 'i18n.dart';
import 'ui.dart';
import 'screens/home.dart';
import 'screens/milk.dart';
import 'screens/ledgers.dart';
import 'screens/household.dart';
import 'screens/loans.dart';
import 'screens/todo.dart';
import 'screens/study.dart';
import 'screens/other.dart';
import 'screens/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.load();
  runApp(const AladinApp());
}

class AladinApp extends StatelessWidget {
  const AladinApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp(
        title: 'ALADIN+',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: app.themeMode,
        home: const Gate(),
      ),
    );
  }
}

/// Splash -> lock (if enabled) -> app.
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool splash = true;
  bool unlocked = false;
  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 2300), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (splash) return const SplashScreen();
    if (app.secOn && !unlocked) return LockScreen(onUnlocked: () => setState(() => unlocked = true));
    return Shell(onLock: () => setState(() => unlocked = false));
  }
}

// ---------- lamp logo ----------
class LampPainter extends CustomPainter {
  final Color color;
  LampPainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .045
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    double x(double v) => v / 64 * s.width;
    double y(double v) => v / 64 * s.height;
    final body = Path()
      ..moveTo(x(10), y(38))
      ..cubicTo(x(10), y(29), x(19), y(23), x(32), y(23))
      ..cubicTo(x(45), y(23), x(54), y(29), x(54), y(38))
      ..cubicTo(x(54), y(46), x(45), y(52), x(32), y(52))
      ..cubicTo(x(19), y(52), x(10), y(46), x(10), y(38));
    canvas.drawPath(body, p);
    canvas.drawPath(Path()..moveTo(x(54), y(34))..quadraticBezierTo(x(61), y(31), x(61), y(22)), p);
    canvas.drawPath(Path()..moveTo(x(10), y(36))..quadraticBezierTo(x(2), y(35), x(5), y(27)), p);
    canvas.drawLine(Offset(x(32), y(23)), Offset(x(32), y(18)), p);
    canvas.drawLine(Offset(x(28), y(18)), Offset(x(36), y(18)), p);
    canvas.drawLine(Offset(x(22), y(56)), Offset(x(42), y(56)), p);
    canvas.drawLine(Offset(x(51), y(6)), Offset(x(51), y(15)), p);
    canvas.drawLine(Offset(x(46.5), y(10.5)), Offset(x(55.5), y(10.5)), p);
  }

  @override
  bool shouldRepaint(covariant LampPainter old) => old.color != color;
}

Widget logoBox(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * .29), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24, offset: Offset(0, 10))]),
      padding: EdgeInsets.all(size * .16),
      child: CustomPaint(painter: LampPainter(Brand.indigo)),
    );

const kTagline = 'Tension Mukt Rho Janab, Aladin Hai Na';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A1F86), Color(0xFF5B4BE0), Color(0xFF7A6CF0)])),
        child: SafeArea(
          child: Column(children: [
            const Spacer(flex: 5),
            TweenAnimationBuilder<double>(tween: Tween(begin: .4, end: 1), duration: const Duration(milliseconds: 800), curve: Curves.elasticOut, builder: (c, v, w) => Transform.scale(scale: v, child: w), child: logoBox(96)),
            const SizedBox(height: 18),
            const Text('ALADIN+', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: .5)),
            const SizedBox(height: 6),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 40), child: Text(kTagline, textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14))),
            const SizedBox(height: 22),
            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white70)),
            const Spacer(flex: 6),
            const Text('App developed by', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const Text('Mr. Aditya Ji', style: TextStyle(color: Color(0xFFFFD77A), fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            const Text('Mere Apke Aaka', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 24),
          ]),
        ),
      ),
    );
  }
}

// ---------- lock screen ----------
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.onUnlocked});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final input = TextEditingController();
  final answer = TextEditingController();
  final code = TextEditingController();
  final newSecret = TextEditingController();
  String err = '';
  bool forgot = false;
  bool viaCode = false;
  String get method => sv(app.sec['method']);

  @override
  void initState() {
    super.initState();
    if (method == 'fp') WidgetsBinding.instance.addPostFrameCallback((_) => _fingerprint());
  }

  Future<void> _fingerprint() async {
    try {
      final auth = LocalAuthentication();
      final can = await auth.canCheckBiometrics;
      if (!can) {
        setState(() => err = tr('noBio'));
        return;
      }
      final ok = await auth.authenticate(localizedReason: tr('fingerprintWhy'), options: const AuthenticationOptions(biometricOnly: true));
      if (ok) widget.onUnlocked();
    } catch (_) {
      if (mounted) setState(() => err = tr('noBio'));
    }
  }

  void _unlock() {
    if (app.checkSecret(input.text)) {
      widget.onUnlocked();
    } else {
      setState(() => err = tr('wrong'));
    }
  }

  void _reset() {
    final ok = viaCode ? app.checkRecovery(code.text) : app.checkAnswer(answer.text);
    if (!ok) {
      setState(() => err = tr('wrong'));
      return;
    }
    if (newSecret.text.length < 4) {
      setState(() => err = tr('passBad'));
      return;
    }
    app.resetSecret(newSecret.text);
    app.changed();
    widget.onUnlocked();
  }

  InputDecoration _dec(String l) => InputDecoration(labelText: l, fillColor: Colors.white, filled: true, labelStyle: const TextStyle(color: Colors.black54));

  @override
  Widget build(BuildContext context) {
    final lbl = method == 'pin' ? tr('pinL') : method == 'fp' ? tr('fpL') : tr('passL');
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A1F86), Color(0xFF5B4BE0)])),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(children: [
              logoBox(72),
              const SizedBox(height: 12),
              const Text('ALADIN+', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(tr('lockedMsg'), style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 20),
              Container(
                constraints: const BoxConstraints(maxWidth: 340),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
                child: forgot
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          ChoiceChip(label: Text(tr('viaQ')), selected: !viaCode, onSelected: (_) => setState(() => viaCode = false)),
                          const SizedBox(width: 8),
                          ChoiceChip(label: Text(tr('viaCode')), selected: viaCode, onSelected: (_) => setState(() => viaCode = true)),
                        ]),
                        const SizedBox(height: 12),
                        if (!viaCode) TextField(controller: answer, decoration: _dec(tr(sv(app.sec['q'])))) else TextField(controller: code, decoration: _dec(tr('recCode'))),
                        const SizedBox(height: 10),
                        TextField(controller: newSecret, obscureText: true, decoration: _dec(tr('newSecret'))),
                        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: const TextStyle(color: Color(0xFFFFB4B2)))),
                        const SizedBox(height: 10),
                        FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFD77A), foregroundColor: const Color(0xFF2B1D00)), onPressed: _reset, child: Text(tr('resetUnlock'))),
                        TextButton(onPressed: () => setState(() {
                              forgot = false;
                              err = '';
                            }), child: Text(tr('back'), style: const TextStyle(color: Color(0xFFFFD77A)))),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (method == 'fp') ...[
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFD77A), foregroundColor: const Color(0xFF2B1D00)),
                            onPressed: _fingerprint,
                            icon: const Icon(Icons.fingerprint),
                            label: Text(tr('touchFp')),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(controller: input, obscureText: true, keyboardType: method == 'pin' ? TextInputType.number : TextInputType.text, onSubmitted: (_) => _unlock(), decoration: _dec(lbl)),
                        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: const TextStyle(color: Color(0xFFFFB4B2)))),
                        const SizedBox(height: 10),
                        FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFD77A), foregroundColor: const Color(0xFF2B1D00)), onPressed: _unlock, child: Text(tr('unlock'))),
                        TextButton(onPressed: () => setState(() {
                              forgot = true;
                              err = '';
                            }), child: Text(tr('forgot'), style: const TextStyle(color: Color(0xFFFFD77A)))),
                      ]),
              ),
              const SizedBox(height: 28),
              const Text('App developed by', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const Text('Mr. Aditya Ji', style: TextStyle(color: Color(0xFFFFD77A), fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------- shell with scrolling bottom menu ----------
const _menu = <List<dynamic>>[
  [0, 'home', Icons.home_rounded],
  [1, 'milk', Icons.local_drink_rounded],
  [2, 'rent', Icons.house_rounded],
  [3, 'bijli', Icons.bolt_rounded],
  [4, 'ghar', Icons.shopping_cart_rounded],
  [5, 'loan', Icons.credit_card_rounded],
  [6, 'todo', Icons.check_circle_rounded],
  [7, 'study', Icons.school_rounded],
  [8, 'other', Icons.add_circle_rounded],
];

class Shell extends StatelessWidget {
  final VoidCallback onLock;
  const Shell({super.key, required this.onLock});

  Widget _screen(int i) {
    switch (i) {
      case 1:
        return const MilkScreen();
      case 2:
        return const RentScreen();
      case 3:
        return const BijliScreen();
      case 4:
        return const HouseholdScreen();
      case 5:
        return const LoansScreen();
      case 6:
        return const TodoScreen();
      case 7:
        return const StudyScreen();
      case 8:
        return const OtherScreen();
      case 9:
        return SettingsScreen(onLock: onLock);
      default:
        return const HomeScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: nav,
      builder: (context, idx, _) {
        final cs = Theme.of(context).colorScheme;
        return PopScope(
          canPop: idx == 0,
          onPopInvoked: (didPop) {
            if (!didPop) nav.value = 0;
          },
          child: Scaffold(
            body: SafeArea(bottom: false, child: ListenableBuilder(listenable: app, builder: (c, _) => KeyedSubtree(key: ValueKey('${gLang}_$idx'), child: _screen(idx)))),
            bottomNavigationBar: Container(
              decoration: BoxDecoration(color: cs.surface, border: Border(top: BorderSide(color: cs.outlineVariant))),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 64,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    children: [
                      for (final m in _menu)
                        InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => nav.value = m[0] as int,
                          child: Container(
                            width: 70,
                            decoration: BoxDecoration(color: idx == m[0] ? cs.primaryContainer : null, borderRadius: BorderRadius.circular(13)),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(m[2] as IconData, size: 22, color: idx == m[0] ? cs.primary : cs.onSurfaceVariant),
                              const SizedBox(height: 2),
                              Text(tr(m[1] as String), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: idx == m[0] ? cs.primary : cs.onSurfaceVariant)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
