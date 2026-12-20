import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core.dart';
import 'pages.dart';
import 'tasmee.dart';

/// Fonts ship as chunked assets (each chunk pushed as .b64, decoded in CI)
/// and are registered at runtime.
Future<void> _loadFont(String family, String prefix, int chunks) async {
  try {
    final bytes = BytesBuilder();
    for (var i = 0; i < chunks; i++) {
      final d = await rootBundle.load('assets/$prefix$i.fontpart');
      bytes.add(d.buffer.asUint8List());
    }
    final loader = FontLoader(family);
    loader.addFont(Future.value(ByteData.view(bytes.toBytes().buffer)));
    await loader.load();
  } catch (_) {
    // Fall back to the platform Arabic font; never block startup on a font.
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MicChannel.install();
  await Store.load();
  await Future.wait([
    _loadFont(kMushafFont, 'amiriq', 3),
    _loadFont(kUiFont, 'plexr', 4),
    _loadFont('${kUiFont}Bold', 'plexb', 4),
  ]);
  runApp(const RattelApp());
}

class RattelApp extends StatefulWidget {
  const RattelApp({super.key});
  static _RattelAppState? of(BuildContext c) =>
      c.findAncestorStateOfType<_RattelAppState>();
  @override
  State<RattelApp> createState() => _RattelAppState();
}

class _RattelAppState extends State<RattelApp> {
  void refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final dark = Store.dark;
    final brightness = dark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: kGreen,
      brightness: brightness,
    ).copyWith(
      primary: dark ? const Color(0xFF7FC8A9) : kGreen,
      surface: dark ? kDarkBg : kPaper,
      onSurface: dark ? kDarkInk : kInk,
    );
    return MaterialApp(
      title: 'رتّل',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: brightness,
        fontFamily: kUiFont,
        fontFamilyFallback: const ['${kUiFont}Bold'],
        scaffoldBackgroundColor: dark ? kDarkBg : kPaper,
        colorScheme: scheme,
        appBarTheme: AppBarTheme(
          backgroundColor: dark ? kDarkBg : kPaper,
          foregroundColor: dark ? kDarkInk : kGreenDeep,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontFamily: kUiFont,
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: dark ? kDarkInk : kGreenDeep,
          ),
        ),
        textTheme: ThemeData(brightness: brightness).textTheme.apply(
              fontFamily: kUiFont,
              bodyColor: dark ? kDarkInk : kInk,
              displayColor: dark ? kDarkInk : kInk,
            ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      home: Store.onboarded ? const HomeShell() : const Onboarding(),
    );
  }
}

// ---------- Shell with center tasmee' button ----------
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  int tasmeeSurah = 67;
  int tasmeeFrom = 1;
  int tasmeeTo = 1;
  int tasmeeKey = 0;

  void goTasmee(int surah, int from, int to) {
    setState(() {
      tasmeeSurah = surah;
      tasmeeFrom = from;
      tasmeeTo = to;
      tasmeeKey++;
      tab = 2;
    });
  }

  Widget _navItem(int index, IconData icon, IconData activeIcon, String label) {
    final selected = tab == index;
    final dark = isDark(context);
    final color = selected
        ? (dark ? const Color(0xFF7FC8A9) : kGreen)
        : mutedColor(context);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tab = index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? activeIcon : icon, size: 25, color: color),
              const SizedBox(height: 3),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayPage(
          onTasmee: () => goTasmee(tasmeeSurah, tasmeeFrom, tasmeeTo),
          onReview: () => setState(() => tab = 3)),
      MushafPage(onTasmee: goTasmee),
      TasmeePage(
          key: ValueKey(tasmeeKey),
          surah: tasmeeSurah,
          from: tasmeeFrom,
          to: tasmeeTo),
      ReviewPage(onTasmee: goTasmee),
      const ProgressPage(),
    ];
    final dark = isDark(context);
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF101812) : kPaperCard,
          border: Border(
              top: BorderSide(color: kGoldSoft.withValues(alpha: 0.45))),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _navItem(0, Icons.today_outlined, Icons.today, 'اليوم'),
              _navItem(
                  1, Icons.menu_book_outlined, Icons.menu_book, 'المصحف'),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.translate(
                      offset: const Offset(0, -14),
                      child: SizedBox(
                        width: 62,
                        height: 62,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                tab == 2 ? kGreenDeep : kGreen,
                            shape: CircleBorder(
                              side: BorderSide(
                                  color: kGoldSoft.withValues(alpha: 0.8),
                                  width: 1.6),
                            ),
                            padding: EdgeInsets.zero,
                            elevation: 5,
                          ),
                          onPressed: () => setState(() => tab = 2),
                          child: const Icon(Icons.mic,
                              size: 30, color: Colors.white),
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -10),
                      child: Text('تسميع',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: tab == 2
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: tab == 2
                                  ? (dark
                                      ? const Color(0xFF7FC8A9)
                                      : kGreen)
                                  : mutedColor(context))),
                    ),
                  ],
                ),
              ),
              _navItem(3, Icons.replay_outlined, Icons.replay, 'المراجعة'),
              _navItem(4, Icons.bar_chart_outlined, Icons.bar_chart, 'تقدمي'),
            ],
          ),
        ),
      ),
    );
  }
}
