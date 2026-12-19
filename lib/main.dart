import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

const kGreen = Color(0xFF14532D);
const kPaper = Color(0xFFF7F3EA);
const kGold = Color(0xFFB8912F);
const kModelTotalBytes = 103589667;
const kModelBase =
    'https://huggingface.co/Synthesium/quran-whisper-sherpa-onnx/resolve/main/';
const kModelFiles = {
  'tiny-ar-quran-encoder.int8.onnx': 12926479,
  'tiny-ar-quran-decoder.int8.onnx': 89846458,
  'tiny-ar-quran-tokens.txt': 816730,
};
const kBasmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

// [name, ayahCount, globalStart(0-based)]
const kSurahs = <List<Object>>[
  ['الفاتحة', 7, 0],
  ['البقرة', 286, 7],
  ['آل عمران', 200, 293],
  ['النساء', 176, 493],
  ['المائدة', 120, 669],
  ['الأنعام', 165, 789],
  ['الأعراف', 206, 954],
  ['الأنفال', 75, 1160],
  ['التوبة', 129, 1235],
  ['يونس', 109, 1364],
  ['هود', 123, 1473],
  ['يوسف', 111, 1596],
  ['الرعد', 43, 1707],
  ['ابراهيم', 52, 1750],
  ['الحجر', 99, 1802],
  ['النحل', 128, 1901],
  ['الإسراء', 111, 2029],
  ['الكهف', 110, 2140],
  ['مريم', 98, 2250],
  ['طه', 135, 2348],
  ['الأنبياء', 112, 2483],
  ['الحج', 78, 2595],
  ['المؤمنون', 118, 2673],
  ['النور', 64, 2791],
  ['الفرقان', 77, 2855],
  ['الشعراء', 227, 2932],
  ['النمل', 93, 3159],
  ['القصص', 88, 3252],
  ['العنكبوت', 69, 3340],
  ['الروم', 60, 3409],
  ['لقمان', 34, 3469],
  ['السجدة', 30, 3503],
  ['الأحزاب', 73, 3533],
  ['سبإ', 54, 3606],
  ['فاطر', 45, 3660],
  ['يس', 83, 3705],
  ['الصافات', 182, 3788],
  ['ص', 88, 3970],
  ['الزمر', 75, 4058],
  ['غافر', 85, 4133],
  ['فصلت', 54, 4218],
  ['الشورى', 53, 4272],
  ['الزخرف', 89, 4325],
  ['الدخان', 59, 4414],
  ['الجاثية', 37, 4473],
  ['الأحقاف', 35, 4510],
  ['محمد', 38, 4545],
  ['الفتح', 29, 4583],
  ['الحجرات', 18, 4612],
  ['ق', 45, 4630],
  ['الذاريات', 60, 4675],
  ['الطور', 49, 4735],
  ['النجم', 62, 4784],
  ['القمر', 55, 4846],
  ['الرحمن', 78, 4901],
  ['الواقعة', 96, 4979],
  ['الحديد', 29, 5075],
  ['المجادلة', 22, 5104],
  ['الحشر', 24, 5126],
  ['الممتحنة', 13, 5150],
  ['الصف', 14, 5163],
  ['الجمعة', 11, 5177],
  ['المنافقون', 11, 5188],
  ['التغابن', 18, 5199],
  ['الطلاق', 12, 5217],
  ['التحريم', 12, 5229],
  ['الملك', 30, 5241],
  ['القلم', 52, 5271],
  ['الحاقة', 52, 5323],
  ['المعارج', 44, 5375],
  ['نوح', 28, 5419],
  ['الجن', 28, 5447],
  ['المزمل', 20, 5475],
  ['المدثر', 56, 5495],
  ['القيامة', 40, 5551],
  ['الانسان', 31, 5591],
  ['المرسلات', 50, 5622],
  ['النبإ', 40, 5672],
  ['النازعات', 46, 5712],
  ['عبس', 42, 5758],
  ['التكوير', 29, 5800],
  ['الإنفطار', 19, 5829],
  ['المطففين', 36, 5848],
  ['الإنشقاق', 25, 5884],
  ['البروج', 22, 5909],
  ['الطارق', 17, 5931],
  ['الأعلى', 19, 5948],
  ['الغاشية', 26, 5967],
  ['الفجر', 30, 5993],
  ['البلد', 20, 6023],
  ['الشمس', 15, 6043],
  ['الليل', 21, 6058],
  ['الضحى', 11, 6079],
  ['الشرح', 8, 6090],
  ['التين', 8, 6098],
  ['العلق', 19, 6106],
  ['القدر', 5, 6125],
  ['البينة', 8, 6130],
  ['الزلزلة', 8, 6138],
  ['العاديات', 11, 6146],
  ['القارعة', 11, 6157],
  ['التكاثر', 8, 6168],
  ['العصر', 3, 6176],
  ['الهمزة', 9, 6179],
  ['الفيل', 5, 6188],
  ['قريش', 4, 6193],
  ['الماعون', 7, 6197],
  ['الكوثر', 3, 6204],
  ['الكافرون', 6, 6207],
  ['النصر', 3, 6213],
  ['المسد', 5, 6216],
  ['الإخلاص', 4, 6221],
  ['الفلق', 5, 6225],
  ['الناس', 6, 6230],
];

String arNum(int n) =>
    n.toString().replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
String surahName(int s) => kSurahs[s - 1][0] as String;
int surahAyahs(int s) => kSurahs[s - 1][1] as int;
int globalAyah(int s, int a) => (kSurahs[s - 1][2] as int) + a; // 1-based global

// ---------- Quran text ----------
class Quran {
  static Map<String, String>? _map;
  static Future<void> load() async {
    if (_map != null) return;
    final bytes = <int>[];
    for (var i = 0; i < 5; i++) {
      final d = await rootBundle.load('assets/quran$i.gzpart');
      bytes.addAll(d.buffer.asUint8List());
    }
    final text = utf8.decode(gzip.decode(bytes));
    final map = <String, String>{};
    for (final line in text.split('\n')) {
      if (line.isEmpty) continue;
      final p1 = line.indexOf('|');
      final p2 = line.indexOf('|', p1 + 1);
      if (p1 < 0 || p2 < 0) continue;
      map['${line.substring(0, p1)}:${line.substring(p1 + 1, p2)}'] =
          line.substring(p2 + 1);
    }
    _map = map;
  }

  static String ayah(int s, int a) => _map?['$s:$a'] ?? '';
  // Ayah text without the basmala Tanzil embeds in ayah 1 (except 1 and 9).
  static String ayahBody(int s, int a) {
    var t = ayah(s, a);
    if (a == 1 && s != 1 && s != 9 && t.startsWith(kBasmala)) {
      t = t.substring(kBasmala.length).trim();
    }
    return t;
  }
}

// ---------- Store ----------
class Store {
  static Map<String, dynamic> data = {};
  static File? _file;
  static Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File('${dir.path}/rattel-data.json');
    if (await _file!.exists()) {
      try {
        data = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
      } catch (_) {
        data = {};
      }
    }
  }

  static Future<void> save() async {
    await _file?.writeAsString(jsonEncode(data));
  }

  static String get name => (data['name'] ?? '') as String;
  static bool get onboarded => data['onboarded'] == true;
  static bool get dark => data['dark'] == true;
  static double get fontSize => (data['fontSize'] ?? 26).toDouble();
  static List<dynamic> get sessions => (data['sessions'] ??= []) as List<dynamic>;
  static List<dynamic> get review => (data['review'] ??= []) as List<dynamic>;
  static Map<String, dynamic> get mistakes =>
      (data['mistakes'] ??= <String, dynamic>{}) as Map<String, dynamic>;

  static int get streak {
    final days = <String>{};
    for (final s in sessions) {
      days.add((s as Map)['day'] as String);
    }
    var count = 0;
    var d = DateTime.now();
    String key(DateTime x) => '${x.year}-${x.month}-${x.day}';
    if (!days.contains(key(d))) d = d.subtract(const Duration(days: 1));
    while (days.contains(key(d))) {
      count++;
      d = d.subtract(const Duration(days: 1));
    }
    return count;
  }
}

String todayKey() {
  final d = DateTime.now();
  return '${d.year}-${d.month}-${d.day}';
}

// ---------- Model ----------
Future<Directory> modelDir() async {
  final support = await getApplicationSupportDirectory();
  final dir = Directory('${support.path}/rattel-model');
  await dir.create(recursive: true);
  return dir;
}

Future<bool> modelReady() async {
  final dir = await modelDir();
  for (final e in kModelFiles.entries) {
    final f = File('${dir.path}/${e.key}');
    if (!await f.exists() || await f.length() != e.value) return false;
  }
  return true;
}

Future<void> downloadModel(void Function(double) onProgress) async {
  final dir = await modelDir();
  var done = 0;
  for (final e in kModelFiles.entries) {
    final f = File('${dir.path}/${e.key}');
    if (await f.exists() && await f.length() == e.value) {
      done += e.value;
      onProgress(done / kModelTotalBytes);
      continue;
    }
    final client = HttpClient();
    final req = await client.getUrl(Uri.parse(kModelBase + e.key));
    final resp = await req.close();
    if (resp.statusCode != 200) {
      client.close();
      throw Exception('فشل التنزيل: HTTP ${resp.statusCode}');
    }
    final sink = f.openWrite();
    await for (final chunk in resp) {
      sink.add(chunk);
      done += chunk.length;
      onProgress(done / kModelTotalBytes);
    }
    await sink.close();
    client.close();
    if (await f.length() != e.value) {
      throw Exception('حجم الملف غير سليم: ${e.key}');
    }
  }
}

void _recognizeEntry((SendPort, String, String) args) {
  final (sendPort, dirPath, wavName) = args;
  try {
    sherpa.initBindings();
    final recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          whisper: sherpa.OfflineWhisperModelConfig(
            encoder: '$dirPath/tiny-ar-quran-encoder.int8.onnx',
            decoder: '$dirPath/tiny-ar-quran-decoder.int8.onnx',
            language: 'ar',
            task: 'transcribe',
          ),
          tokens: '$dirPath/tiny-ar-quran-tokens.txt',
          modelType: 'whisper',
          numThreads: 4,
        ),
      ),
    );
    try {
      final wave = sherpa.readWave('$dirPath/$wavName');
      final stream = recognizer.createStream();
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      final t0 = DateTime.now();
      recognizer.decode(stream);
      final text = recognizer.getResult(stream).text;
      final ms = DateTime.now().difference(t0).inMilliseconds;
      stream.free();
      sendPort.send('$ms|$text');
    } finally {
      recognizer.free();
    }
  } catch (e) {
    sendPort.send('ERR|$e');
  }
}

Future<(int, String)> recognize(String wavName) async {
  final dir = await modelDir();
  final port = ReceivePort();
  await Isolate.spawn(_recognizeEntry, (port.sendPort, dir.path, wavName));
  final result = await port.first as String;
  final sep = result.indexOf('|');
  final head = result.substring(0, sep);
  if (head == 'ERR') throw Exception(result.substring(sep + 1));
  return (int.parse(head), result.substring(sep + 1));
}

String normalizeWord(String w) {
  var s = w.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  s = s.replaceAll(RegExp(r'[ٱإأآ]'), 'ا');
  s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  s = s.replaceAll(RegExp(r'[^ء-ي]'), '');
  return s;
}

bool wordsMatch(String expected, String heard) {
  final a = normalizeWord(expected);
  final b = normalizeWord(heard);
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  // loose: ignore internal alefs (dagger alef spellings)
  return a.replaceAll('ا', '') == b.replaceAll('ا', '');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.load();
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
    return MaterialApp(
      title: 'رتّل',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: dark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: dark ? const Color(0xFF0E0F0E) : kPaper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kGreen,
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: dark ? const Color(0xFF0E0F0E) : kPaper,
          foregroundColor: dark ? const Color(0xFFF2EFE7) : kGreen,
          elevation: 0,
          centerTitle: true,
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

// ---------- Onboarding ----------
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int page = 0;
  final nameCtrl = TextEditingController();
  final pages = const [
    (Icons.mic, 'رتّل يسمعك', 'سمّع من حفظك، والتطبيق يكشف الخطأ كلمة كلمة ويعلّم عليه في مكانه.'),
    (Icons.cloud_off, 'من غير إنترنت', 'كشف الخطأ يشتغل على جهازك بعد تنزيل نموذج الصوت مرة واحدة. لا حساب، ولا اشتراك، ولا إعلانات.'),
    (Icons.menu_book, 'حفظ ومراجعة', 'المصحف كامل بالنص العثماني، وأخطاؤك تتجمع في المراجعة عشان ترجع لها في وقتها.'),
  ];

  Future<void> finish() async {
    Store.data['name'] = nameCtrl.text.trim();
    Store.data['onboarded'] = true;
    await Store.save();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isName = page == pages.length;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: finish, child: const Text('تخطي')),
              ),
              const Spacer(),
              if (!isName) ...[
                Icon(pages[page].$1, size: 84, color: kGreen),
                const SizedBox(height: 28),
                Text(pages[page].$2,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 14),
                Text(pages[page].$3,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, height: 1.7)),
              ] else ...[
                const Icon(Icons.person_outline, size: 84, color: kGreen),
                const SizedBox(height: 28),
                const Text('اسمك إيه؟',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 10),
                const Text('اختياري، ويفضل على جهازك بس. مفيش حساب ولا كلمة سر.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.6)),
                const SizedBox(height: 20),
                TextField(
                  controller: nameCtrl,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    hintText: 'الاسم (اختياري)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i <= pages.length; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == page ? kGreen : Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kGreen),
                  onPressed: () {
                    if (isName) {
                      finish();
                    } else {
                      setState(() => page++);
                    }
                  },
                  child: Text(isName ? 'ابدأ' : 'التالي', style: const TextStyle(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Shell ----------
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayPage(onTasmee: () => goTasmee(tasmeeSurah, tasmeeFrom, tasmeeTo),
          onReview: () => setState(() => tab = 3)),
      MushafPage(onTasmee: goTasmee),
      TasmeePage(key: ValueKey(tasmeeKey), surah: tasmeeSurah, from: tasmeeFrom, to: tasmeeTo),
      ReviewPage(onTasmee: goTasmee),
      const ProgressPage(),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'اليوم'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'المصحف'),
          NavigationDestination(icon: Icon(Icons.mic_none, size: 30), selectedIcon: Icon(Icons.mic, size: 30), label: 'تسميع'),
          NavigationDestination(icon: Icon(Icons.replay_outlined), selectedIcon: Icon(Icons.replay), label: 'المراجعة'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'تقدمي'),
        ],
      ),
    );
  }
}

Widget card(BuildContext context, Widget child) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A1C1A)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kGold.withValues(alpha: 0.35)),
      ),
      child: child,
    );

// ---------- Today ----------
class TodayPage extends StatelessWidget {
  final VoidCallback onTasmee;
  final VoidCallback onReview;
  const TodayPage({super.key, required this.onTasmee, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final due = Store.review.where((r) => (r as Map)['due'] as String == todayKey() ||
        ((r)['due'] as String).compareTo(todayKey()) < 0).length;
    final name = Store.name;
    return Scaffold(
      appBar: AppBar(
        title: const Text('رتّل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'الإعدادات',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(name.isEmpty ? 'أهلًا بيك' : 'أهلًا يا $name',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('سلسلة أيامك: ${arNum(Store.streak)}',
              style: const TextStyle(fontSize: 16, color: kGold)),
          const SizedBox(height: 20),
          card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ورد اليوم', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 10),
                Text(
                  due == 0
                      ? 'مفيش مراجعة مستحقة النهارده. سمّع آية جديدة من حفظك.'
                      : 'عندك ${arNum(due)} ${due == 1 ? 'آية' : 'آيات'} للمراجعة النهارده.',
                  style: const TextStyle(fontSize: 16, height: 1.6),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kGreen),
                    onPressed: onTasmee,
                    icon: const Icon(Icons.mic),
                    label: const Text('سمّع دلوقتي', style: TextStyle(fontSize: 18)),
                  ),
                ),
                if (due > 0) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      onPressed: onReview,
                      child: const Text('روح للمراجعة', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          card(
            context,
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('إزاي بيشتغل؟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                SizedBox(height: 8),
                Text(
                  'اختار السورة والآيات من شاشة التسميع، دوس الميكروفون واقرأ من حفظك، '
                  'والنص هيظهر كلمة كلمة والغلط هيتعلم تحته بخط أحمر. '
                  'كشف الخطأ مجاني وبيشتغل من غير إنترنت بعد تنزيل نموذج الصوت مرة واحدة.',
                  style: TextStyle(fontSize: 15, height: 1.7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Mushaf ----------
class MushafPage extends StatefulWidget {
  final void Function(int, int, int) onTasmee;
  const MushafPage({super.key, required this.onTasmee});
  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final list = [
      for (var s = 1; s <= 114; s++)
        if (query.isEmpty || surahName(s).contains(query) || '$s' == query) s,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('المصحف')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => query = v.trim()),
              decoration: const InputDecoration(
                hintText: 'ابحث عن سورة بالاسم أو الرقم',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) {
                final s = list[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: kGreen.withValues(alpha: 0.12),
                    child: Text(arNum(s), style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                  ),
                  title: Text('سورة ${surahName(s)}', style: const TextStyle(fontSize: 18)),
                  subtitle: Text('${arNum(surahAyahs(s))} آية'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ReadingPage(surah: s, onTasmee: widget.onTasmee),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ReadingPage extends StatefulWidget {
  final int surah;
  final void Function(int, int, int) onTasmee;
  const ReadingPage({super.key, required this.surah, required this.onTasmee});
  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  static const audio = MethodChannel('rattel/mic');
  bool loaded = false;
  String? error;
  int? playingAyah;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    audio.setMethodCallHandler((call) async {
      if (call.method == 'audioCompleted' && mounted) {
        setState(() {
          playingAyah = null;
          paused = false;
        });
      }
    });
    Quran.load().then((_) {
      if (mounted) setState(() => loaded = true);
    }).catchError((Object e) {
      if (mounted) setState(() => error = '$e');
    });
  }

  @override
  void dispose() {
    audio.invokeMethod('stopAudio').catchError((_) => null);
    super.dispose();
  }

  Future<void> toggleAudio(int ayah) async {
    try {
      if (playingAyah == ayah && !paused) {
        await audio.invokeMethod('pauseAudio');
        setState(() => paused = true);
      } else if (playingAyah == ayah && paused) {
        await audio.invokeMethod('resumeAudio');
        setState(() => paused = false);
      } else {
        final g = globalAyah(widget.surah, ayah);
        await audio.invokeMethod('playAudio', {
          'url': 'https://cdn.islamic.network/quran/audio/128/ar.alafasy/$g.mp3',
        });
        setState(() {
          playingAyah = ayah;
          paused = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الصوت محتاج إنترنت. الخطأ: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.surah;
    return Scaffold(
      appBar: AppBar(title: Text('سورة ${surahName(s)}')),
      body: !loaded
          ? Center(
              child: error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('حصل خطأ في تحميل المصحف: $error',
                          style: const TextStyle(fontSize: 16, height: 1.6)),
                    )
                  : const CircularProgressIndicator(color: kGreen),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (s != 9)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 18),
                    child: Text(kBasmala,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 26, height: 2, color: kGreen)),
                  ),
                for (var a = 1; a <= surahAyahs(s); a++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '${Quran.ayahBody(s, a)} ﴿${arNum(a)}﴾',
                            style: TextStyle(fontSize: Store.fontSize, height: 2.1),
                          ),
                        ),
                        Column(
                          children: [
                            IconButton(
                              tooltip: 'استمع للآية',
                              icon: Icon(
                                playingAyah == a && !paused
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_outline,
                                color: kGreen,
                              ),
                              onPressed: () => toggleAudio(a),
                            ),
                            IconButton(
                              tooltip: 'سمّع الآية',
                              icon: const Icon(Icons.mic_none, color: kGold),
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onTasmee(s, a, a);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'النص العثماني من مشروع تنزيل (Tanzil) كما هو دون أي تعديل. '
                  'الصوت: مشاري راشد العفاسي، ويحتاج إنترنت.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.6),
                ),
              ],
            ),
    );
  }
}

// ---------- Tasmee ----------
class TasmeePage extends StatefulWidget {
  final int surah;
  final int from;
  final int to;
  const TasmeePage({super.key, required this.surah, required this.from, required this.to});
  @override
  State<TasmeePage> createState() => _TasmeePageState();
}

class _TasmeePageState extends State<TasmeePage> {
  static const mic = MethodChannel('rattel/mic');
  late int surah;
  late int from;
  late int to;
  bool loaded = false;
  bool? ready;
  double? progress;
  bool downloading = false;
  bool recording = false;
  bool recognizing = false;
  String status = '';
  String heardText = '';
  int peeks = 0;
  bool peekShown = false;
  List<String> expected = [];
  List<bool?> marks = []; // null = not yet, true correct, false error
  List<String> heardWords = [];
  bool done = false;
  int correctCount = 0;

  @override
  void initState() {
    super.initState();
    surah = widget.surah;
    from = widget.from;
    to = widget.to;
    Quran.load().then((_) {
      if (mounted) {
        setState(() {
          loaded = true;
          rebuildExpected();
        });
      }
    });
    modelReady().then((r) {
      if (mounted) setState(() => ready = r);
    });
  }

  void rebuildExpected() {
    expected = [];
    for (var a = from; a <= to; a++) {
      expected.addAll(Quran.ayahBody(surah, a).split(RegExp(r'\s+')).where((w) => w.isNotEmpty));
    }
    marks = List.filled(expected.length, null);
    heardWords = [];
    heardText = '';
    done = false;
    peeks = 0;
    peekShown = false;
    status = '';
  }

  Future<void> startDownload() async {
    setState(() {
      downloading = true;
      progress = 0;
      status = '';
    });
    try {
      await downloadModel((p) {
        if (mounted) setState(() => progress = p);
      });
      if (mounted) {
        setState(() {
          ready = true;
          downloading = false;
          progress = null;
          status = 'نموذج الصوت جاهز. دوس الميكروفون وسمّع.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          downloading = false;
          progress = null;
          status = 'التنزيل مكملش: $e — جرّب تاني وانت على واي فاي.';
        });
      }
    }
  }

  Future<void> toggleRecord() async {
    try {
      final dir = await modelDir();
      if (!recording) {
        setState(() {
          rebuildExpected();
          status = 'بيسجّل… اقرأ الآيات من حفظك وبعدين دوس إيقاف.';
        });
        await mic.invokeMethod('start', {'path': '${dir.path}/rec.wav'});
        setState(() => recording = true);
      } else {
        await mic.invokeMethod('stop');
        setState(() {
          recording = false;
          recognizing = true;
          status = 'جارٍ التعرف على صوتك… بياخد ثواني على الجهاز.';
        });
        final (ms, text) = await recognize('rec.wav');
        finishSession(text, ms);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        recording = false;
        recognizing = false;
        status = '$e'.contains('no_permission')
            ? 'محتاجين إذن الميكروفون. دوس سمّع تاني ووافق على الإذن.'
            : 'حصل خطأ: $e';
      });
    }
  }

  void finishSession(String text, int ms) {
    final heard = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    var hi = 0;
    var correct = 0;
    final newMarks = <bool?>[];
    for (var i = 0; i < expected.length; i++) {
      // look ahead up to 2 words to resync after an extra/misheard word
      var found = -1;
      for (var k = 0; k <= 2 && hi + k < heard.length; k++) {
        if (wordsMatch(expected[i], heard[hi + k])) {
          found = k;
          break;
        }
      }
      if (found >= 0) {
        newMarks.add(true);
        correct++;
        hi += found + 1;
      } else {
        newMarks.add(false);
        if (hi < heard.length) hi++;
      }
    }
    // save session, mistakes, review queue
    Store.sessions.add({
      'day': todayKey(),
      'surah': surah,
      'from': from,
      'to': to,
      'words': expected.length,
      'correct': correct,
      'peeks': peeks,
    });
    final missedAyahs = <int>{};
    var idx = 0;
    for (var a = from; a <= to; a++) {
      final words = Quran.ayahBody(surah, a).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      for (final w in words) {
        if (idx < newMarks.length && newMarks[idx] == false) {
          missedAyahs.add(a);
          final key = normalizeWord(w);
          if (key.isNotEmpty) {
            Store.mistakes[key] = ((Store.mistakes[key] ?? 0) as num).toInt() + 1;
          }
        }
        idx++;
      }
    }
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due = '${tomorrow.year}-${tomorrow.month}-${tomorrow.day}';
    for (final a in missedAyahs) {
      final exists = Store.review.any((r) => (r as Map)['surah'] == surah && r['ayah'] == a);
      if (!exists) Store.review.add({'surah': surah, 'ayah': a, 'due': due});
    }
    Store.save();
    setState(() {
      marks = newMarks;
      heardWords = heard;
      heardText = text;
      correctCount = correct;
      recognizing = false;
      done = true;
      status = 'خلصت في ${(ms / 1000).toStringAsFixed(1)} ثانية. '
          'النتيجة: ${arNum(correct)} من ${arNum(expected.length)} كلمات صح'
          '${peeks > 0 ? '، واختلست النظر ${arNum(peeks)} مرة' : ''}.'
          '${missedAyahs.isNotEmpty ? ' الآيات اللي فيها غلط اتضافت للمراجعة بكره.' : ''}';
    });
  }

  Widget rangePicker() {
    return card(
      context,
      Column(
        children: [
          DropdownButtonFormField<int>(
            initialValue: surah,
            decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder()),
            items: [
              for (var s = 1; s <= 114; s++)
                DropdownMenuItem(value: s, child: Text('${arNum(s)}. ${surahName(s)}')),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                surah = v;
                from = 1;
                to = 1;
                rebuildExpected();
              });
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: from,
                  decoration: const InputDecoration(labelText: 'من آية', border: OutlineInputBorder()),
                  items: [
                    for (var a = 1; a <= surahAyahs(surah); a++)
                      DropdownMenuItem(value: a, child: Text(arNum(a))),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      from = v;
                      if (to < from) to = from;
                      rebuildExpected();
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: to,
                  decoration: const InputDecoration(labelText: 'إلى آية', border: OutlineInputBorder()),
                  items: [
                    for (var a = from; a <= surahAyahs(surah) && a < from + 10; a++)
                      DropdownMenuItem(value: a, child: Text(arNum(a))),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      to = v;
                      rebuildExpected();
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget modelCard() {
    return card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('نموذج الصوت', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
          const SizedBox(height: 8),
          const Text(
            'حجم النموذج: 103589667 بايت (حوالي 103.6 ميجا). بيتنزّل مرة واحدة '
            'ويتخزن على الجهاز، وبعدها التسميع وكشف الخطأ يشتغلوا من غير إنترنت.',
            style: TextStyle(fontSize: 15, height: 1.6),
          ),
          const SizedBox(height: 14),
          if (progress != null) ...[
            LinearProgressIndicator(value: progress, color: kGreen),
            const SizedBox(height: 8),
            Text('تقدم التنزيل: ${(progress! * 100).toStringAsFixed(1)}٪'),
            const SizedBox(height: 12),
          ],
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kGreen),
            onPressed: downloading ? null : startDownload,
            child: Text(downloading ? 'جارٍ التنزيل…' : 'نزّل النموذج دلوقتي'),
          ),
          TextButton(
            onPressed: downloading
                ? null
                : () => setState(() => status = 'تمام، نزّله بعدين من هنا أو من الإعدادات. باقي التطبيق شغال.'),
            child: const Text('نزّله بعدين'),
          ),
        ],
      ),
    );
  }

  Widget wordsView() {
    final showAll = done || peekShown;
    return card(
      context,
      Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (var i = 0; i < expected.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                border: marks[i] == false
                    ? const Border(bottom: BorderSide(color: Colors.red, width: 3))
                    : null,
              ),
              child: Text(
                showAll || marks[i] != null ? expected[i] : '•••',
                style: TextStyle(
                  fontSize: Store.fontSize,
                  height: 1.6,
                  color: marks[i] == true ? kGreen : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التسميع')),
      body: !loaded
          ? const Center(child: CircularProgressIndicator(color: kGreen))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                rangePicker(),
                const SizedBox(height: 16),
                if (ready == false) ...[
                  modelCard(),
                  const SizedBox(height: 16),
                ],
                wordsView(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: done
                          ? null
                          : () => setState(() {
                                peekShown = !peekShown;
                                if (peekShown) peeks++;
                              }),
                      icon: const Icon(Icons.visibility_outlined),
                      label: Text(peekShown ? 'اخفي النص' : 'أرني'),
                    ),
                    const SizedBox(width: 12),
                    if (peeks > 0) Text('اختلاسات: ${arNum(peeks)}'),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: recording ? Colors.red.shade700 : kGreen,
                    ),
                    onPressed: (recognizing || downloading || ready != true) ? null : toggleRecord,
                    icon: recognizing
                        ? const SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(recording ? Icons.stop : Icons.mic, size: 28),
                    label: Text(
                      recognizing
                          ? 'جارٍ التعرف…'
                          : recording
                              ? 'إيقاف والتعرّف'
                              : 'سمّع بصوتك',
                      style: const TextStyle(fontSize: 19),
                    ),
                  ),
                ),
                if (ready != true && !downloading)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('نزّل نموذج الصوت الأول عشان التسميع يشتغل.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 14)),
                  ),
                if (status.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  card(context, Text(status, style: const TextStyle(fontSize: 16, height: 1.6))),
                ],
                if (done) ...[
                  const SizedBox(height: 16),
                  card(
                    context,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('النتيجة: ${arNum(correctCount)} من ${arNum(expected.length)} كلمات صح',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                        const SizedBox(height: 10),
                        Text('المتوقع: ${expected.join(' ')}',
                            style: TextStyle(fontSize: Store.fontSize - 4, height: 1.8)),
                        const SizedBox(height: 8),
                        Text('المسموع: $heardText',
                            style: TextStyle(fontSize: Store.fontSize - 4, height: 1.8)),
                        if (marks.contains(false)) ...[
                          const SizedBox(height: 10),
                          const Text('الكلمات اللي اتعلم تحتها بخط أحمر هي اللي محتاجة مراجعة.',
                              style: TextStyle(fontSize: 14, height: 1.6)),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

// ---------- Review ----------
class ReviewPage extends StatefulWidget {
  final void Function(int, int, int) onTasmee;
  const ReviewPage({super.key, required this.onTasmee});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  @override
  Widget build(BuildContext context) {
    final items = [...Store.review]
      ..sort((a, b) => ((a as Map)['due'] as String).compareTo((b as Map)['due'] as String));
    return Scaffold(
      appBar: AppBar(title: const Text('المراجعة')),
      body: items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.replay, size: 64, color: kGreen),
                    SizedBox(height: 16),
                    Text('مفيش حاجة للمراجعة لسه',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(
                      'لما تغلط في آية وانت بتسمّع، هتظهر هنا عشان تراجعها تاني يوم.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, height: 1.6),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final r = items[i] as Map;
                final s = r['surah'] as int;
                final a = r['ayah'] as int;
                final due = r['due'] as String;
                final isDue = due.compareTo(todayKey()) <= 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: card(
                    context,
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('سورة ${surahName(s)} — آية ${arNum(a)}',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(isDue ? 'مستحقة النهارده' : 'معادها: $due',
                                  style: TextStyle(
                                      fontSize: 14,
                                      color: isDue ? Colors.red.shade700 : Colors.grey)),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: kGreen),
                          onPressed: () => widget.onTasmee(s, a, a),
                          icon: const Icon(Icons.mic, size: 18),
                          label: const Text('سمّعها'),
                        ),
                        IconButton(
                          tooltip: 'شيلها من المراجعة',
                          icon: const Icon(Icons.check_circle_outline, color: kGreen),
                          onPressed: () {
                            Store.review.removeWhere(
                                (x) => (x as Map)['surah'] == s && x['ayah'] == a);
                            Store.save();
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------- Progress ----------
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final sessions = Store.sessions;
    var words = 0;
    var correct = 0;
    final ayahs = <String>{};
    for (final s in sessions) {
      final m = s as Map;
      words += (m['words'] as num).toInt();
      correct += (m['correct'] as num).toInt();
      for (var a = m['from'] as int; a <= (m['to'] as int); a++) {
        ayahs.add('${m['surah']}:$a');
      }
    }
    final accuracy = words == 0 ? 0 : (correct * 100 / words).round();
    final topMistakes = Store.mistakes.entries.toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));
    Widget stat(String label, String value) => Expanded(
          child: card(
            context,
            Column(
              children: [
                Text(value,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('تقدمي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            stat('جلسات تسميع', arNum(sessions.length)),
            const SizedBox(width: 12),
            stat('آيات سمّعتها', arNum(ayahs.length)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            stat('الدقة', '${arNum(accuracy)}٪'),
            const SizedBox(width: 12),
            stat('سلسلة أيام', arNum(Store.streak)),
          ]),
          const SizedBox(height: 20),
          card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('أكتر كلمات بتغلط فيها',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 10),
                if (topMistakes.isEmpty)
                  const Text('لسه مفيش أخطاء متسجلة. سمّع أول آية وهتظهر هنا لو غلطت.',
                      style: TextStyle(fontSize: 15, height: 1.6))
                else
                  for (final e in topMistakes.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(e.key, style: const TextStyle(fontSize: 18)),
                          Text('${arNum((e.value as num).toInt())} مرة',
                              style: const TextStyle(fontSize: 14, color: Colors.grey)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          if (sessions.isNotEmpty) ...[
            const SizedBox(height: 20),
            card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('آخر جلساتك',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                  const SizedBox(height: 10),
                  for (final s in sessions.reversed.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${(s as Map)['day']} — سورة ${surahName(s['surah'] as int)} '
                        'آية ${arNum(s['from'] as int)}${s['to'] != s['from'] ? ' إلى ${arNum(s['to'] as int)}' : ''}: '
                        '${arNum((s['correct'] as num).toInt())} من ${arNum((s['words'] as num).toInt())} كلمات صح',
                        style: const TextStyle(fontSize: 15, height: 1.6),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------- Settings ----------
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController nameCtrl;
  bool? ready;
  double? progress;
  bool downloading = false;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: Store.name);
    modelReady().then((r) {
      if (mounted) setState(() => ready = r);
    });
  }

  Future<void> download() async {
    setState(() {
      downloading = true;
      progress = 0;
    });
    try {
      await downloadModel((p) {
        if (mounted) setState(() => progress = p);
      });
      if (mounted) {
        setState(() {
          ready = true;
          downloading = false;
          progress = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        downloading = false;
        progress = null;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('التنزيل مكملش: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('الملف الشخصي',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الاسم (اختياري، على الجهاز بس)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    Store.data['name'] = v.trim();
                    Store.save();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          card(
            context,
            Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('الوضع الليلي', style: TextStyle(fontSize: 17)),
                  subtitle: Text(Store.dark ? 'شغال' : 'مقفول'),
                  value: Store.dark,
                  activeThumbColor: kGreen,
                  onChanged: (v) async {
                    Store.data['dark'] = v;
                    await Store.save();
                    if (!mounted) return;
                    setState(() {});
                    RattelApp.of(context)?.refresh();
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حجم خط المصحف', style: TextStyle(fontSize: 17)),
                  subtitle: Text('الحالي: ${arNum(Store.fontSize.round())}'),
                ),
                Slider(
                  value: Store.fontSize,
                  min: 20,
                  max: 40,
                  divisions: 20,
                  activeColor: kGreen,
                  onChanged: (v) {
                    Store.data['fontSize'] = v;
                    Store.save();
                    setState(() {});
                  },
                ),
                Text('تَبَارَكَ الَّذِي بِيَدِهِ الْمُلْكُ',
                    style: TextStyle(fontSize: Store.fontSize, height: 1.8)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('نموذج الصوت',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 8),
                Text(
                  ready == null
                      ? 'جارٍ الفحص…'
                      : ready!
                          ? 'النموذج موجود على الجهاز (103589667 بايت). التسميع يشتغل من غير إنترنت.'
                          : 'النموذج مش موجود. حجمه 103589667 بايت (حوالي 103.6 ميجا)، بيتنزّل مرة واحدة.',
                  style: const TextStyle(fontSize: 15, height: 1.6),
                ),
                if (progress != null) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: progress, color: kGreen),
                  const SizedBox(height: 6),
                  Text('تقدم التنزيل: ${(progress! * 100).toStringAsFixed(1)}٪'),
                ],
                const SizedBox(height: 12),
                if (ready == false)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kGreen),
                    onPressed: downloading ? null : download,
                    child: Text(downloading ? 'جارٍ التنزيل…' : 'نزّل النموذج'),
                  ),
                if (ready == true)
                  OutlinedButton(
                    onPressed: () async {
                      final dir = await modelDir();
                      for (final name in kModelFiles.keys) {
                        final f = File('${dir.path}/$name');
                        if (await f.exists()) await f.delete();
                      }
                      if (mounted) setState(() => ready = false);
                    },
                    child: const Text('احذف النموذج من الجهاز'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('البيانات والخصوصية',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                const SizedBox(height: 8),
                const Text(
                  'كل بياناتك على جهازك بس: الاسم، الجلسات، الأخطاء، المراجعة. '
                  'مفيش حساب ولا خادم بياخد بياناتك.',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => Directionality(
                        textDirection: TextDirection.rtl,
                        child: AlertDialog(
                          title: const Text('حذف كل البيانات؟'),
                          content: const Text(
                              'هيتمسح الاسم والجلسات والأخطاء والمراجعة من الجهاز. نموذج الصوت هيفضل موجود.'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: const Text('إلغاء')),
                            TextButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('احذف')),
                          ],
                        ),
                      ),
                    );
                    if (ok == true) {
                      final keepDark = Store.dark;
                      Store.data = {'onboarded': true, 'dark': keepDark};
                      await Store.save();
                      if (!mounted) return;
                      nameCtrl.text = '';
                      setState(() {});
                      RattelApp.of(context)?.refresh();
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('اتمسحت كل البيانات.')));
                    }
                  },
                  child: const Text('حذف كل البيانات'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          card(
            context,
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('حول التطبيق',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
                SizedBox(height: 8),
                Text(
                  'رتّل — الإصدار 1.1.0\n'
                  'تسميع وكشف خطأ مجاني على الجهاز، من غير حساب ولا اشتراك ولا إعلانات.\n'
                  'النص القرآني العثماني من مشروع تنزيل (Tanzil.net) كما هو دون تعديل، '
                  'بترخيص المشاع الإبداعي CC BY 3.0.\n'
                  'نموذج التعرف على الصوت من ترتيل (Tarteel) بصيغة sherpa-onnx.\n'
                  'صوت الآيات: مشاري راشد العفاسي، ويحتاج إنترنت للاستماع.',
                  style: TextStyle(fontSize: 15, height: 1.7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
