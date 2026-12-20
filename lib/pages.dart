import 'package:flutter/material.dart';

import 'core.dart';
import 'main.dart' show HomeShell, RattelApp;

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
    (
      Icons.mic,
      'رتّل يسمعك',
      'سمّع من حفظك، والتطبيق يصحح لك كلمة كلمة. '
          'الغلط الواضح بس هو اللي يتعلم — لو النموذج سمعك قريب من الصح، مش هيحسبها غلط.'
    ),
    (
      Icons.cloud_off,
      'مجاني ومن غير إنترنت',
      'كشف الخطأ يشتغل على جهازك بعد تنزيل نموذج الصوت مرة واحدة. '
          'لا حساب، ولا اشتراك، ولا إعلانات، ولا نوافذ دفع.'
    ),
    (
      Icons.menu_book,
      'حفظ ومراجعة',
      'المصحف كامل بالنص العثماني، وأخطاؤك الواضحة تتجمع في المراجعة '
          'عشان ترجع لها في وقتها.'
    ),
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
    final dark = isDark(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                    onPressed: finish, child: const Text('تخطي')),
              ),
              const Spacer(),
              Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dark ? kGreenDeep : const Color(0xFFEFF3E4),
                  border: Border.all(color: kGoldSoft, width: 1.4),
                ),
                child: Icon(
                  isName ? Icons.person_outline : pages[page].$1,
                  size: 60,
                  color: dark ? kGoldSoft : kGreen,
                ),
              ),
              const SizedBox(height: 26),
              goldDivider(),
              const SizedBox(height: 22),
              Text(
                isName ? 'اسمك إيه؟' : pages[page].$2,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: dark ? kDarkInk : kGreenDeep),
              ),
              const SizedBox(height: 14),
              Text(
                isName
                    ? 'اختياري، ويفضل على جهازك بس. مفيش حساب ولا كلمة سر.'
                    : pages[page].$3,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16.5, height: 1.75, color: mutedColor(context)),
              ),
              if (isName) ...[
                const SizedBox(height: 22),
                TextField(
                  controller: nameCtrl,
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    hintText: 'الاسم (اختياري)',
                    filled: true,
                    fillColor: cardColor(context),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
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
                      width: i == page ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == page
                            ? kGreen
                            : kGoldSoft.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kGreen,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    if (isName) {
                      finish();
                    } else {
                      setState(() => page++);
                    }
                  },
                  child: Text(isName ? 'ابدأ التسميع' : 'التالي',
                      style: const TextStyle(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Today ----------
class TodayPage extends StatelessWidget {
  final VoidCallback onTasmee;
  final VoidCallback onReview;
  const TodayPage({super.key, required this.onTasmee, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final due = Store.review
        .where((r) => ((r as Map)['due'] as String).compareTo(todayKey()) <= 0)
        .length;
    final name = Store.name;
    final dark = isDark(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('رتّل'),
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(name.isEmpty ? 'أهلًا بيك' : 'أهلًا يا $name',
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.local_fire_department,
                  size: 19, color: kGold),
              const SizedBox(width: 5),
              Text('سلسلة أيامك: ${arNum(Store.streak)}',
                  style: TextStyle(fontSize: 15.5, color: mutedColor(context))),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dark
                    ? [kGreenDeep, const Color(0xFF123524)]
                    : [kGreen, const Color(0xFF1D6B3E)],
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kGoldSoft.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ورد اليوم',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                const SizedBox(height: 10),
                Text(
                  due == 0
                      ? 'مفيش مراجعة مستحقة النهارده. سمّع آية جديدة من حفظك.'
                      : 'عندك ${arNum(due)} ${due == 1 ? 'آية' : 'آيات'} للمراجعة النهارده.',
                  style: const TextStyle(
                      fontSize: 16, height: 1.65, color: Color(0xFFE8F0E4)),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: kGreenDeep,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: onTasmee,
                    icon: const Icon(Icons.mic),
                    label: const Text('سمّع دلوقتي',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ),
                if (due > 0) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: onReview,
                      child: const Text('روح للمراجعة',
                          style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('إزاي بيشتغل؟', style: sectionTitle(context)),
                const SizedBox(height: 10),
                Text(
                  'اختار السورة والآيات من شاشة التسميع، دوس الميكروفون واقرأ من حفظك. '
                  'الكلمات هتظهر وانت بتتكلم، والتسجيل هيقف لوحده لما تخلص. '
                  'التصحيح عادل: الأخضر صح، والدهبي «غير مؤكد» ومتحسبش غلط، '
                  'والأحمر بس هو الخطأ الواضح.',
                  style: TextStyle(
                      fontSize: 15.5, height: 1.75, color: mutedColor(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Mushaf index ----------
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              onChanged: (v) => setState(() => query = v.trim()),
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة بالاسم أو الرقم',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: cardColor(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: kGoldSoft.withValues(alpha: 0.6)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: kGoldSoft.withValues(alpha: 0.6)),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final s = list[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: cardColor(context),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ReadingPage(surah: s, onTasmee: widget.onTasmee),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: kGoldSoft.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark(context)
                                    ? kGreenDeep
                                    : const Color(0xFFEFF3E4),
                                border: Border.all(color: kGoldSoft),
                              ),
                              child: Text(arNum(s),
                                  style: TextStyle(
                                      color: isDark(context)
                                          ? kGoldSoft
                                          : kGreen,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('سورة ${surahName(s)}',
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 2),
                                  Text('${arNum(surahAyahs(s))} آية',
                                      style: TextStyle(
                                          fontSize: 13.5,
                                          color: mutedColor(context))),
                                ],
                              ),
                            ),
                            Text(surahName(s),
                                style: TextStyle(
                                    fontFamily: kMushafFont,
                                    fontSize: 22,
                                    color: isDark(context)
                                        ? kGoldSoft
                                        : kGreen)),
                            const SizedBox(width: 6),
                            Icon(Icons.chevron_left,
                                color: mutedColor(context)),
                          ],
                        ),
                      ),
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

// ---------- Reading ----------
class ReadingPage extends StatefulWidget {
  final int surah;
  final void Function(int, int, int) onTasmee;
  const ReadingPage({super.key, required this.surah, required this.onTasmee});
  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  bool loaded = false;
  String? error;
  int? playingAyah;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    MicChannel.install();
    MicChannel.onAudioCompleted = () {
      if (mounted) {
        setState(() {
          playingAyah = null;
          paused = false;
        });
      }
    };
    Quran.load().then((_) {
      if (mounted) setState(() => loaded = true);
    }).catchError((Object e) {
      if (mounted) setState(() => error = '$e');
    });
  }

  @override
  void dispose() {
    MicChannel.channel.invokeMethod('stopAudio').catchError((_) => null);
    super.dispose();
  }

  Future<void> toggleAudio(int ayah) async {
    try {
      if (playingAyah == ayah && !paused) {
        await MicChannel.channel.invokeMethod('pauseAudio');
        setState(() => paused = true);
      } else if (playingAyah == ayah && paused) {
        await MicChannel.channel.invokeMethod('resumeAudio');
        setState(() => paused = false);
      } else {
        final g = globalAyah(widget.surah, ayah);
        await MicChannel.channel.invokeMethod('playAudio', {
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
    final dark = isDark(context);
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF101812)
                        : const Color(0xFFFFFDF6),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kGoldSoft, width: 1.4),
                  ),
                  child: Column(
                    children: [
                      surahBand(context, s),
                      const SizedBox(height: 16),
                      if (s != 9)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            kBasmala,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: kMushafFont,
                              fontSize: Store.fontSize + 2,
                              height: 1.9,
                              color: dark ? kGoldSoft : kGreenDeep,
                            ),
                          ),
                        ),
                      for (var a = 1; a <= surahAyahs(s); a++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                          text: '${Quran.ayahBody(s, a)} '),
                                      TextSpan(
                                        text: '﴿${arNum(a)}﴾',
                                        style: TextStyle(
                                            color: dark
                                                ? kGoldSoft
                                                : kGold,
                                            fontSize: Store.fontSize - 4),
                                      ),
                                    ],
                                  ),
                                  style: TextStyle(
                                    fontFamily: kMushafFont,
                                    fontSize: Store.fontSize,
                                    height: 2.05,
                                    color: inkColor(context),
                                  ),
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
                                      color: dark ? kGoldSoft : kGreen,
                                    ),
                                    onPressed: () => toggleAudio(a),
                                  ),
                                  IconButton(
                                    tooltip: 'سمّع الآية',
                                    icon: Icon(Icons.mic_none,
                                        color: dark
                                            ? const Color(0xFF7FC8A9)
                                            : kGold),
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
                      const SizedBox(height: 12),
                      goldDivider(),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'النص العثماني من مشروع تنزيل (Tanzil) كما هو دون أي تعديل. '
                  'الصوت: مشاري راشد العفاسي، ويحتاج إنترنت.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, color: mutedColor(context), height: 1.6),
                ),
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
      ..sort((a, b) =>
          ((a as Map)['due'] as String).compareTo((b as Map)['due'] as String));
    return Scaffold(
      appBar: AppBar(title: const Text('المراجعة')),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark(context)
                            ? kGreenDeep
                            : const Color(0xFFEFF3E4),
                        border: Border.all(color: kGoldSoft, width: 1.4),
                      ),
                      child: Icon(Icons.replay,
                          size: 52,
                          color: isDark(context) ? kGoldSoft : kGreen),
                    ),
                    const SizedBox(height: 20),
                    const Text('مفيش حاجة للمراجعة لسه',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text(
                      'لما تغلط غلطة واضحة وانت بتسمّع، الآية هتظهر هنا عشان تراجعها تاني يوم.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.65,
                          color: mutedColor(context)),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final r = items[i] as Map;
                final s = r['surah'] as int;
                final a = r['ayah'] as int;
                final due = r['due'] as String;
                final isDue = due.compareTo(todayKey()) <= 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: appCard(
                    context,
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('سورة ${surahName(s)} — آية ${arNum(a)}',
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(isDue ? 'مستحقة النهارده' : 'معادها: $due',
                                  style: TextStyle(
                                      fontSize: 14,
                                      color: isDue
                                          ? kError
                                          : mutedColor(context))),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: kGreen,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => widget.onTasmee(s, a, a),
                          icon: const Icon(Icons.mic, size: 18),
                          label: const Text('سمّعها'),
                        ),
                        IconButton(
                          tooltip: 'شيلها من المراجعة',
                          icon: Icon(Icons.check_circle_outline,
                              color: isDark(context)
                                  ? const Color(0xFF7FC8A9)
                                  : kGreen),
                          onPressed: () {
                            Store.review.removeWhere((x) =>
                                (x as Map)['surah'] == s && x['ayah'] == a);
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
    Widget stat(String label, String value, IconData icon) => Expanded(
          child: appCard(
            context,
            Column(
              children: [
                Icon(icon,
                    size: 24,
                    color: isDark(context) ? kGoldSoft : kGold),
                const SizedBox(height: 8),
                Text(value,
                    style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: isDark(context)
                            ? const Color(0xFF7FC8A9)
                            : kGreen)),
                const SizedBox(height: 4),
                Text(label,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 13.5, color: mutedColor(context))),
              ],
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('تقدمي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(children: [
            stat('جلسات تسميع', arNum(sessions.length), Icons.mic_none),
            const SizedBox(width: 12),
            stat('آيات سمّعتها', arNum(ayahs.length), Icons.menu_book_outlined),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            stat('الدقة', '${arNum(accuracy)}٪', Icons.gps_fixed),
            const SizedBox(width: 12),
            stat('سلسلة أيام', arNum(Store.streak),
                Icons.local_fire_department_outlined),
          ]),
          const SizedBox(height: 20),
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('أكتر كلمات بتغلط فيها', style: sectionTitle(context)),
                const SizedBox(height: 10),
                if (topMistakes.isEmpty)
                  Text(
                      'لسه مفيش أخطاء واضحة متسجلة. سمّع أول آية وهتظهر هنا لو غلطت غلطة واضحة.',
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.65,
                          color: mutedColor(context)))
                else
                  for (final e in topMistakes.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(e.key,
                              style: const TextStyle(
                                  fontFamily: kMushafFont, fontSize: 21)),
                          Text('${arNum((e.value as num).toInt())} مرة',
                              style: TextStyle(
                                  fontSize: 14, color: mutedColor(context))),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          if (sessions.isNotEmpty) ...[
            const SizedBox(height: 20),
            appCard(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('آخر جلساتك', style: sectionTitle(context)),
                  const SizedBox(height: 10),
                  for (final s in sessions.reversed.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${(s as Map)['day']} — سورة ${surahName(s['surah'] as int)} '
                        'آية ${arNum(s['from'] as int)}${s['to'] != s['from'] ? ' إلى ${arNum(s['to'] as int)}' : ''}: '
                        '${arNum((s['correct'] as num).toInt())} من ${arNum((s['words'] as num).toInt())} كلمات صح',
                        style: const TextStyle(fontSize: 15, height: 1.65),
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
  bool? tinyReady;
  bool? baseReady;
  double? progress;
  String? downloadingChoice;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: Store.name);
    _refreshModels();
  }

  Future<void> _refreshModels() async {
    final t = await modelReady('tiny');
    final b = await modelReady('base');
    if (mounted) {
      setState(() {
        tinyReady = t;
        baseReady = b;
      });
    }
  }

  Future<void> _download(String choice) async {
    setState(() {
      downloadingChoice = choice;
      progress = 0;
    });
    try {
      await downloadModel(choice, (p) {
        if (mounted) setState(() => progress = p);
      });
      if (Store.modelChoice == choice) {
        await Engine.shutdown();
        Engine.warmUp().catchError((_) {});
      }
      await _refreshModels();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('التنزيل مكملش: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          downloadingChoice = null;
          progress = null;
        });
      }
    }
  }

  Future<void> _chooseModel(String choice) async {
    Store.data['model'] = choice;
    await Store.save();
    await Engine.shutdown();
    final ready = await modelReady(choice);
    if (ready) Engine.warmUp().catchError((_) {});
    if (mounted) setState(() {});
  }

  Widget _modelRow({
    required String choice,
    required String title,
    required String desc,
    required bool? ready,
    required int total,
  }) {
    final selected = Store.modelChoice == choice;
    final downloading = downloadingChoice == choice;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: selected ? kGreen : kGoldSoft.withValues(alpha: 0.5),
            width: selected ? 1.6 : 1),
        color: selected
            ? (isDark(context)
                ? kGreenDeep.withValues(alpha: 0.5)
                : const Color(0xFFEFF3E4))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
                  color: selected ? kGreen : mutedColor(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.bold)),
              ),
              Text(
                ready == null
                    ? '…'
                    : ready
                        ? 'موجود على الجهاز'
                        : 'مش منزّل',
                style: TextStyle(
                    fontSize: 13,
                    color: ready == true ? kGreen : mutedColor(context)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(desc,
              style: TextStyle(
                  fontSize: 14, height: 1.65, color: mutedColor(context))),
          const SizedBox(height: 6),
          Text('الحجم: $total بايت (حوالي ${(total / 1000000).toStringAsFixed(1)} ميجا)',
              style: const TextStyle(fontSize: 13.5)),
          if (downloading && progress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress, color: kGreen),
            const SizedBox(height: 6),
            Text('تقدم التنزيل: ${(progress! * 100).toStringAsFixed(1)}٪'),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (!selected)
                Expanded(
                  child: OutlinedButton(
                    onPressed: downloadingChoice != null
                        ? null
                        : () => _chooseModel(choice),
                    child: const Text('استخدمه'),
                  ),
                ),
              if (!selected && ready == false) const SizedBox(width: 10),
              if (ready == false)
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kGreen),
                    onPressed:
                        downloadingChoice != null ? null : () => _download(choice),
                    child: Text(downloading ? 'جارٍ التنزيل…' : 'نزّله'),
                  ),
                ),
              if (selected && ready == true)
                const Expanded(
                  child: Text('ده النموذج الشغال دلوقتي في التسميع.',
                      style: TextStyle(fontSize: 14, color: kGreen)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الملف الشخصي', style: sectionTitle(context)),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'الاسم (اختياري، على الجهاز بس)',
                    filled: true,
                    fillColor: isDark(context) ? kDarkBg : kPaper,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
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
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('نموذج الصوت والدقة', style: sectionTitle(context)),
                const SizedBox(height: 8),
                Text(
                  'النموذج الأكبر بيسمع أدق وبيغلط أقل في التصحيح، '
                  'بس تنزيله أكبر وتصحيحه أبطأ شوية. اختار اللي يناسبك.',
                  style: TextStyle(
                      fontSize: 14, height: 1.65, color: mutedColor(context)),
                ),
                const SizedBox(height: 14),
                _modelRow(
                  choice: 'tiny',
                  title: 'النموذج السريع',
                  desc: 'الأسرع في التصحيح، ودقته كويسة. ده الافتراضي.',
                  ready: tinyReady,
                  total: kTinyTotal,
                ),
                const SizedBox(height: 12),
                _modelRow(
                  choice: 'base',
                  title: 'النموذج الأدق',
                  desc: 'دقة أعلى في سماع الكلمات وتصحيح أعدل، مقابل تنزيل أكبر وتصحيح أبطأ.',
                  ready: baseReady,
                  total: kBaseTotal,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          appCard(
            context,
            Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('الوضع الليلي',
                      style: TextStyle(fontSize: 17)),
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
                  title: const Text('حجم خط المصحف',
                      style: TextStyle(fontSize: 17)),
                  subtitle: Text('الحالي: ${arNum(Store.fontSize.round())}'),
                ),
                Slider(
                  value: Store.fontSize,
                  min: 22,
                  max: 42,
                  divisions: 20,
                  activeColor: kGreen,
                  onChanged: (v) {
                    Store.data['fontSize'] = v;
                    Store.save();
                    setState(() {});
                  },
                ),
                Text('تَبَارَكَ الَّذِي بِيَدِهِ الْمُلْكُ',
                    style: TextStyle(
                        fontFamily: kMushafFont,
                        fontSize: Store.fontSize,
                        height: 1.9)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('البيانات والخصوصية', style: sectionTitle(context)),
                const SizedBox(height: 10),
                Text(
                  'كل بياناتك على جهازك بس: الاسم، الجلسات، الأخطاء، المراجعة. '
                  'مفيش حساب ولا خادم بياخد بياناتك، وصوتك بيتحلل على الجهاز ومبيطلعش بره.',
                  style: TextStyle(
                      fontSize: 15, height: 1.65, color: mutedColor(context)),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kError,
                    side: BorderSide(color: kError.withValues(alpha: 0.6)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    minimumSize: const Size.fromHeight(50),
                  ),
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
                      final keepModel = Store.modelChoice;
                      Store.data = {
                        'onboarded': true,
                        'dark': keepDark,
                        'model': keepModel,
                      };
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
          appCard(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('حول التطبيق', style: sectionTitle(context)),
                const SizedBox(height: 10),
                Text(
                  'رتّل — الإصدار 1.2.0\n'
                  'تسميع وكشف خطأ مجاني على الجهاز، من غير حساب ولا اشتراك ولا إعلانات.\n'
                  'النص القرآني العثماني من مشروع تنزيل (Tanzil.net) كما هو دون تعديل، '
                  'بترخيص المشاع الإبداعي CC BY 3.0.\n'
                  'نموذج التعرف على الصوت من ترتيل (Tarteel) بصيغة sherpa-onnx.\n'
                  'خط المصحف: أميري قرآن، وخط الواجهة: IBM Plex Sans Arabic (ترخيص OFL).\n'
                  'صوت الآيات: مشاري راشد العفاسي، ويحتاج إنترنت للاستماع.',
                  style: TextStyle(
                      fontSize: 15, height: 1.75, color: mutedColor(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
