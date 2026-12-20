import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

// ---------- Identity ----------
const kGreen = Color(0xFF14532D);
const kGreenDeep = Color(0xFF0C3B21);
const kPaper = Color(0xFFF7F3EA);
const kPaperCard = Color(0xFFFFFCF4);
const kGold = Color(0xFFB8912F);
const kGoldSoft = Color(0xFFC9A96E);
const kInk = Color(0xFF1E2A22);
const kDarkBg = Color(0xFF0E1512);
const kDarkCard = Color(0xFF17211B);
const kDarkInk = Color(0xFFF2EFE7);
const kListen = Color(0xFF0E7C86); // listening teal
const kAmber = Color(0xFFB7791F); // uncertain / hint
const kError = Color(0xFFB3261E);
const kUiFont = 'PlexArabic';
const kMushafFont = 'AmiriQuran';
const kBasmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color cardColor(BuildContext c) => isDark(c) ? kDarkCard : kPaperCard;
Color inkColor(BuildContext c) => isDark(c) ? kDarkInk : kInk;
Color mutedColor(BuildContext c) =>
    isDark(c) ? const Color(0xFFA9B4AB) : const Color(0xFF5C6B60);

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

String arNum(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
String surahName(int s) => kSurahs[s - 1][0] as String;
int surahAyahs(int s) => kSurahs[s - 1][1] as int;
int globalAyah(int s, int a) => (kSurahs[s - 1][2] as int) + a; // 1-based global

// ---------- Quran text (Tanzil, verbatim) ----------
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
  static String ayahBody(int s, int a) {
    var t = ayah(s, a);
    if (a == 1 && s != 1 && s != 9 && t.startsWith(kBasmala)) {
      t = t.substring(kBasmala.length).trim();
    }
    return t;
  }

  static List<String> words(int s, int from, int to) {
    final out = <String>[];
    for (var a = from; a <= to; a++) {
      out.addAll(
          ayahBody(s, a).split(RegExp(r'\s+')).where((w) => w.isNotEmpty));
    }
    return out;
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
        data =
            jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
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
  static double get fontSize => (data['fontSize'] ?? 28).toDouble();
  static String get modelChoice => (data['model'] ?? 'tiny') as String;
  static List<dynamic> get sessions =>
      (data['sessions'] ??= []) as List<dynamic>;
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

// ---------- Voice model ----------
const kModelBase =
    'https://huggingface.co/Synthesium/quran-whisper-sherpa-onnx/resolve/main/';
const kTinyFiles = {
  'tiny-ar-quran-encoder.int8.onnx': 12926479,
  'tiny-ar-quran-decoder.int8.onnx': 89846458,
  'tiny-ar-quran-tokens.txt': 816730,
};
const kBaseFiles = {
  'base-ar-quran-encoder.int8.onnx': 29104815,
  'base-ar-quran-decoder.int8.onnx': 130659024,
  'base-ar-quran-tokens.txt': 816730,
};
const kTinyTotal = 103589667;
const kBaseTotal = 160580569;

Map<String, int> modelFiles(String choice) =>
    choice == 'base' ? kBaseFiles : kTinyFiles;
int modelTotal(String choice) => choice == 'base' ? kBaseTotal : kTinyTotal;

Future<Directory> modelDir() async {
  final support = await getApplicationSupportDirectory();
  final dir = Directory('${support.path}/rattel-model');
  await dir.create(recursive: true);
  return dir;
}

Future<bool> modelReady([String? choice]) async {
  final dir = await modelDir();
  for (final e in modelFiles(choice ?? Store.modelChoice).entries) {
    final f = File('${dir.path}/${e.key}');
    if (!await f.exists() || await f.length() != e.value) return false;
  }
  return true;
}

Future<void> downloadModel(String choice, void Function(double) onProgress) async {
  final dir = await modelDir();
  final files = modelFiles(choice);
  final total = modelTotal(choice);
  var done = 0;
  for (final e in files.entries) {
    final f = File('${dir.path}/${e.key}');
    if (await f.exists() && await f.length() == e.value) {
      done += e.value;
      onProgress(done / total);
      continue;
    }
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(kModelBase + e.key));
      final resp = await req.close();
      if (resp.statusCode != 200) {
        throw Exception('فشل التنزيل: HTTP ${resp.statusCode}');
      }
      final sink = f.openWrite();
      await for (final chunk in resp) {
        sink.add(chunk);
        done += chunk.length;
        onProgress(done / total);
      }
      await sink.close();
    } finally {
      client.close();
    }
    if (await f.length() != e.value) {
      throw Exception('حجم الملف غير سليم: ${e.key}');
    }
  }
}

// ---------- Recognition engine (warm isolate, reused) ----------
// The recognizer (90MB+ decoder) is created ONCE in a long-lived isolate
// and warmed up before recording starts, so a decode no longer pays the
// model-load cost every time. Requests are serialized; only plain
// strings/numbers cross the isolate boundary.
void _engineEntry((SendPort, String, String) args) {
  final (mainPort, dirPath, prefix) = args;
  final inbox = ReceivePort();
  mainPort.send(inbox.sendPort);
  sherpa.OfflineRecognizer? recognizer;
  try {
    sherpa.initBindings();
    recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          whisper: sherpa.OfflineWhisperModelConfig(
            encoder: '$dirPath/$prefix-ar-quran-encoder.int8.onnx',
            decoder: '$dirPath/$prefix-ar-quran-decoder.int8.onnx',
            language: 'ar',
            task: 'transcribe',
            // Host-tested on the tiny model: exact same transcript,
            // measurably faster than the -1 (pad to 30s) default.
            tailPaddings: 100,
          ),
          tokens: '$dirPath/$prefix-ar-quran-tokens.txt',
          modelType: 'whisper',
          numThreads: 4,
        ),
        decodingMethod: 'greedy_search',
      ),
    );
    mainPort.send('READY');
  } catch (e) {
    mainPort.send('ERR|$e');
    return;
  }
  inbox.listen((msg) {
    final list = msg as List;
    final id = list[0] as int;
    final wavPath = list[1] as String;
    try {
      final wave = sherpa.readWave(wavPath);
      // Trim leading/trailing silence (generous padding) so the decoder
      // works on speech only. Never trims into speech: threshold is low
      // and we keep 0.35s on both sides.
      var samples = wave.samples;
      const sr = 16000;
      var first = 0;
      while (first < samples.length && samples[first].abs() < 0.015) {
        first++;
      }
      var last = samples.length - 1;
      while (last > first && samples[last].abs() < 0.015) {
        last--;
      }
      if (first < samples.length) {
        final a = math.max(0, first - (sr * 0.35).round());
        final b = math.min(samples.length, last + 1 + (sr * 0.35).round());
        if (b - a > sr ~/ 4) samples = samples.sublist(a, b);
      }
      final stream = recognizer!.createStream();
      stream.acceptWaveform(samples: samples, sampleRate: wave.sampleRate);
      final t0 = DateTime.now();
      recognizer.decode(stream);
      final text = recognizer.getResult(stream).text;
      final ms = DateTime.now().difference(t0).inMilliseconds;
      stream.free();
      mainPort.send([id, ms, text]);
    } catch (e) {
      mainPort.send([id, -1, '$e']);
    }
  });
}

class Engine {
  static Isolate? _isolate;
  static SendPort? _toEngine;
  static ReceivePort? _fromEngine;
  static String? _loadedChoice;
  static Future<void>? _starting;
  static int _nextId = 0;
  static final Map<int, Completer<(int, String)>> _pending = {};
  static Future<void> _queue = Future.value();

  static bool get warm => _toEngine != null && _loadedChoice == Store.modelChoice;

  static Future<void> warmUp() {
    if (warm) return Future.value();
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  static Future<void> _start() async {
    await shutdown();
    final choice = Store.modelChoice;
    if (!await modelReady(choice)) return;
    final dir = await modelDir();
    final port = ReceivePort();
    _fromEngine = port;
    final ready = Completer<void>();
    port.listen((msg) {
      if (msg is SendPort) {
        _toEngine = msg;
      } else if (msg == 'READY') {
        _loadedChoice = choice;
        if (!ready.isCompleted) ready.complete();
      } else if (msg is String && msg.startsWith('ERR|')) {
        if (!ready.isCompleted) {
          ready.completeError(Exception(msg.substring(4)));
        }
      } else if (msg is List) {
        final c = _pending.remove(msg[0] as int);
        if (c == null) return;
        final ms = msg[1] as int;
        if (ms < 0) {
          c.completeError(Exception(msg[2] as String));
        } else {
          c.complete((ms, msg[2] as String));
        }
      }
    });
    _isolate = await Isolate.spawn(
        _engineEntry, (port.sendPort, dir.path, choice));
    await ready.future.timeout(const Duration(seconds: 60));
  }

  static Future<void> shutdown() async {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _toEngine = null;
    _loadedChoice = null;
    _fromEngine?.close();
    _fromEngine = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(Exception('engine stopped'));
    }
    _pending.clear();
  }

  /// Serialized decode; partial and final requests never overlap.
  static Future<(int, String)> recognize(String wavPath) {
    final run = _queue.then((_) async {
      await warmUp();
      final to = _toEngine;
      if (to == null) throw Exception('نموذج الصوت مش جاهز');
      final id = _nextId++;
      final c = Completer<(int, String)>();
      _pending[id] = c;
      to.send([id, wavPath]);
      return c.future.timeout(const Duration(seconds: 120));
    });
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }
}

// ---------- Fair scoring: صح / غير مؤكد / خطأ واضح ----------
// A false error is the worst failure. Scoring is biased strongly toward
// the user: only a clearly different or clearly skipped word is an error.
// Anything close or ambiguous is صح or غير مؤكد (never counted, never
// sent to review).
enum Mark { pending, correct, uncertain, error }

String normalizeWord(String w) {
  var s = w.replaceAll(RegExp(r'[ً-ٰٟـ]'), '');
  s = s.replaceAll(RegExp(r'[ٱإأآ]'), 'ا');
  s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي').replaceAll('ء', '');
  s = s.replaceAll(RegExp(r'[^ء-ي]'), '');
  return s;
}

const _confusable = [
  'سصث', 'زذظ', 'تط', 'دض', 'حه', 'عاأإآء', 'قك', 'بم', 'فن', 'جش', 'غي',
];

double _subCost(String a, String b) {
  if (a == b) return 0;
  for (final g in _confusable) {
    if (g.contains(a) && g.contains(b)) return 0.3;
  }
  return 1;
}

/// Similarity 0..1 between two normalized words, forgiving of the
/// letter confusions a small model makes on correct recitation.
double wordSimilarity(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 1;
  // dagger-alef / internal alef spelling differences
  if (a.replaceAll('ا', '') == b.replaceAll('ا', '')) return 0.96;
  // definite article dropped/added by the model
  String stripAl(String s) => s.startsWith('ال') && s.length > 3 ? s.substring(2) : s;
  if (stripAl(a) == stripAl(b)) return 0.94;
  final la = a.length, lb = b.length;
  var prev = List<double>.generate(lb + 1, (j) => j.toDouble());
  for (var i = 1; i <= la; i++) {
    final cur = List<double>.filled(lb + 1, 0);
    cur[0] = i.toDouble();
    for (var j = 1; j <= lb; j++) {
      final sub = prev[j - 1] + _subCost(a[i - 1], b[j - 1]);
      final del = prev[j] + 1;
      final ins = cur[j - 1] + 1;
      cur[j] = math.min(sub, math.min(del, ins));
    }
    prev = cur;
  }
  final dist = prev[lb];
  return (1 - dist / math.max(la, lb)).clamp(0, 1).toDouble();
}

class AlignResult {
  final List<Mark> marks;
  final List<String?> heardFor; // what the model heard for each expected word
  AlignResult(this.marks, this.heardFor);
  int get correct => marks.where((m) => m == Mark.correct).length;
  int get uncertain => marks.where((m) => m == Mark.uncertain).length;
  int get errors => marks.where((m) => m == Mark.error).length;
}

/// Dynamic-programming alignment between expected and heard words, with
/// merge (model joined two words) and split (model split one word)
/// transitions, so one misheard word never cascades into fake errors.
AlignResult alignWords(List<String> expected, List<String> heardRaw) {
  final n = expected.length;
  final heard = heardRaw.where((w) => normalizeWord(w).isNotEmpty).toList();
  final m = heard.length;
  final marks = List<Mark>.filled(n, Mark.uncertain);
  final heardFor = List<String?>.filled(n, null);
  if (n == 0) return AlignResult(marks, heardFor);
  if (m == 0) {
    // Model heard nothing: that is the model's failure, not the user's.
    return AlignResult(marks, heardFor);
  }
  final expN = expected.map(normalizeWord).toList();
  final heaN = heard.map(normalizeWord).toList();
  double sim(int i, int j) => wordSimilarity(expN[i], heaN[j]);
  double simMerge(int i, int j) =>
      wordSimilarity(expN[i] + expN[i + 1], heaN[j]); // 2 expected, 1 heard
  double simSplit(int i, int j) =>
      wordSimilarity(expN[i], heaN[j] + heaN[j + 1]); // 1 expected, 2 heard

  const neg = -1e9;
  final dp = List.generate(n + 1, (_) => List<double>.filled(m + 1, neg));
  final back = List.generate(n + 1, (_) => List<int>.filled(m + 1, -1));
  dp[0][0] = 0;
  // transitions: 0 match, 1 merge, 2 split, 3 skip expected, 4 extra heard
  for (var i = 0; i <= n; i++) {
    for (var j = 0; j <= m; j++) {
      final cur = dp[i][j];
      if (cur == neg) continue;
      void go(int ni, int nj, double score, int t) {
        if (score > dp[ni][nj]) {
          dp[ni][nj] = score;
          back[ni][nj] = t;
        }
      }

      if (i < n && j < m) {
        go(i + 1, j + 1, cur + (sim(i, j) - 0.30) * 2, 0);
      }
      if (i + 1 < n && j < m) {
        go(i + 2, j + 1, cur + (simMerge(i, j) - 0.30) * 2 + 0.15, 1);
      }
      if (i < n && j + 1 < m) {
        go(i + 1, j + 2, cur + (simSplit(i, j) - 0.30) * 2 + 0.15, 2);
      }
      if (i < n) go(i + 1, j, cur - 0.55, 3); // expected word skipped
      if (j < m) go(i, j + 1, cur - 0.30, 4); // extra heard word
    }
  }
  // Backtrack
  var i = n, j = m;
  final skipped = List<bool>.filled(n, false);
  Mark markFor(double s) =>
      s >= 0.70 ? Mark.correct : (s >= 0.32 ? Mark.uncertain : Mark.error);
  while (i > 0 || j > 0) {
    final t = back[i][j];
    if (t == 0) {
      marks[i - 1] = markFor(sim(i - 1, j - 1));
      heardFor[i - 1] = heard[j - 1];
      i--;
      j--;
    } else if (t == 1) {
      final s = simMerge(i - 2, j - 1);
      marks[i - 2] = markFor(s);
      marks[i - 1] = markFor(s);
      heardFor[i - 2] = heard[j - 1];
      heardFor[i - 1] = heard[j - 1];
      i -= 2;
      j--;
    } else if (t == 2) {
      final s = simSplit(i - 1, j - 2);
      marks[i - 1] = markFor(s);
      heardFor[i - 1] = '${heard[j - 2]} ${heard[j - 1]}';
      i--;
      j -= 2;
    } else if (t == 3) {
      skipped[i - 1] = true;
      marks[i - 1] = Mark.uncertain; // model may have dropped it
      i--;
    } else if (t == 4) {
      j--;
    } else {
      break; // unreachable safety
    }
  }
  // A skipped word is only a clear error when a whole run was skipped;
  // a single dropped word is the model, not the user.
  var runStart = -1;
  for (var k = 0; k <= n; k++) {
    final isSkip = k < n && skipped[k];
    if (isSkip && runStart < 0) runStart = k;
    if (!isSkip && runStart >= 0) {
      if (k - runStart >= 3) {
        for (var x = runStart; x < k; x++) {
          marks[x] = Mark.error;
        }
      }
      runStart = -1;
    }
  }
  return AlignResult(marks, heardFor);
}

// ---------- Mic / audio channel (single dispatcher) ----------
class MicChannel {
  static const channel = MethodChannel('rattel/mic');
  static void Function(double level)? onLevel;
  static VoidCallback? onAutoStopped;
  static VoidCallback? onAudioCompleted;
  static void Function(String text)? onLivePartial;
  static void Function(String text)? onLiveFinal;
  static void Function(int code)? onLiveError;
  static bool _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'level':
          onLevel?.call((call.arguments as num).toDouble());
        case 'autoStopped':
          onAutoStopped?.call();
        case 'audioCompleted':
          onAudioCompleted?.call();
        case 'livePartial':
          onLivePartial?.call(call.arguments as String);
        case 'liveFinal':
          onLiveFinal?.call(call.arguments as String);
        case 'liveError':
          onLiveError?.call((call.arguments as num).toInt());
      }
    });
  }
}

// ---------- Shared design pieces ----------
Widget goldDivider({double width = 120}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: width / 2, height: 1, color: kGoldSoft),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.brightness_1, size: 6, color: kGold),
        ),
        Container(width: width / 2, height: 1, color: kGoldSoft),
      ],
    );

/// Ornamental surah header band, mushaf style.
Widget surahBand(BuildContext context, int surah) {
  final dark = isDark(context);
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
    decoration: BoxDecoration(
      color: dark ? kGreenDeep : const Color(0xFFEFF3E4),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kGoldSoft, width: 1.2),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('۞', style: TextStyle(color: kGold, fontSize: 20)),
        const SizedBox(width: 12),
        Text(
          'سُورَةُ ${surahName(surah)}',
          style: TextStyle(
            fontFamily: kMushafFont,
            fontSize: 26,
            height: 1.4,
            color: dark ? kDarkInk : kGreenDeep,
          ),
        ),
        const SizedBox(width: 12),
        const Text('۞', style: TextStyle(color: kGold, fontSize: 20)),
      ],
    ),
  );
}

Widget appCard(BuildContext context, Widget child,
        {EdgeInsets padding = const EdgeInsets.all(18)}) =>
    Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: kGoldSoft.withValues(alpha: isDark(context) ? 0.35 : 0.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark(context) ? 0.25 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

TextStyle sectionTitle(BuildContext context) => TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.bold,
      color: isDark(context) ? kGoldSoft : kGreen,
    );
