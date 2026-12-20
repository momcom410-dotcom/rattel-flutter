import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  bool liveActive = false;
  String liveNote = '';
  String _liveBase = '';
  String _liveCurrent = '';
  Completer<String>? _liveFinalWaiter;
  bool _finalizing = false;
  // v8: Google SpeechRecognizer only — no on-device engine/model.
  bool instantSession = false; // SR session running
  String srLang = 'ar-EG';
  int partialCount = 0;
  int restartCount = 0;
  int consecutiveErrors = 0;
  int? lastErrorCode;
  String lastHeard = '';
  bool diagExpanded = false;
  Map<dynamic, dynamic> diag = {};
  bool permDenied = false;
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
    MicChannel.onLivePartial = (text) {
      if (!mounted || !recording) return;
      partialCount++;
      consecutiveErrors = 0;
      _liveCurrent = text;
      lastHeard = _liveText;
      _revealFromLive();
      if (diagExpanded) setState(() {});
    };
    MicChannel.onLiveReady = () {
      if (mounted && recording && instantSession) {
        setState(() => status = 'خدمة جوجل بتسمعك دلوقتي… اقرأ من حفظك.');
      }
    };
    MicChannel.onLiveSpeech = () {
      if (mounted && recording && instantSession) {
        setState(() => status = 'سامعك… كمّل، وكل كلمة صح هتظهر في مكانها.');
      }
    };
    MicChannel.onLiveFinal = (text) {
      if (text.trim().isNotEmpty) {
        _liveBase = ('$_liveBase $text').trim();
        _liveCurrent = '';
        lastHeard = _liveBase;
        if (mounted && recording) _revealFromLive();
      }
      final w = _liveFinalWaiter;
      if (w != null && !w.isCompleted) {
        w.complete(_liveBase);
        return;
      }
      // Session ended on silence: continue listening for the rest,
      // or finish if every expected word already appeared.
      if (mounted && recording && instantSession && !_finalizing) {
        if (revealed >= expected.length && expected.isNotEmpty) {
          _finalize(auto: true);
        } else {
          _restartInstant(delayMs: 300);
        }
      }
    };
    MicChannel.onLiveError = (code) {
      if (!mounted) return;
      setState(() {
        lastErrorCode = code;
        consecutiveErrors++;
      });
      if (!recording || !instantSession || _finalizing) return;
      if (code == 9) {
        // Insufficient permissions: stop and run the permission flow.
        setState(() {
          recording = false;
          liveActive = false;
          permDenied = true;
          status = 'إذن الميكروفون مش ممنوح. دوس «طلب إذن الميكروفون» تحت ووافق، '
              'أو افتح إعدادات التطبيق وفعّل الميكروفون.';
        });
        _tick?.cancel();
        return;
      }
      if ((code == 12 || code == 13) && srLang == 'ar-EG') {
        // Language not supported: fall back to ar-SA once.
        srLang = 'ar-SA';
        setState(() => status =
            'اللهجة المصرية مش مدعومة على الجهاز، بنجرّب العربية الفصحى (ar-SA)…');
        _restartInstant(delayMs: 400);
        return;
      }
      if (code == 1 || code == 2) {
        // Network error: التسميع الفوري يحتاج إنترنت. Retry a few
        // times, then stop honestly with diagnostics open.
        if (consecutiveErrors >= 3) {
          setState(() {
            recording = false;
            liveActive = false;
            diagExpanded = true;
            status = 'الإنترنت مش واصل لخدمة جوجل الصوتية (${_srErrorAr(code)}). '
                'التسميع الفوري يحتاج إنترنت وخدمة جوجل الصوتية — '
                'اتأكد من النت وجرّب تاني. التفاصيل في بطاقة التشخيص تحت.';
          });
          _tick?.cancel();
          MicChannel.channel
              .invokeMethod('liveCancel')
              .catchError((_) => null);
          _refreshDiag();
          return;
        }
        setState(() => status =
            'مشكلة شبكة مع خدمة جوجل (${_srErrorAr(code)}). بنعيد المحاولة…');
        _restartInstant(delayMs: 900);
        return;
      }
      // 6 speech timeout / 7 no match / 8 busy / 5 client / others:
      // keep listening — he may just be pausing between ayahs.
      setState(() => status = consecutiveErrors >= 3
          ? 'لسه بسمعك… (${_srErrorAr(code)}) قرّب من الميكروفون واقرأ بصوت واضح، '
              'أو دوس إيقاف لو خلصت.'
          : 'بيسمعك… اقرأ من حفظك.');
      _restartInstant(delayMs: code == 8 ? 800 : 350);
    };
    _refreshDiag();
    Quran.load().then((_) {
      if (mounted) {
        setState(() {
          loaded = true;
          _rebuild();
        });
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    MicChannel.channel.invokeMethod('liveCancel').catchError((_) => null);
    _pulse.dispose();
    super.dispose();
  }

  // ---------- v8: diagnostics + permission + instant session ----------
  Future<void> _refreshDiag() async {
    try {
      final info = await MicChannel.channel.invokeMethod('diagInfo');
      if (mounted && info is Map) setState(() => diag = info);
    } catch (_) {}
  }

  String _srErrorAr(int code) {
    switch (code) {
      case 1:
        return 'خطأ شبكة: النت قطع أو بطيء';
      case 2:
        return 'خطأ شبكة: الخدمة مش واصلة';
      case 3:
        return 'خطأ تسجيل صوت من الجهاز';
      case 4:
        return 'خطأ من خادم جوجل';
      case 5:
        return 'خطأ داخلي في خدمة التعرف';
      case 6:
        return 'مسمعش كلام في الوقت المسموح';
      case 7:
        return 'مسمعش كلمات واضحة';
      case 8:
        return 'خدمة التعرف مشغولة، بنعيد';
      case 9:
        return 'إذن الميكروفون مش ممنوح';
      case 10:
        return 'طلبات كتير على الخدمة، استنى شوية';
      case 11:
        return 'الخدمة مش متصلة';
      case 12:
        return 'اللغة دي مش مدعومة على الجهاز';
      case 13:
        return 'اللغة دي مش متاحة للتنزيل/الاستخدام';
      default:
        return 'خطأ غير معروف برقم $code';
    }
  }

  /// Permission-first: explain in Arabic, then the system dialog.
  /// Returns true only when RECORD_AUDIO is actually granted.
  Future<bool> _ensurePermission() async {
    bool granted = false;
    try {
      granted =
          await MicChannel.channel.invokeMethod('checkPermission') == true;
    } catch (_) {}
    if (granted) {
      if (mounted) setState(() => permDenied = false);
      return true;
    }
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إذن الميكروفون'),
          content: const Text(
            'عشان رتّل يسمعك وانت بتسمّع ويصححلك كلمة بكلمة، '
            'محتاج إذن الميكروفون.\n\n'
            'التسميع الفوري بيشتغل بخدمة جوجل الصوتية بالإنترنت، '
            'وصوتك بيروح لها عشان الكلمات تظهر وانت بتتكلم.\n\n'
            'دوس «موافق» وهيظهرلك طلب الإذن الرسمي من أندرويد.',
            style: TextStyle(height: 1.7),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('لأ، بعدين')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kGreen),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('موافق، اطلب الإذن')),
          ],
        ),
      ),
    );
    if (ok != true) {
      if (mounted) {
        setState(() {
          permDenied = true;
          status = 'من غير إذن الميكروفون مش هنقدر نسمعك. '
              'دوس الميكروفون تاني لما تكون جاهز توافق.';
        });
      }
      return false;
    }
    try {
      granted =
          await MicChannel.channel.invokeMethod('requestPermission') == true;
    } catch (_) {
      granted = false;
    }
    await _refreshDiag();
    if (!granted && mounted) {
      setState(() {
        permDenied = true;
        status = 'إذن الميكروفون اترفض. افتح إعدادات التطبيق من الزرار تحت '
            'وفعّل «الميكروفون»، وبعدين ارجع سمّع.';
      });
    } else if (mounted) {
      setState(() => permDenied = false);
    }
    return granted;
  }

  Future<void> _startInstantSession() async {
    await MicChannel.channel
        .invokeMethod('liveStart', {'lang': srLang});
  }

  void _restartInstant({int delayMs = 350}) {
    if (!recording || !instantSession || _finalizing) return;
    restartCount++;
    Future.delayed(Duration(milliseconds: delayMs), () async {
      if (!mounted || !recording || !instantSession || _finalizing) return;
      try {
        await _startInstantSession();
      } catch (e) {
        if (mounted) {
          setState(() {
            lastErrorCode = -2;
            status = 'خدمة جوجل الصوتية وقفت: $e — شوف بطاقة التشخيص تحت.';
          });
        }
      }
    });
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
    // 1) Permission first — never start anything without the grant.
    if (!await _ensurePermission()) return;
    await _refreshDiag();
    final srAvailable = diag['srAvailable'] == true;
    final online = diag['online'] == true;
    if (!srAvailable) {
      if (mounted) {
        setState(() {
          liveActive = false;
          diagExpanded = true;
          liveNote = 'خدمة جوجل الصوتية مش متاحة على الجهاز ده.';
          status = 'التسميع الفوري يحتاج إنترنت وخدمة جوجل الصوتية، '
              'والخدمة مش متاحة هنا. '
              '${diag['googleInstalled'] == true && diag['googleEnabled'] != true ? 'تطبيق جوجل مثبت بس مقفول — فعّله من بطاقة التشخيص تحت.' : 'اتأكد إن تطبيق جوجل مثبت ومفعّل ومحدّث.'} '
              'التفاصيل في بطاقة التشخيص تحت.';
        });
      }
      return;
    }
    try {
      setState(() {
        _rebuild();
        recording = true;
        instantSession = true;
        elapsedSec = 0;
        level = 0;
        partialCount = 0;
        restartCount = 0;
        consecutiveErrors = 0;
        lastErrorCode = null;
        lastHeard = '';
        status = 'بيجهّز خدمة جوجل الصوتية…';
      });
      _liveBase = '';
      _liveCurrent = '';
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && recording) setState(() => elapsedSec++);
      });
      // Google SpeechRecognizer owns the mic — nothing else records.
      await _startInstantSession();
      if (mounted) {
        setState(() {
          liveActive = true;
          liveNote = online
              ? 'التسميع الفوري شغال: خدمة جوجل بتسمعك، وكل كلمة صح هتظهر في مكانها وانت بتتكلم.'
              : 'النت شكله مقطوع — التسميع الفوري يحتاج إنترنت وخدمة جوجل الصوتية.';
          status = 'بيسمعك… اقرأ من حفظك.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      _tick?.cancel();
      setState(() {
        recording = false;
        instantSession = false;
        liveActive = false;
        diagExpanded = true;
        status = '$e'.contains('no_permission')
            ? 'محتاجين إذن الميكروفون. دوس سمّع تاني ووافق على الإذن.'
            : 'خدمة جوجل الصوتية مردتش: $e — شوف بطاقة التشخيص تحت.';
      });
      _refreshDiag();
    }
  }

  Future<void> _finalize({bool auto = false}) async {
    if (_finalizing) return;
    _finalizing = true;
    _tick?.cancel();
    instantSession = false;
    try {
      if (!mounted) return;
      setState(() {
        recording = false;
        recognizing = true;
        level = 0;
        status = 'جارٍ التصحيح…';
      });
      _liveFinalWaiter = Completer<String>();
      try {
        await MicChannel.channel.invokeMethod('liveStop');
      } catch (_) {}
      final liveText = await _liveFinalWaiter!.future
          .timeout(const Duration(milliseconds: 2200),
              onTimeout: () => _liveText)
          .catchError((_) => _liveText);
      _liveFinalWaiter = null;
      try {
        await MicChannel.channel.invokeMethod('liveCancel');
      } catch (_) {}
      if (!mounted) return;
      _finish(liveText, elapsedSec * 1000, instant: true);
      _refreshDiag();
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

  void _finish(String text, int ms, {bool instant = false}) {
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
          ? 'خدمة جوجل مسمعتش صوت واضح المرة دي. قرّب من الميكروفون وجرّب تاني — دي مش غلطتك.'
          : result.errors == 0
              ? 'أحسنت، مفيش أخطاء واضحة. '
                  '${result.uncertain > 0 ? '${arNum(result.uncertain)} كلمات اتسمعت قريبة فمعلّمنهاش غلط. ' : ''}'
                  '${instant ? 'الكلمات ظهرت وانت بتتكلم.' : 'التصحيح خد ${(ms / 1000).toStringAsFixed(1)} ثانية.'}'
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
    final canRecord = !recognizing;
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
            '${(elapsedSec ~/ 60).toString().padLeft(2, '0')}:${(elapsedSec % 60).toString().padLeft(2, '0')} — خدمة جوجل بتسمعك',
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
                  ? 'دوس للإيقاف والتصحيح'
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
            'الغير مؤكد معناه الكلمة اتسمعت قريبة من الصح، فمتحسبتش غلط ومش هتروح للمراجعة. '
            'الأحمر بس هو الخطأ الواضح.',
            style: TextStyle(fontSize: 13.5, height: 1.6, color: mutedColor(context)),
          ),
          if (heardText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('خدمة جوجل سمعتك بتقول:',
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

  String _diagReport() {
    String yn(dynamic v) => v == true ? 'نعم' : 'لا';
    return [
      'تقرير تشخيص رتّل 1.3.0',
      'إذن الميكروفون: ${diag['permission'] == true ? 'ممنوح' : 'مش ممنوح'}',
      'خدمة التعرف الصوتي متاحة: ${yn(diag['srAvailable'])}',
      'اسم الخدمة: ${diag['serviceName'] ?? ''} (${diag['servicePackage'] ?? ''})',
      'تطبيق جوجل مثبت: ${yn(diag['googleInstalled'])} — مفعّل: ${yn(diag['googleEnabled'])}',
      'الإنترنت واصل: ${yn(diag['online'])}',
      'أندرويد: ${diag['androidVersion'] ?? ''} (SDK ${diag['sdkInt'] ?? ''})',
      'الوضع: تسميع فوري بخدمة جوجل الصوتية (يحتاج إنترنت)',
      'لغة التعرف: $srLang',
      'نتائج جزئية وصلت: $partialCount',
      'إعادات تشغيل الجلسة: $restartCount',
      'آخر نص اتسمع: $lastHeard',
      'آخر خطأ: ${lastErrorCode == null ? 'مفيش' : '$lastErrorCode — ${_srErrorAr(lastErrorCode!)}'}',
    ].join('\n');
  }

  Widget _diagCard() {
    String yn(dynamic v) => v == true ? 'نعم' : 'لا';
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 150,
                child: Text(k,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: mutedColor(context))),
              ),
              Expanded(
                  child: Text(v,
                      style: const TextStyle(fontSize: 13.5, height: 1.55))),
            ],
          ),
        );
    return appCard(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () async {
              await _refreshDiag();
              if (mounted) setState(() => diagExpanded = !diagExpanded);
            },
            child: Row(
              children: [
                Icon(Icons.monitor_heart_outlined,
                    size: 20, color: mutedColor(context)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('تشخيص التسميع',
                        style: sectionTitle(context))),
                Icon(diagExpanded ? Icons.expand_less : Icons.expand_more,
                    color: mutedColor(context)),
              ],
            ),
          ),
          if (diagExpanded) ...[
            const SizedBox(height: 10),
            row('إذن الميكروفون',
                diag['permission'] == true ? 'ممنوح ✓' : 'مش ممنوح ✗'),
            row('خدمة جوجل الصوتية', yn(diag['srAvailable'])),
            row('اسم خدمة التعرف',
                '${diag['serviceName'] ?? ''} ${diag['servicePackage'] ?? ''}'
                    .trim()),
            row('تطبيق جوجل',
                'مثبت: ${yn(diag['googleInstalled'])} — مفعّل: ${yn(diag['googleEnabled'])}'),
            row('الإنترنت', yn(diag['online'])),
            row('الوضع الحالي', 'تسميع فوري بخدمة جوجل (يحتاج إنترنت)'),
            row('نتائج جزئية وصلت', arNum(partialCount)),
            row('آخر نص اتسمع', lastHeard.isEmpty ? 'لسه مفيش' : lastHeard),
            row('آخر خطأ',
                lastErrorCode == null
                    ? 'مفيش'
                    : 'رقم ${arNum(lastErrorCode!)} — ${_srErrorAr(lastErrorCode!)}'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await _ensurePermission();
                    await _refreshDiag();
                  },
                  icon: const Icon(Icons.mic, size: 18),
                  label: const Text('طلب إذن الميكروفون'),
                ),
                OutlinedButton.icon(
                  onPressed: () => MicChannel.channel
                      .invokeMethod('openAppSettings')
                      .catchError((_) => null),
                  icon: const Icon(Icons.settings, size: 18),
                  label: const Text('إعدادات التطبيق'),
                ),
                if (diag['googleInstalled'] == true &&
                    diag['googleEnabled'] != true)
                  OutlinedButton.icon(
                    onPressed: () => MicChannel.channel
                        .invokeMethod('openGoogleAppSettings')
                        .catchError((_) => null),
                    icon: const Icon(Icons.g_mobiledata, size: 18),
                    label: const Text('فعّل تطبيق جوجل'),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: _diagReport()));
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('اتنسخ تقرير التشخيص.')));
                    }
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('نسخ التقرير'),
                ),
              ],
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
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bolt, size: 17, color: kListen),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'التسميع الفوري يحتاج إنترنت وخدمة جوجل الصوتية — '
                        'كل كلمة صح هتظهر في مكانها وانت بتتكلم.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13.5,
                            height: 1.55,
                            color: mutedColor(context)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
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
                if (permDenied) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: kGreen,
                              minimumSize: const Size.fromHeight(48)),
                          onPressed: () async {
                            await _ensurePermission();
                            await _refreshDiag();
                          },
                          icon: const Icon(Icons.mic),
                          label: const Text('طلب إذن الميكروفون'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48)),
                          onPressed: () => MicChannel.channel
                              .invokeMethod('openAppSettings')
                              .catchError((_) => null),
                          icon: const Icon(Icons.settings),
                          label: const Text('إعدادات التطبيق'),
                        ),
                      ),
                    ],
                  ),
                ],
                if (done) ...[
                  const SizedBox(height: 16),
                  _resultCard(),
                ],
                const SizedBox(height: 16),
                _diagCard(),
              ],
            ),
    );
  }
}
