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
      await Isolate.spawn(_recognizeEntry, (port.sendPort, dirPath));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('رتّل — اختبار السرعة v3')),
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

void _recognizeEntry((SendPort, String) args) {
  final (sendPort, dirPath) = args;
  sherpa.initBindings();
  final out = StringBuffer();
  for (final threads in [2, 4, 8]) {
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
          numThreads: threads,
        ),
      ),
    );
    try {
      final wave = sherpa.readWave('$dirPath/test.wav');
      final stream = recognizer.createStream();
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      final t0 = DateTime.now();
      recognizer.decode(stream);
      final text = recognizer.getResult(stream).text;
      final ms = DateTime.now().difference(t0).inMilliseconds;
      stream.free();
      out.writeln('threads=$threads: ${ms}ms');
      out.writeln(text);
    } finally {
      recognizer.free();
    }
  }
  sendPort.send(out.toString());
}
