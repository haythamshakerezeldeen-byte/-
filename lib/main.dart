import 'dart:async';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'db.dart';
import 'screens.dart';

const black = Color(0xFF080B10), navy = Color(0xFF101B2D), gold = Color(0xFFD4AF37), ivory = Color(0xFFF8F5EE);

void main() => runApp(MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar', 'EG'),
  supportedLocales: const [Locale('ar', 'EG')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: ThemeData(
    colorScheme: const ColorScheme.dark(primary: gold, onPrimary: black, surface: black, onSurface: ivory),
    appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: gold, centerTitle: true),
    cardTheme: const CardThemeData(color: navy),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: navy)),
  builder: (context, child) => Gate(child: child!),
  home: const Home()));

class Gate extends StatefulWidget {
  final Widget child;
  const Gate({super.key, required this.child});
  @override State<Gate> createState() => _Gate();
}
class _Gate extends State<Gate> with WidgetsBindingObserver {
  bool locked = true;
  Timer? idle;
  void lock() { FocusManager.instance.primaryFocus?.unfocus(); setState(() => locked = true); }
  void touch() { idle?.cancel(); idle = Timer(const Duration(minutes: 5), lock); }
  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); }
  @override void dispose() { idle?.cancel(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }
  @override void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.paused) lock(); }
  @override Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => touch(),
    child: Stack(children: [
      Offstage(offstage: locked, child: widget.child),
      if (locked) Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) =>
        Login(onOpen: () { touch(); setState(() => locked = false); }))),
    ]));
}

class Login extends StatefulWidget {
  final VoidCallback onOpen;
  const Login({super.key, required this.onOpen});
  @override State<Login> createState() => _Login();
}
class _Login extends State<Login> {
  final pass = TextEditingController();
  String? saved, error;
  bool ready = false, busy = false;
  @override void initState() { super.initState(); store.read(key: 'auth').then((v) => setState(() { saved = v; ready = true; })); }

  Future<List<int>> hash(String p, List<int> salt) async {
    final k = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 120000, bits: 256)
      .deriveKeyFromPassword(password: p, nonce: salt);
    return k.extractBytes();
  }
  Future<void> submit() async {
    if (busy) return;
    if (saved == null && pass.text.length < 8) { setState(() => error = 'ثمانية أحرف على الأقل'); return; }
    setState(() => busy = true);
    if (saved == null) {
      final salt = base64Decode(randomKey());
      await store.write(key: 'auth', value: '${base64Encode(salt)}:${base64Encode(await hash(pass.text, salt))}');
    } else {
      final p = saved!.split(':');
      if (base64Encode(await hash(pass.text, base64Decode(p[0]))) != p[1]) {
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) setState(() { busy = false; error = 'كلمة المرور غير صحيحة'; });
        return;
      }
    }
    widget.onOpen();
  }
  @override Widget build(BuildContext context) => Scaffold(body: Center(child: SingleChildScrollView(
    padding: const EdgeInsets.all(32),
    child: !ready ? const CircularProgressIndicator() : Column(children: [
      const Text('HST LEGAL OFFICE', style: TextStyle(color: gold, fontSize: 24, letterSpacing: 3)),
      const SizedBox(height: 12),
      const Text('مكتب هيثم شاكر تركس\nللمحاماة والاستشارات القانونية', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
      const SizedBox(height: 32),
      TextField(controller: pass, obscureText: true, onSubmitted: (_) => submit(),
        decoration: InputDecoration(labelText: saved == null ? 'أنشئ كلمة مرور' : 'كلمة المرور', errorText: error)),
      const SizedBox(height: 16),
      FilledButton(onPressed: busy ? null : submit, child: const Text('دخول')),
    ]))));
}
