import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'core.dart';

class TasmeePage extends StatefulWidget {
  final int surah;
  final int from;
  final int to;
  const TasmeePage(
      {super.key, required this.surah, required this.from, required this.to});
  @override
  State<TasmeePage> createState() => _TasmeePageState();
}

class _TasmeePageState extends State<TasmeePage>
    with SingleTickerProviderStateMixin {
  late int surah;
  late int from;
  late int to;
  bool loaded = false;
  bool? ready;
  double? progress;
  bool downloading = false;
  bool recording = false;
  bool recognizing = false;
  bool done = false;
  String status = '';
  String heardText = '';
  int peeks = 0;
  bool peekShown = false;
  List<String> expected = [];
  List<Mark> marks = [];
  List<String?> heardFor = [];
  int revealed = 0; // words revealed so far (partial or animated final)
  double level = 0;
  int elapsedSec = 0;
  Timer? _tick;
  Timer? _partialTimer;
  bool _partialBusy = false;
  bool liveActive = false;
  String liveNote = '';
  String _liveBase = '';
  String _liveCurrent = '';
  Completer<String>? _liveFinalWaiter;
  bool _finalizing = false;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    surah = widget.surah;
    from = widget.from;
    to = widget.to;
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
    MicChannel.install();
    MicChannel.onLevel = (l) {
      if (mounted && recording) setState(() => level = l);
    };
    MicChannel.onAutoStopped = () {
      if (mounted && recording) _finalize(auto: true);
    };
    MicChannel.onLivePartial = (text) {
      if (!mounted || !recording) return;
      _liveCurrent = text;
      _revealFromLive();
    };
    MicChannel.onLiveFinal = (text) {
      if (text.trim().isNotEmpty) {
        _liveBase = ('$_liveBase $text').trim();
        _liveCurrent = '';
        if (mounted && recording) _revealFromLive();
      }
      final w = _liveFinalWaiter;
      if (w != null && !w.isCompleted) w.complete(_liveBase);
    };
    MicChannel.onLiveError = (code) {
      // 9 = insufficient permissions, 5 = client error: live layer off.
      if ((code == 9 || code == 5 || code == -1) && mounted) {
        setState(() {
          liveActive = false;
          liveNote =
              'الظهور الفوري مش متاح على الجهاز ده (محتاج خدمة جوجل الصوتية وإنترنت). '
              'التصحيح دون إنترنت شغال وهيظهر بعد ما تخلص.';
        });
      }
    };
    Quran.load().then((_) {
      if (mounted) {
        setState(() {
          loaded = true;
          _rebuild();
        });
      }
    });
    modelReady().then((r) {
      if (!mounted) return;
      setState(() => ready = r);
      if (r) Engine.warmUp().catchError((_) {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _partialTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _rebuild() {
    expected = Quran.words(surah, from, to);
    marks = List.filled(expected.length, Mark.pending);
    heardFor = List.filled(expected.length, null);
    revealed = 0;
    heardText = '';
    done = false;
    peeks = 0;
    peekShown = false;
    status = '';
  }

  Future<void> _download() async {
    setState(() {
      downloading = true;
      progress = 0;
      status = '';
    });
    try {
      await downloadModel(Store.modelChoice, (p) {
        if (mounted) setState(() => progress = p);
      });
      await Engine.warmUp();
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

  String get _liveText => ('$_liveBase $_liveCurrent').trim();

  /// Instant reveal: as live partials arrive, correctly-read words appear
  /// in place immediately. Live layer NEVER marks red errors.
  void _revealFromLive() {
    final heard =
        _liveText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (heard.isEmpty) return;
    final result = alignWords(expected, heard);
    var prefix = 0;
    for (var i = 0; i < expected.length; i++) {
      if (result.marks[i] == Mark.correct ||
          result.marks[i] == Mark.uncertain) {
        prefix = i + 1;
      } else {
        break;
      }
    }
    if (prefix > revealed) {
      setState(() {
        for (var i = 0; i < prefix; i++) {
          marks[i] =
              result.marks[i] == Mark.error ? Mark.uncertain : result.marks[i];
          heardFor[i] = result.heardFor[i];
        }
        revealed = prefix;
      });
    }
  }

  Future<void> _start() async {
    try {
      final dir = await modelDir();
      setState(() {
        _rebuild();
        recording = true;
        elapsedSec = 0;
        level = 0;
        status = 'بيسمعك… اقرأ من حفظك، وهيقف لوحده لما تخلص.';
      });
      _liveBase = '';
      _liveCurrent = '';
      await MicChannel.channel
          .invokeMethod('start', {'path': '${dir.path}/rec.wav'});
      // Live instant-reveal layer (best effort; whisper remains the judge).
      try {
        await MicChannel.channel.invokeMethod('liveStart');
        if (mounted) {
          setState(() {
            liveActive = true;
            liveNote = 'الظهور الفوري شغال: كل كلمة تقولها صح هتظهر في مكانها.';
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            liveActive = false;
            liveNote =
                'الظهور الفوري مش متاح (محتاج خدمة جوجل الصوتية وإنترنت). '
                'التصحيح دون إنترنت شغال وهيظهر بعد ما تخلص.';
          });
        }
      }
      Engine.warmUp().catchError((_) {});
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && recording) setState(() => elapsedSec++);
      });
      // Progressive correction while he is still reciting: snapshot the
      // audio so far every few seconds and reveal matched words live.
      _partialTimer?.cancel();
      _partialTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        _partialPass();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        recording = false;
        status = '$e'.contains('no_permission')
            ? 'محتاجين إذن الميكروفون. دوس سمّع تاني ووافق على الإذن.'
            : 'حصل خطأ: $e';
      });
    }
  }

  Future<void> _partialPass() async {
    if (!recording || _partialBusy || _finalizing || elapsedSec < 3) return;
    _partialBusy = true;
    try {
      final dir = await modelDir();
      final snap = '${dir.path}/snap.wav';
      await MicChannel.channel.invokeMethod('snapshot', {'path': snap});
      if (!recording || _finalizing) return;
      final (_, text) = await Engine.recognize(snap);
      if (!mounted || !recording || _finalizing) return;
      final heard =
          text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      if (heard.isEmpty) return;
      final result = alignWords(expected, heard);
      // Reveal only a confident prefix; never show red while recording.
      var prefix = 0;
      for (var i = 0; i < expected.length; i++) {
        if (result.marks[i] == Mark.correct ||
            result.marks[i] == Mark.uncertain) {
          prefix = i + 1;
        } else {
          break;
        }
      }
      if (prefix > revealed) {
        setState(() {
          for (var i = 0; i < prefix; i++) {
            marks[i] = result.marks[i] == Mark.error
                ? Mark.uncertain
                : result.marks[i];
            heardFor[i] = result.heardFor[i];
          }
          revealed = prefix;
        });
      }
    } catch (_) {
      // Partial pass is best-effort; the final pass decides.
    } finally {
      _partialBusy = false;
    }
  }

  Future<void> _finalize({bool auto = false}) async {
    if (_finalizing) return;
    _finalizing = true;
    _tick?.cancel();
    _partialTimer?.cancel();
    try {
      final dir = await modelDir();
      if (!auto) {
        await MicChannel.channel.invokeMethod('stop');
      }
      if (!mounted) return;
      setState(() {
        recording = false;
        recognizing = true;
        level = 0;
        status = 'جارٍ التصحيح…';
      });
      // Stop live layer and collect its final transcript (short wait).
      _liveFinalWaiter = Completer<String>();
      try {
        await MicChannel.channel.invokeMethod('liveStop');
      } catch (_) {}
      final liveText = await _liveFinalWaiter!.future
          .timeout(const Duration(milliseconds: 1600),
              onTimeout: () => _liveText)
          .catchError((_) => _liveText);
      _liveFinalWaiter = null;
      final (ms, whisperText) =
          await Engine.recognize('${dir.path}/rec.wav');
      if (!mounted) return;
      // Score BOTH transcripts, keep the fairer one (fewer clear errors,
      // then more correct). Bias to the user when they disagree.
      AlignResult score(String t) => alignWords(
          expected,
          t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList());
      final wScore = score(whisperText);
      final lScore = score(liveText);
      final useLive = lScore.errors < wScore.errors ||
          (lScore.errors == wScore.errors &&
              lScore.correct > wScore.correct);
      _finish(useLive ? liveText : whisperText, ms);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        recording = false;
        recognizing = false;
        status = 'حصل خطأ: $e';
      });
    } finally {
      _finalizing = false;
    }
  }

  void _finish(String text, int ms) {
    final heard =
        text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final result = alignWords(expected, heard);
    // Save session; ONLY clear errors go to mistakes/review.
    Store.sessions.add({
      'day': todayKey(),
      'surah': surah,
      'from': from,
      'to': to,
      'words': expected.length,
      'correct': result.correct + result.uncertain,
      'peeks': peeks,
    });
    final missedAyahs = <int>{};
    var idx = 0;
    for (var a = from; a <= to; a++) {
      final words = Quran.words(surah, a, a);
      for (final w in words) {
        if (idx < result.marks.length && result.marks[idx] == Mark.error) {
          missedAyahs.add(a);
          final key = normalizeWord(w);
          if (key.isNotEmpty) {
            Store.mistakes[key] =
                ((Store.mistakes[key] ?? 0) as num).toInt() + 1;
          }
        }
        idx++;
      }
    }
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due = '${tomorrow.year}-${tomorrow.month}-${tomorrow.day}';
    for (final a in missedAyahs) {
      final exists = Store.review
          .any((r) => (r as Map)['surah'] == surah && r['ayah'] == a);
      if (!exists) Store.review.add({'surah': surah, 'ayah': a, 'due': due});
    }
    Store.save();

    final heardNothing = heard.isEmpty;
    setState(() {
      marks = result.marks;
      heardFor = result.heardFor;
      heardText = text;
      recognizing = false;
      done = true;
      status = heardNothing
          ? 'النموذج مسمعش صوت واضح المرة دي. قرّب من الميكروفون وجرّب تاني — دي مش غلطتك.'
          : result.errors == 0
              ? 'أحسنت، مفيش أخطاء واضحة. '
                  '${result.uncertain > 0 ? '${arNum(result.uncertain)} كلمات النموذج سمعها قريبة فمعلّمهاش غلط. ' : ''}'
                  'التصحيح خد ${(ms / 1000).toStringAsFixed(1)} ثانية.'
              : 'فيه ${arNum(result.errors)} ${result.errors == 1 ? 'خطأ واضح' : 'أخطاء واضحة'} متعلم تحتها بخط أحمر، '
                  'والباقي صح${result.uncertain > 0 ? ' أو قريب فمتحسبش غلط' : ''}. '
                  'الآيات اللي فيها خطأ اتضافت للمراجعة بكره.';
    });
    // Animated word-by-word reveal of the final result.
    final startFrom = revealed;
    var step = startFrom;
    Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted || step >= expected.length) {
        t.cancel();
        if (mounted) setState(() => revealed = expected.length);
        return;
      }
      step++;
      setState(() => revealed = step);
    });
  }

  void _nextAyah() {
    setState(() {
      if (to < surahAyahs(surah)) {
        from = to + 1;
        to = from;
      } else if (surah < 114) {
        surah++;
        from = 1;
        to = 1;
      }
      _rebuild();
    });
  }

  // ---------- UI ----------
  Widget _rangePicker() {
    final dark = isDark(context);
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          filled: true,
          fillColor: dark ? kDarkBg : kPaper,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kGoldSoft.withValues(alpha: 0.6)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kGoldSoft.withValues(alpha: 0.6)),
          ),
        );
    return appCard(
      context,
      Column(
        children: [
          DropdownButtonFormField<int>(
            initialValue: surah,
            decoration: deco('السورة'),
            items: [
              for (var s = 1; s <= 114; s++)
                DropdownMenuItem(
                    value: s, child: Text('${arNum(s)}. ${surahName(s)}')),
            ],
            onChanged: recording || recognizing
                ? null
                : (v) {
                    if (v == null) return;
                    setState(() {
                      surah = v;
                      from = 1;
                      to = 1;
                      _rebuild();
                    });
                  },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: from,
                  decoration: deco('من آية'),
                  items: [
                    for (var a = 1; a <= surahAyahs(surah); a++)
                      DropdownMenuItem(value: a, child: Text(arNum(a))),
                  ],
                  onChanged: recording || recognizing
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() {
                            from = v;
                            if (to < from) to = from;
                            _rebuild();
                          });
                        },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: to,
                  decoration: deco('إلى آية'),
                  items: [
                    for (var a = from;
                        a <= surahAyahs(surah) && a < from + 10;
                        a++)
                      DropdownMenuItem(value: a, child: Text(arNum(a))),
                  ],
                  onChanged: recording || recognizing
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() {
                            to = v;
                            _rebuild();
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

  Widget _modelCard() {
    final choice = Store.modelChoice;
    final total = modelTotal(choice);
    return appCard(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('نموذج الصوت', style: sectionTitle(context)),
          const SizedBox(height: 8),
          Text(
            'حجم النموذج: $total بايت (حوالي ${(total / 1000000).toStringAsFixed(1)} ميجا). '
            'بيتنزّل مرة واحدة ويتخزن على الجهاز، وبعدها التسميع وكشف الخطأ '
            'يشتغلوا من غير إنترنت ومجانًا.',
            style: const TextStyle(fontSize: 15, height: 1.6),
          ),
          const SizedBox(height: 14),
          if (progress != null) ...[
            LinearProgressIndicator(value: progress, color: kGreen),
            const SizedBox(height: 8),
            Text('تقدم التنزيل: ${(progress! * 100).toStringAsFixed(1)}٪'),
            const SizedBox(height: 12),
          ],
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: kGreen,
                minimumSize: const Size.fromHeight(50)),
            onPressed: downloading ? null : _download,
            child: Text(downloading ? 'جارٍ التنزيل…' : 'نزّل النموذج دلوقتي'),
          ),
          TextButton(
            onPressed: downloading
                ? null
                : () => setState(() => status =
                    'تمام، نزّله بعدين من هنا أو من الإعدادات. باقي التطبيق شغال.'),
            child: const Text('نزّله بعدين'),
          ),
        ],
      ),
    );
  }

  Widget _mushafPage() {
    final dark = isDark(context);
    final showAll = peekShown;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101812) : const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kGoldSoft, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          surahBand(context, surah),
          const SizedBox(height: 14),
          if (from == 1 && surah != 9)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                kBasmala,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: kMushafFont,
                  fontSize: Store.fontSize,
                  height: 1.9,
                  color: dark ? kGoldSoft : kGreenDeep,
                ),
              ),
            ),
          Wrap(
            spacing: 10,
            runSpacing: 14,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < expected.length; i++)
                _wordWidget(i, showAll),
            ],
          ),
          const SizedBox(height: 14),
          goldDivider(),
          const SizedBox(height: 8),
          Text(
            'سورة ${surahName(surah)} — ${from == to ? 'آية ${arNum(from)}' : 'الآيات ${arNum(from)} إلى ${arNum(to)}'}',
            style: TextStyle(fontSize: 13, color: mutedColor(context)),
          ),
        ],
      ),
    );
  }

  Widget _wordWidget(int i, bool showAll) {
    final dark = isDark(context);
    final isRevealed = showAll || i < revealed;
    final mark = marks[i];
    Color color = inkColor(context);
    if (isRevealed && mark == Mark.correct) {
      color = dark ? const Color(0xFF7FC8A9) : kGreen;
    } else if (isRevealed && mark == Mark.uncertain) {
      color = dark ? const Color(0xFFD9B36C) : kAmber;
    } else if (isRevealed && mark == Mark.error) {
      color = kError;
    }
    final isCurrent = recording && i == revealed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: isCurrent
            ? kListen.withValues(alpha: 0.14)
            : (isRevealed && mark == Mark.uncertain
                ? kAmber.withValues(alpha: 0.10)
                : null),
        borderRadius: BorderRadius.circular(8),
        border: isRevealed && mark == Mark.error
            ? const Border(bottom: BorderSide(color: kError, width: 3))
            : null,
      ),
      child: Text(
        isRevealed ? expected[i] : '•••',
        style: TextStyle(
          fontFamily: kMushafFont,
          fontSize: Store.fontSize,
          height: 1.7,
          color: isRevealed ? color : mutedColor(context),
        ),
      ),
    );
  }

  Widget _micButton() {
    final canRecord = ready == true && !downloading && !recognizing;
    return Column(
      children: [
        if (recording) ...[
          // live level bars
          SizedBox(
            height: 34,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (var i = 0; i < 17; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 4,
                    height: 6 +
                        26 *
                            (level.clamp(0, 0.6) / 0.6) *
                            (0.35 +
                                0.65 *
                                    math.sin((i / 16) * math.pi).abs()),
                    decoration: BoxDecoration(
                      color: kListen,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(elapsedSec ~/ 60).toString().padLeft(2, '0')}:${(elapsedSec % 60).toString().padLeft(2, '0')} — بيقف لوحده لما تسكت',
            style: TextStyle(fontSize: 14, color: mutedColor(context)),
          ),
          const SizedBox(height: 10),
        ],
        AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final ring = recording ? 10 + 12 * _pulse.value : 0.0;
            return Container(
              padding: EdgeInsets.all(ring),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kListen.withValues(alpha: recording ? 0.16 : 0),
              ),
              child: child,
            );
          },
          child: SizedBox(
            width: 92,
            height: 92,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: recording ? kError : kGreen,
                shape: const CircleBorder(),
                padding: EdgeInsets.zero,
                elevation: 4,
              ),
              onPressed: !canRecord
                  ? null
                  : () => recording ? _finalize() : _start(),
              child: recognizing
                  ? const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: Colors.white))
                  : Icon(recording ? Icons.stop : Icons.mic,
                      size: 42, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          recognizing
              ? 'جارٍ التصحيح…'
              : recording
                  ? 'دوس للإيقاف، أو اسكت وهيقف لوحده'
                  : 'سمّع بصوتك',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark(context) ? kDarkInk : kGreenDeep),
        ),
      ],
    );
  }

  Widget _resultCard() {
    final correct =
        marks.where((m) => m == Mark.correct).length;
    final uncertain =
        marks.where((m) => m == Mark.uncertain).length;
    final errors = marks.where((m) => m == Mark.error).length;
    Widget chip(String label, int n, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.withValues(alpha: 0.5)),
          ),
          child: Text('$label: ${arNum(n)}',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.bold, color: c)),
        );
    return appCard(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip('صح', correct, kGreen),
              if (uncertain > 0) chip('غير مؤكد', uncertain, kAmber),
              if (errors > 0) chip('خطأ واضح', errors, kError),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'الغير مؤكد معناه النموذج سمع الكلمة قريبة من الصح، فمتحسبتش غلط ومش هتروح للمراجعة. '
            'الأحمر بس هو الخطأ الواضح.',
            style: TextStyle(fontSize: 13.5, height: 1.6, color: mutedColor(context)),
          ),
          if (heardText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('النموذج سمعك بتقول:',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: mutedColor(context))),
            const SizedBox(height: 4),
            Text(heardText,
                style: TextStyle(
                    fontFamily: kMushafFont,
                    fontSize: Store.fontSize - 5,
                    height: 1.8)),
          ],
          if (errors > 0) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < expected.length; i++)
              if (marks[i] == Mark.error)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    'المتوقع «${expected[i]}»${heardFor[i] != null ? ' — المسموع «${heardFor[i]}»' : ' — اتسابت'}',
                    style: const TextStyle(fontSize: 15, height: 1.6),
                  ),
                ),
          ],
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _rangePicker(),
                const SizedBox(height: 16),
                if (ready == false) ...[
                  _modelCard(),
                  const SizedBox(height: 16),
                ],
                _mushafPage(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            isDark(context) ? kGoldSoft : kGreen,
                        side: BorderSide(
                            color: kGoldSoft.withValues(alpha: 0.7)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: done || recording
                          ? null
                          : () => setState(() {
                                peekShown = !peekShown;
                                if (peekShown) peeks++;
                              }),
                      icon: const Icon(Icons.visibility_outlined, size: 19),
                      label: Text(peekShown ? 'اخفي النص' : 'أرني'),
                    ),
                    const SizedBox(width: 12),
                    if (peeks > 0)
                      Text('اختلاسات: ${arNum(peeks)}',
                          style: TextStyle(color: mutedColor(context))),
                    const Spacer(),
                    if (done)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: kGreen,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _nextAyah,
                        icon: const Icon(Icons.skip_next, size: 19),
                        label: const Text('الآية اللي بعدها'),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                _micButton(),
                if (ready != true && !downloading)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('نزّل نموذج الصوت الأول عشان التسميع يشتغل.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 14, color: mutedColor(context))),
                  ),
                if (status.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  appCard(
                    context,
                    Text(status,
                        style: const TextStyle(fontSize: 16, height: 1.65)),
                  ),
                ],
                if (liveNote.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(liveActive ? Icons.bolt : Icons.cloud_off,
                          size: 17,
                          color: liveActive ? kListen : mutedColor(context)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(liveNote,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13.5,
                                height: 1.55,
                                color: mutedColor(context))),
                      ),
                    ],
                  ),
                ],
                if (done) ...[
                  const SizedBox(height: 16),
                  _resultCard(),
                ],
              ],
            ),
    );
  }
}
