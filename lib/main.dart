import 'dart:ui';

import 'package:flutter/material.dart';

import 'core/game_state.dart';
import 'core/settings.dart';
import 'data/game_db.dart';
import 'ui/screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  runApp(const FootballManagerApp());
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class FootballManagerApp extends StatelessWidget {
  const FootballManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final st = AppSettings.instance;
        return MaterialApp(
          title: 'Futbol Menajer',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          themeMode: const [ThemeMode.dark, ThemeMode.light, ThemeMode.system][st.theme],
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.green, brightness: Brightness.light),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.green, brightness: Brightness.dark),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.textScale)),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const BootScreen(),
        );
      },
    );
  }
}

class BootScreen extends StatefulWidget {
  const BootScreen({super.key});

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen> {
  GameDb? gdb;
  GameState? saved;
  String? error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final g = await GameDb.open();
      final s = await GameState.resume(g);
      if (!mounted) return;
      setState(() {
        gdb = g;
        saved = s;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) return Scaffold(body: Center(child: Text('Hata: $error')));
    if (gdb == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return StartScreen(gdb: gdb!, saved: saved);
  }
}
