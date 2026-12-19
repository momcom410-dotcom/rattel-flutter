import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

void main() => runApp(const MaterialApp(home: TestScreen()));

const int kModelTotalBytes = 103589667; // 12926479 + 89846458 + 816730

class TestScreen extends StatefulWidget {
  const TestScreen({super.key});
  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  final List<String> lines = [];
  bool busy = false;
  bool recording = false;
  static const mic = MethodChannel('rattel/mic');
  double? progress;

  void log(String s) => setState(() => lines.add(s));

  static const base =
      'https://huggingface.co/Synthesium/quran-whisper-sherpa-onnx/resolve/main/';
  static const files = {
    'tiny-ar-quran-encoder.int8.onnx': 12926479,
    'tiny-ar-quran-decoder.int8.onnx': 89846458,
    'tiny-ar-quran-tokens.txt': 816730,
  };

  Future<void> run() async {
    setState(() {
      busy = true;
      progress = null;
      lines.clear();
    });
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/rattel-model');
      await dir.create(recursive: true);

      var downloaded = 0;
      for (final entry in files.entries) {
        final f = File('${dir.path}/${entry.key}');
        if (await f.exists() && await f.length() == entry.value) {
          downloaded += entry.value;
          continue;
        }
        final client = HttpClient();
        final req = await client.getUrl(Uri.parse(base + entry.key));
        final resp = await req.close();
        if (resp.statusCode != 200) {
          throw Exception('تنزيل ${entry.key} فشل: HTTP ${resp.statusCode}');
        }
        final sink = f.openWrite();
        await for (final chunk in resp) {
          sink.add(chunk);
          downloaded += chunk.length;
          setState(() => progress = downloaded / kModelTotalBytes);
        }
        await sink.close();
        client.close();
        final size = await f.length();
        if (size != entry.value) {
          throw Exception('حجم ${entry.key} غير سليم: $size != ${entry.value}');
        }
      }
      setState(() => progress = null);
      log('١. تنزيل النموذج: تمام');
      log('٢. ملفات النموذج جاهزة: $kModelTotalBytes بايت');

      final wavBytes = await rootBundle.load('assets/test.wav');
      final wavFile = File('${dir.path}/test.wav');
      await wavFile.writeAsBytes(wavBytes.buffer.asUint8List());

      final dirPath = dir.path;
      final port = ReceivePort();
      await Isolate.spawn(_recognizeEntry, (
        port.sendPort,
        dirPath,
        'test.wav',
      ));
      final result = await port.first as String;
      log(result);
    } catch (e) {
      log('خطأ: $e');
    } finally {
      setState(() {
        busy = false;
        progress = null;
      });
    }
  }

  Future<void> toggleRecord() async {
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/rattel-model');
      await dir.create(recursive: true);
      if (!recording) {
        await mic.invokeMethod('start', {'path': '${dir.path}/rec.wav'});
        setState(() => recording = true);
        log('بيسجّل… اقرأ الآية وبعدين دوس إيقاف');
      } else {
        await mic.invokeMethod('stop');
        setState(() {
          recording = false;
          busy = true;
        });
        log('جارٍ التعرف على صوتك…');
        final port = ReceivePort();
        await Isolate.spawn(_recognizeEntry, (
          port.sendPort,
          dir.path,
          'rec.wav',
        ));
        final result = await port.first as String;
        log(result);
        log(compareWithExpected(result));
        setState(() => busy = false);
      }
    } catch (e) {
      log('خطأ تسجيل: $e');
      setState(() {
        recording = false;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('رتّل — كشف الخطأ v5')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'حجم النموذج: 103589667 بايت (98.8 MiB، حوالي 103.6 ميجا) — بيتنزّل مرة واحدة ويتخزن على الجهاز',
              style: TextStyle(fontSize: 16, height: 1.6),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: busy ? null : run,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Text(busy ? 'جارٍ العمل…' : 'نزّل النموذج وجرّب'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: busy ? null : toggleRecord,
              child: Text(recording ? 'إيقاف والتعرّف' : 'سمّع بصوتك 🎙'),
            ),
            if (progress != null) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 8),
              Text('تقدم التنزيل: ${(progress! * 100).toStringAsFixed(1)}٪'),
            ],
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(
                  lines.join('\n'),
                  style: const TextStyle(fontSize: 18, height: 1.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _recognizeEntry((SendPort, String, String) args) {
  final (sendPort, dirPath, wavName) = args;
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
    sendPort.send('النص (${ms}ms): $text');
  } finally {
    recognizer.free();
  }
}

const expectedWords = [
  'تَبَارَكَ',
  'الَّذِي',
  'بِيَدِهِ',
  'الْمُلْكُ',
  'وَهُوَ',
  'عَلَى',
  'كُلِّ',
  'شَيْءٍ',
  'قَدِيرٌ',
];

String normalize(String w) {
  var s = w.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  s = s.replaceAll(RegExp(r'[ٱإأآ]'), 'ا');
  s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  s = s.replaceAll(RegExp(r'[^ء-ي ]'), '');
  return s;
}

String compareWithExpected(String result) {
  final heard = result
      .replaceFirst(RegExp(r'^النص \(\d+ms\): '), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final out = StringBuffer('المقارنة بالآية (الملك ١):\n');
  var correct = 0;
  for (var i = 0; i < expectedWords.length; i++) {
    final exp = expectedWords[i];
    final got = i < heard.length ? heard[i] : '—';
    final ok = normalize(exp) == normalize(got);
    if (ok) correct++;
    out.writeln(ok ? '✓ $exp' : '✗ المتوقع: $exp — سمعت: $got');
  }
  out.writeln('النتيجة: $correct من ${expectedWords.length} كلمات صح');
  return out.toString();
}
