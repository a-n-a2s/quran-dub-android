import '../usage/usage_tracker.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../asr/native_audio_decoder.dart';
import '../data/quran_database.dart';
import '../editor/media_tracks.dart';
import '../editor/project_edit_store.dart';
import '../export/video_tools.dart';
import '../editor/segment_edits.dart';
import '../editor/timeline_geometry.dart';
import '../editor/waveform.dart';
import '../export/export_request.dart';
import '../export/export_quality.dart';
import '../export/export_settings.dart';
import '../ui/app_settings.dart';
import '../overlay/ayah_font.dart';
import '../overlay/overlay_frame.dart';
import '../overlay/overlay_layout.dart';
import '../overlay/overlay_style.dart';
import '../overlay/overlay_templates.dart';
import '../overlay/overlay_timeline.dart';
import '../overlay/playback_clock.dart';
import '../overlay/snap_guides.dart';
import '../pipeline/project_input.dart';
import '../pipeline/quran_text_source.dart';
import '../pipeline/recitation_pipeline.dart';
import '../pipeline/recitation_segment.dart';
import '../pipeline/segment_builder.dart' show ayahWords;
import '../pipeline/segment_factory.dart';
import '../platform/video_info.dart';
import 'export_screen.dart';
import 'widgets/ayah_picker_dialog.dart';
import 'widgets/segment_detail_panel.dart';
import 'widgets/editor_timeline.dart';
import 'widgets/trim_bar.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../l10n/strings.dart';
import '../l10n/overlay_labels.dart';
import '../l10n/surah_names.dart';
import '../overlay/overlay_translation.dart';
import '../translations/translation_repository.dart';

// المحرر بالتصميم الجديد (طلب أنس 2026-11-28): زي CapCut — المعاينة فوق، تحتها
// سطر التشغيل (الوقت، تشغيل، تراجع/إعادة)، الخط الزمني بسهم ثابت بالنص، وشريط
// أدوات سفلي بيتغيّر حسب المحدد (آية محددة = أدوات الآية). الأدوات بتفتح لوحة
// مكان الخط الزمني (زي CapCut) وزر ✓ بيسكّرها. دايماً غامق.
const Color _gold = AyahColors.gold;
const Color _editorBg = Color(0xFF020E0A);
const Color _panelBg = Color(0xFF071A13);

ThemeData _editorTheme() {
  final base = buildAyahTheme(dark: true);
  return base.copyWith(
    scaffoldBackgroundColor: _editorBg,
    appBarTheme: base.appBarTheme.copyWith(backgroundColor: _editorBg),
  );
}

/// أدوات المحرر (كل وحدة بتفتح لوحة مكان الخط الزمني).
enum _Tool {
  elements(Icons.layers_rounded),
  // يوم 12 (طلب أنس): الخطوط والأحجام أداتان منفصلتان.
  fonts(Icons.text_fields_rounded),
  sizes(Icons.format_size_rounded),
  colors(Icons.palette_rounded),
  templates(Icons.auto_awesome_mosaic_rounded),
  details(Icons.tune_rounded),
  split(Icons.call_split_rounded),
  // يوم 11: أدوات الفيديو.
  trim(Icons.content_cut_rounded),
  audio(Icons.volume_up_rounded),
  // يوم 14: إزاحة شريط صوت التلاوة بالزمن.
  shift(Icons.swap_horiz_rounded),
  darken(Icons.brightness_6_rounded);

  final IconData icon;
  const _Tool(this.icon);

  /// الاسم بلغة الواجهة (مفاتيح `tool.*`).
  String label(BuildContext c) => c.tr('tool.$name');
}

/// لقطة للتراجع/الإعادة: المقاطع + الشكل.
class _Snapshot {
  final List<RecitationSegment> segments;
  final OverlayStyle style;

  /// يوم 13: أدوات الفيديو (القص وأجزاء الصوت) ضمن التراجع/الإعادة.
  final VideoTools tools;
  const _Snapshot(this.segments, this.style, this.tools);
}

/// المحرر 1 (يوم 9، مش التصميم النهائي يوم 22): معاينة الفيديو مع النص
/// المتزامن، **سحب العناصر بالإصبع** لأي مكان، وتبويبات: عناصر (تشغيل/إطفاء،
/// اسم القارئ) / خطوط (خط وحجم كل عنصر) / ألوان (أبيض أو أسود، شدة الظل،
/// خلفية شفافة) / قوالب (جاهزة + قوالبي). كل شي بيروح لـ [OverlayStyle] →
/// [AyahOverlayFrame] نفسه اللي بيرسم فيه التصدير، فالمعاينة = الناتج.
class OverlayEditorScreen extends StatefulWidget {
  final ProjectInput input;
  final List<RecitationSegment> segments;
  final TafsirMode initialTafsirMode;

  /// ملف الـ WAV اللي خط الأنابيب فكّه وقت التحليل (`PipelineResult.wavPath`)،
  /// لموجة الصوت بالخط الزمني بدون فك الصوت مرة ثانية. null = بنفكّه هون.
  final String? wavPath;

  /// الصلاحيات حسب الخطة (يوم 16–18 بيربطها). بالمجاني: قوالب جاهزة بس.
  final EditorCapabilities capabilities;

  const OverlayEditorScreen({
    super.key,
    required this.input,
    required this.segments,
    this.initialTafsirMode = TafsirMode.split,
    this.wavPath,
    this.capabilities = EditorCapabilities.full,
  });

  @override
  State<OverlayEditorScreen> createState() => _OverlayEditorScreenState();
}

class _OverlayEditorScreenState extends State<OverlayEditorScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, UsageTracking<OverlayEditorScreen> {
  @override
  String get usageFeature => 'editor';

  VideoPlayerController? _video;

  /// ملف تلاوة منفصل (لو مفعّل): هو الساعة الرئيسية، وصوت الفيديو مكتوم.
  VideoPlayerController? _audio;

  /// يوم 14: مع إزاحة التلاوة تصير ساعة الفيديو هي الرئيسية، وملف التلاوة
  /// يتبعها (موضعه = t − الإزاحة، وصامت قبل أوله وبعد آخره).
  VideoPlayerController? get _master => _audio != null && _recOffset == 0 ? _audio : _video;

  double get _recOffset => _audio == null ? 0 : _tools.recitationOffset;
  DateTime _lastFollow = DateTime.fromMillisecondsSinceEpoch(0);

  final PlaybackClock _clock = PlaybackClock();
  final Stopwatch _wall = Stopwatch()..start();
  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  late final Ticker _ticker;

  /// النص الظاهر هلأ (بيتغيّر بس لما المقطع أو الشفافية تتغيّر، مش كل إطار).
  final ValueNotifier<OverlayCue?> _cue = ValueNotifier<OverlayCue?>(null);
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);

  /// المستخدم عم يسحب الخط الزمني: الساعة ما بتكتب فوق موقعه.
  bool _scrubbing = false;
  bool _wasPlayingBeforeScrub = false;

  /// seek واحد بس شغّال بنفس الوقت، والأحدث بيستنى (بدل طابور seeks بيعلّق).
  bool _seekBusy = false;
  double? _seekPending;

  /// موقع التشغيل قبل سحب مقبض (بنرجعله بعد السحب).
  double? _timeBeforeHandle;

  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  DateTime _lastStyleEdit = DateTime.fromMillisecondsSinceEpoch(0);

  List<ui.Image?> _thumbs = const [];

  /// مع آية محددة: true = الأدوات على كل الآيات (العام)، false = هالآية بس.
  bool _applyToAll = false;

  /// كلمات الآية المحددة (لأداة التقسيم).
  List<String> _splitWords = const [];

  Timer? _seekTimer;
  DateTime _lastNativeSeek = DateTime.fromMillisecondsSinceEpoch(0);
  double? _seekTarget;
  _Tool? _tool;

  /// أدوات الفيديو (يوم 11): القص والصوت والتغميق. نفس القيم بالمعاينة
  /// والتصدير، وبتنحفظ مع تعديلات المشروع.
  late VideoTools _tools = VideoTools.defaultsFor(widget.input);

  /// يوم 13: المسار المحدد على الخط الزمني (فيديو/صوت المقطع/صوت التلاوة)،
  /// والجزء المحدد منه. لا يُحدَّد مسار وآية معًا.
  MediaTrack? _track;
  int? _piece;

  /// آخر كسب طُبّق على المشغّلَين (لتجنّب setVolume مع كل إطار).
  double? _lastVGain, _lastAGain;
  final GlobalKey<EditorTimelineState> _timelineKey = GlobalKey<EditorTimelineState>();

  late OverlayTimeline _timeline;
  late OverlayStyle _style;

  /// (يوم 10، المحرر 2): نسخة قابلة للتعديل من المقاطع — تغيير آية، حذف،
  /// إضافة، وتحريك الحدود كلها بتعدّل هالقائمة، وبعدين `_rebuildTimeline`
  /// بيعيد بناء [_timeline] منها. القائمة لازم تضل مرتبة بالبداية (نفس ترتيب
  /// `widget.segments` الأصلي) عشان `index` بـ [TimelineSegment] يتطابق مع
  /// منطق الجيران بـ [clampSegmentDrag].
  late List<RecitationSegment> _segments;
  ProjectEditStore? _editStore;
  WaveformPeaks? _peaks;
  int? _selectedSegment;
  QuranTextSource? _textSource;
  Timer? _saveTimer;
  final Stopwatch _dragSeek = Stopwatch();

  /// في تعديلات يدوية بهالمشروع (لزر "رجوع للتحليل الأصلي").
  bool _hasEdits = false;

  /// بصمة نتيجة التحليل الأصلية (التعديلات المحفوظة مربوطة فيها).
  late final String _baseSignature = segmentsSignature(widget.segments);

  /// اللون اختاره المستخدم بإيده → ما بنغيّره تلقائياً.
  bool _colorTouched = false;
  String? _colorNote;
  double _lastShadow = OverlayStyle.defaultShadowStrength;

  Map<int, String> _surahNames = const {};
  TemplateStore _templates = TemplateStore.memory();
  String? _error;
  bool _ready = false;

  OverlayElement? _selected;

  // سحب العناصر: أبعاد الفيديو بالبكسل، ومفاتيح لقياس مكان كل عنصر.
  final GlobalKey _videoKey = GlobalKey(debugLabel: 'editor-video');
  final Map<OverlayElement, GlobalKey> _keys = {
    for (final e in OverlayElement.values) e: GlobalKey(debugLabel: e.name),
  };
  OverlayElement? _dragEl;
  Offset _dragStart = Offset.zero;
  double _baseCx = 0, _baseTop = 0;
  Size _dragSize = Size.zero;
  bool _pinching = false;
  Map<OverlayElement, double> _pinchBase = {};
  int? _pinchSeg;

  /// خطوط الإرشاد: بتبيّن بس وقت السحب أو التكبير بإصبعين.
  final ValueNotifier<List<SnapGuide>> _guides = ValueNotifier(const []);

  /// true = تكبير/تصغير كل العناصر مع بعض بنفس النسبة، false = العنصر المختار بس.
  bool _linkSizes = false;

  /// true = الحجم لمقطع واحد بس (اللي ظاهر هلأ)، false = كل المقاطع مع بعض.
  bool _perSegment = false;

  /// رقم المقطع الظاهر هلأ (بيتحدّث مع التشغيل، لتحديث أزرار الحجم).
  final ValueNotifier<int?> _segIdx = ValueNotifier(null);

  final TextEditingController _reciterCtl = TextEditingController();
  final TextEditingController _reciterLatinCtl = TextEditingController();

  double get _wallSeconds => _wall.elapsedMicroseconds / 1e6;
  int get _w => widget.input.videoInfo.rotatedWidth;
  int get _h => widget.input.videoInfo.rotatedHeight;
  bool get _can => widget.capabilities.canCustomize;

  @override
  void initState() {
    super.initState();
    _style = OverlayStyle(tafsirMode: widget.initialTafsirMode);
    _segments = [...widget.segments];
    _rebuildTimeline();
    _ticker = createTicker((_) {
      if (!_scrubbing) _time.value = _clock.now(_wallSeconds);
      _updateCue();
      _gateVolumes();
      _followAudio();
      // يوم 11: التشغيل بيوقف عند نهاية القص (المعاينة = الناتج).
      if (_playing.value && !_scrubbing && _time.value >= _trimEnd - 0.02 && _trimEnd < _duration - 0.01) {
        _pauseAtTrimEnd();
      }
    })..start();
    _init();
    _autoPickColor();
    _loadSurahNames();
    _openTemplates();
    _openEditStore();
    _loadWaveform();
    _loadThumbs();
    RecitationPipeline.instance.textSource.then((t) {
      if (mounted) _textSource = t;
    }).catchError((_) {});
  }

  /// إعادة بناء [_timeline] من [_segments] الحالية (بعد أي تعديل يدوي).
  void _rebuildTimeline() {
    final info = widget.input.videoInfo;
    _timeline = OverlayTimeline.build(_segments,
        videoDuration: info.durationMs > 0 ? info.durationSeconds : null);
    _cueKey = null; // نجبر تحديث النص الظاهر.
  }

  String? _cueKey;

  /// تحديث [_cue] بس لما يتغيّر فعلاً (سرعة: النص العربي تقيل بالرسم).
  void _updateCue() {
    final c = _timeline.cueAt(_time.value);
    final key = c == null ? '' : '${c.item.index}|${(c.opacity * 64).round()}';
    if (key != _cueKey) {
      _cueKey = key;
      _cue.value = c;
    }
    final cur = c?.item.index;
    if (cur != _segIdx.value) _segIdx.value = cur;
  }

  /// فتح مخزن تعديلات هالمشروع، وتحميل آخر نسخة محفوظة منه لو موجودة
  /// (يوم 10، القسم 6: "التعديلات اليدوية ما تنمسح لما ترجع للمحرر"). الملف
  /// مربوط ببصمة نتيجة التحليل ([segmentsSignature]): لو المستخدم عاد التحليل
  /// وطلعت نتيجة ثانية، ما بنركّب التعديلات القديمة فوقها.
  Future<void> _openEditStore() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final store = ProjectEditStore(
          File('${dir.path}/${projectEditFileName(widget.input.videoPath)}'));
      _editStore = store;
      final saved = await store.loadEdits(base: _baseSignature);
      if (saved != null && saved.segments.isNotEmpty && mounted) {
        if (saved.tools != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _applyVolumes();
            // يوم 14: إزاحة محفوظة: ملف التلاوة إلى موضعه المنزاح.
            if (mounted && _ready && _recOffset != 0) _seekTo(_time.value, now: true);
          });
        }
        setState(() {
          _segments = saved.segments;
          _style = _style.copyWith(
              segmentScales: saved.segmentScales,
              segmentStyles: saved.segmentStyles,
              translation: saved.translation,
              reciterName: saved.reciterName,
              reciterNameLatin: saved.reciterNameLatin);
          if (saved.translation?.ayah != null) {
            _style = _style.copyWith(
                layout: _style.layout
                    .update(OverlayElement.translation, (p) => p.copyWith(enabled: true)));
          }
          if (saved.reciterName != null) _reciterCtl.text = saved.reciterName!;
          if (saved.reciterNameLatin != null) _reciterLatinCtl.text = saved.reciterNameLatin!;
          if (saved.tools != null) _tools = saved.tools!;
          _hasEdits = true;
          _rebuildTimeline();
        });
      }
    } catch (_) {
      // بدون تخزين: التعديلات بتضل بالذاكرة بس لهالجلسة.
    }
  }

  /// حفظ (مؤجّل شوي عشان السحب ما يكتب ملف بكل إطار).
  void _saveEdits({bool now = false}) {
    _hasEdits = true;
    _saveTimer?.cancel();
    void write() {
      final store = _editStore;
      if (store == null) return;
      store
          .save(_segments,
              base: _baseSignature,
              segmentScales: _style.segmentScales,
              segmentStyles: _style.segmentStyles,
              tools: _tools,
              translation: _style.translation,
              reciterName: _style.reciterName,
              reciterNameLatin: _style.reciterNameLatin)
          .catchError((_) {});
    }

    if (now) {
      write();
    } else {
      _saveTimer = Timer(const Duration(milliseconds: 600), write);
    }
  }

  /// استخراج موجة الصوت من نفس ملف الـ WAV اللي خط الأنابيب فكّه
  /// ([OverlayEditorScreen.wavPath])، أو فكّه هلأ لو مش موجود، بـ isolate عشان
  /// ما يجمّد الواجهة. الصوت = مصدر التعرف (ملف التلاوة المنفصل لو مفعّل)،
  /// لأنه هو اللي التوقيت محسوب عليه.
  Future<void> _loadWaveform() async {
    try {
      var wav = widget.wavPath;
      if (wav == null || !File(wav).existsSync()) {
        final tempDir = await getTemporaryDirectory();
        wav = await NativeAudioDecoder.ensureWav(
            widget.input.recognitionSourcePath, Directory('${tempDir.path}/wave'));
      }
      final peaks = await extractPeaksFromWavFile(wav);
      if (mounted) setState(() => _peaks = peaks);
    } catch (_) {
      // بدون موجة: الخط الزمني بيطلع بخلفية فاضية (السحب والتعديل لسا شغالين).
      if (mounted) setState(() => _peaks = WaveformPeaks.empty);
    }
  }

  /// أسماء السور من جدول `surahs` (للعنصر "اسم السورة ورقم الآية").
  Future<void> _loadSurahNames() async {
    try {
      final all = await QuranDatabase.instance.allSurahs();
      if (!mounted) return;
      setState(() => _surahNames = {for (final s in all) s.number: s.nameArabic});
    } catch (_) {
      // بدون أسماء: بيطلع "سورة 50".
    }
  }

  Future<void> _openTemplates() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final store = await TemplateStore.open(
          TemplateStorage(File('${dir.path}/overlay_templates.json')));
      if (!mounted) return;
      setState(() => _templates = store);
    } catch (_) {
      // بدون تخزين: القوالب بالذاكرة بس لهالجلسة.
    }
  }

  /// لون النص الأوضح حسب سطوع الفيديو بمنطقة النص (أسود فوق خلفية فاتحة).
  Future<void> _autoPickColor() async {
    final b = await VideoInfoReader.textBandBrightness(
        widget.input.videoInfo, widget.input.videoPath);
    if (b == null || !mounted || _colorTouched) return;
    final pick = OverlayTextColor.forBackground(b.luma, b.brightFraction);
    setState(() {
      _style = _style.copyWith(color: pick);
      _colorNote = pick == OverlayTextColor.black
          ? context.tr('ed.lightBg')
          : null;
    });
  }

  Future<void> _init() async {
    try {
      final input = widget.input;
      final video = VideoPlayerController.file(File(input.videoPath));
      _video = video;
      await video.initialize();
      if (input.useExternalAudio && input.externalAudioPath != null) {
        final audio = VideoPlayerController.file(File(input.externalAudioPath!));
        _audio = audio;
        await audio.initialize();
      }
      await _applyVolumes();
      video.addListener(_onVideoUpdate);
      _audio?.addListener(_onAudioUpdate);
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = context.tr('ed.previewError', {'e': '$e'}));
    }
  }

  void _onVideoUpdate() {
    if (identical(_master, _video)) _onPlayerUpdate();
  }

  void _onAudioUpdate() {
    if (identical(_master, _audio)) _onPlayerUpdate();
  }

  /// موضع ملف التلاوة للحظة الفيديو [t] (يوم 14: منزاح، ولا يقل عن أوله).
  Duration _audioPosFor(double t) =>
      Duration(microseconds: (math.max(0.0, t - _recOffset) * 1e6).round());

  /// هل لملف التلاوة صوت عند لحظة الفيديو [t]؟ (بإزاحة 0 دائمًا كما كان.)
  bool _audioInside(double t) {
    final a = _audio;
    if (a == null) return false;
    if (_recOffset == 0) return true;
    final p = t - _recOffset;
    final dur = a.value.duration.inMicroseconds / 1e6;
    return p >= 0 && (dur <= 0 || p < dur - 0.05);
  }

  /// تشغيل الفيديو، وملف التلاوة إن كان له صوت الآن (وإلا يبدأه [_followAudio]).
  Future<void> _playAll() async {
    await Future.wait([
      _video!.play(),
      if (_audio != null && _audioInside(_time.value)) _audio!.play(),
    ]);
  }

  /// يوم 14: مع الإزاحة يتبع ملفُ التلاوة الفيديو: يبدأ حين تصل اللحظة إلى أوله،
  /// ويقف قبله وبعد آخره، ويُعاد ضبطه إن ابتعد كثيرًا (موضع المشغّل يُحدَّث كل
  /// نصف ثانية تقريبًا، فالعتبة واسعة).
  void _followAudio() {
    final a = _audio, v = _video;
    if (a == null || v == null || _recOffset == 0 || _scrubbing) return;
    if (!a.value.isInitialized || _seekTimer != null || _seekTarget != null) return;
    final t = _time.value;
    if (!v.value.isPlaying || !_audioInside(t)) {
      if (a.value.isPlaying) a.pause();
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastFollow).inMilliseconds < 1200) return;
    final want = t - _recOffset;
    final pos = a.value.position.inMicroseconds / 1e6;
    if (!a.value.isPlaying || (pos - want).abs() > 0.8) {
      _lastFollow = now;
      a.seekTo(_audioPosFor(t)).then((_) {
        if (mounted && (_video?.value.isPlaying ?? false)) a.play();
      }).catchError((_) {});
    }
  }

  void _onPlayerUpdate() {
    final v = _master!.value;
    // بس أيقونة التشغيل (بدل setState للشاشة كلها مع كل تبليغ من المشغّل).
    _playing.value = v.isPlaying;
    // انتهى: وقّف وانتظر "تشغيل" ليرجع من البداية.
    if (v.isCompleted && _video!.value.isPlaying) {
      _video!.pause();
    }
    // seek لسا معلّق: موقع المشغّل قديم، ما نصدّقه.
    if (_seekTimer != null || _seekTarget != null) return;
    // وقت التحميل (buffering) الصورة واقفة: الساعة ما لازم تمشي لحالها.
    _clock.report(
      position: v.position.inMicroseconds / 1e6,
      wall: _wallSeconds,
      playing: v.isPlaying && !v.isBuffering,
    );
  }

  Future<void> _togglePlay() async {
    final m = _master!;
    final all = [_video!, if (_audio != null) _audio!];
    if (m.value.isPlaying) {
      await Future.wait([for (final c in all) c.pause()]);
    } else {
      final dur = m.value.duration;
      if (m.value.position >= dur - const Duration(milliseconds: 100) ||
          _time.value >= _duration - 0.1 ||
          _time.value >= _trimEnd - 0.1 ||
          _time.value < _trimStart - 0.05) {
        await _seekTo(_trimStart, now: true);
      } else if (_seekTimer != null ||
          _seekTarget != null ||
          (m.value.position.inMicroseconds / 1e6 - _time.value).abs() > 0.25) {
        // بعد سحب: المشغّل لازم يكون بنفس مكان الخط قبل ما يبلّش.
        await _seekTo(_time.value, now: true);
      }
      await _playAll();
    }
  }

  Future<void> _seek(Duration to) => _seekTo(to.inMicroseconds / 1e6, now: true);

  /// seek مضبوط: النص والخط الزمني بيتحدّثوا فوراً، والمشغّل بياخد **آخر** موقع
  /// مطلوب بس، وبحد أقصى seek كل 150ms (وقت السحب). `seekTo` تبع video_player
  /// بيرجع قبل ما ExoPlayer يخلّص، فطابور seeks سريع كان بيعلّق الصورة لثواني
  /// بعد "تشغيل" (بلاغ أنس 2026-11-28: الخط بيمشي والفيديو واقف).
  Future<void> _seekTo(double seconds, {bool now = false}) async {
    final t = seconds.clamp(0.0, _duration).toDouble();
    _time.value = t;
    _updateCue();
    if (_video == null) return;
    _seekTarget = t;
    final since = DateTime.now().difference(_lastNativeSeek).inMilliseconds;
    if (!now && since < 150) {
      _seekTimer ??= Timer(Duration(milliseconds: 150 - since), _flushSeek);
      return;
    }
    await _flushSeek();
  }

  Future<void> _flushSeek() async {
    _seekTimer?.cancel();
    _seekTimer = null;
    final t = _seekTarget;
    if (t == null || _video == null) return;
    _seekTarget = null;
    _lastNativeSeek = DateTime.now();
    try {
      final d = Duration(microseconds: (t * 1e6).round());
      await Future.wait([_video!.seekTo(d), if (_audio != null) _audio!.seekTo(_audioPosFor(t))]);
    } catch (_) {
      // المشغّل انسكّر.
    }
    if (!mounted || _master == null) return;
    _clock.report(position: t, wall: _wallSeconds, playing: false);
  }

  // ------------------------ السحب على الخط الزمني ------------------------

  void _onScrubStart() {
    _scrubbing = true;
    _wasPlayingBeforeScrub = _master?.value.isPlaying ?? false;
    if (_wasPlayingBeforeScrub) {
      for (final c in [_video!, if (_audio != null) _audio!]) {
        c.pause();
      }
    }
  }

  void _onScrub(double t) => _seekTo(t);

  void _onScrubEnd() {
    _scrubbing = false;
    // seek أخير بالمكان بالضبط (بدل ما يضل طلب معلّق).
    _seekTo(_time.value, now: true);
  }

  // --------------------------- تراجع / إعادة ---------------------------

  _Snapshot get _snap => _Snapshot(List.of(_segments), _style, _tools);

  void _checkpoint() {
    _undo.add(_snap);
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void _restore(_Snapshot s) {
    setState(() {
      _segments = List.of(s.segments);
      _style = s.style;
      _tools = s.tools;
      if (_track != null && _piece != null && _piece! >= _trackPieces(_track!).length) _piece = null;
      if (_selectedSegment != null && _selectedSegment! >= _segments.length) {
        _selectedSegment = null;
      }
      _rebuildTimeline();
    });
    _updateCue();
    _applyVolumes();
    _saveEdits();
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    HapticFeedback.selectionClick();
    _redo.add(_snap);
    _restore(_undo.removeLast());
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    HapticFeedback.selectionClick();
    _undo.add(_snap);
    _restore(_redo.removeLast());
  }

  /// الصور المصغّرة لمسار الفيديو (بالخلفية، بعد ما المحرر يفتح).
  Future<void> _loadThumbs() async {
    try {
      final info = widget.input.videoInfo;
      final dur = info.durationSeconds > 0 ? info.durationSeconds : _duration;
      final count = dur.isFinite ? dur.round().clamp(4, 40) : 12;
      final bytes = await VideoInfoReader.thumbnails(widget.input.videoPath,
          durationMs: info.durationMs, count: count, height: 112,
          portrait: info.rotatedHeight > info.rotatedWidth);
      final out = <ui.Image?>[];
      for (final b in bytes) {
        if (b.isEmpty) {
          out.add(null);
          continue;
        }
        try {
          final codec = await ui.instantiateImageCodec(b);
          final f = await codec.getNextFrame();
          out.add(f.image);
        } catch (_) {
          out.add(null);
        }
      }
      if (mounted && out.any((e) => e != null)) {
        setState(() => _thumbs = out);
      } else {
        for (final i in out) {
          i?.dispose();
        }
      }
    } catch (_) {
      // بدون صور: شريط فيلم بسيط.
    }
  }

  Future<void> _openExport() async {
    final all = [_video!, if (_audio != null) _audio!];
    await Future.wait([for (final c in all) c.pause()]);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExportScreen(
        request: ExportRequest(
          input: widget.input,
          segments: _segments,
          style: _style,
          surahNames: _surahNames,
          tools: _tools,
          translations: _trTexts,
          quality: _quality.quality,
        ),
      ),
    ));
  }

  // ------------------------- دقة التصدير (يوم 14) -------------------------

  List<QualityOption> get _qualityOptions => qualityOptions(
      width: _w, height: _h, planCap: widget.capabilities.maxExportShortSide);

  QualityOption get _quality =>
      pickQuality(_qualityOptions, preferred: AppSettings.exportShortSide.value);

  Future<void> _openQuality() async {
    final opts = _qualityOptions;
    final current = _quality;
    final fps = widget.input.videoInfo.fps;
    final dur = _duration > 0 ? _tools.trimmedDuration(_duration) : 0.0;
    final picked = await showModalBottomSheet<QualityOption>(
      context: context,
      backgroundColor: _panelBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.8;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 2),
                  child: FitText(context.tr('eq.title'),
                      style: const TextStyle(
                          fontFamily: kUiFont,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: Text(
                      context.tr('eq.source', {'res': '\u2066$_w×$_h\u2069'}),
                      style: const TextStyle(
                          fontFamily: kUiFont, fontSize: 13, color: Colors.white60)),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final o in opts.reversed)
                        _qualityRow(ctx, o, o.shortSide == current.shortSide, fps, dur),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                  child: Text(context.tr('eq.hint'),
                      style: const TextStyle(
                          fontFamily: kUiFont, fontSize: 12, color: Colors.white54)),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !picked.enabled || !mounted) return;
    await AppSettings.setExportShortSide(picked.shortSide);
    if (mounted) setState(() {});
  }

  Widget _qualityRow(BuildContext ctx, QualityOption o, bool selected, double fps, double dur) {
    final String sub;
    if (o.state == QualityState.aboveSource) {
      sub = ctx.tr('eq.aboveSource');
    } else if (o.state == QualityState.abovePlan) {
      sub = ctx.tr('eq.abovePlan');
    } else {
      final size = exportSizeFor(_w, _h, quality: o.quality);
      final bytes = estimateOutputBytes(videoBitrateFor(size, fps), dur,
          hasAudio: widget.input.videoInfo.hasAudioTrack || _hasExternal);
      final mb = (bytes / (1024 * 1024));
      sub = ctx.tr('eq.estimate', {
        'size': '\u2066${size.width}×${size.height}\u2069',
        'mb': mb < 10 ? mb.toStringAsFixed(1) : mb.round().toString(),
      });
    }
    final enabled = o.enabled;
    final label = o.isOriginal ? '${ctx.tr('eq.original')} · ${o.label}' : o.label;
    return InkWell(
      onTap: enabled ? () => Navigator.of(ctx).pop(o) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            Icon(
              !enabled
                  ? (o.state == QualityState.abovePlan
                      ? Icons.lock_outline_rounded
                      : Icons.block_rounded)
                  : (selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded),
              size: 22,
              color: selected ? _gold : (enabled ? Colors.white70 : Colors.white30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitText(label,
                      style: TextStyle(
                          fontFamily: kUiFont,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? _gold
                              : (enabled ? Colors.white : Colors.white38))),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: TextStyle(
                          fontFamily: kUiFont,
                          fontSize: 12,
                          color: enabled ? Colors.white60 : Colors.white38)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      _editStore
          ?.save(_segments, base: _baseSignature,
              segmentScales: _style.segmentScales,
              segmentStyles: _style.segmentStyles,
              tools: _tools,
              translation: _style.translation,
              reciterName: _style.reciterName,
              reciterNameLatin: _style.reciterNameLatin)
          .catchError((_) {});
    }
    _seekTimer?.cancel();
    _ticker.dispose();
    _video?.removeListener(_onVideoUpdate);
    _audio?.removeListener(_onAudioUpdate);
    _video?.dispose();
    _audio?.dispose();
    _time.dispose();
    _cue.dispose();
    _playing.dispose();
    for (final i in _thumbs) {
      i?.dispose();
    }
    _guides.dispose();
    _segIdx.dispose();
    _reciterCtl.dispose();
    _reciterLatinCtl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // تعديل الشكل
  // ---------------------------------------------------------------------

  /// الآية اللي التعديلات بتنطبّق عليها لحالها (null = الشكل العام لكل الآيات).
  /// لما تكون آية محددة، كل الأدوات (وسحب العناصر بالمعاينة) بتشتغل عليها هي
  /// بس، إلا لو المستخدم اختار "كل الآيات".
  int? get _scopeSeg {
    final sel = _selectedSegment;
    if (sel == null || _applyToAll || sel >= _segments.length) return null;
    return _segments[sel].isVisible ? sel : null;
  }

  /// الشكل اللي عم يتعدّل هلأ (العام، أو شكل الآية المحددة).
  OverlayStyle get _es {
    final seg = _scopeSeg;
    return seg == null ? _style : _style.forSegment(seg);
  }

  /// كل مقاطع نفس الآية (الأجزاء) اللي المقطع [i] منها.
  List<int> _groupOf(int i) {
    final (from, to) = readingGroupAt(_segments, i);
    return [for (var k = from; k <= to; k++) k];
  }

  void _setStyle(OverlayStyle s) {
    // تغييرات متتالية (سلايدر، سحب) = خطوة تراجع وحدة.
    final now = DateTime.now();
    if (now.difference(_lastStyleEdit).inMilliseconds > 700) _checkpoint();
    _lastStyleEdit = now;
    final seg = _scopeSeg;
    if (seg == null) {
      // "كل الآيات": التغيير بينطبّق كمان على الآيات اللي إلها شكل خاص.
      final old = _style;
      final carried = s.segmentStyles.isEmpty
          ? s.segmentStyles
          : {for (final e in s.segmentStyles.entries) e.key: e.value.carryChanges(old, s)};
      setState(() => _style = s.copyWith(segmentStyles: carried));
      if (carried.isNotEmpty) _saveEdits();
      return;
    }
    // شكل خاص بهالآية (كل أجزائها)، والحجم الخاص القديم بينطوي جواه.
    final own = s.copyWith(
        reciterName: '', segmentScales: const {}, segmentStyles: const {});
    final styles = {..._style.segmentStyles};
    final scales = {..._style.segmentScales};
    // المقطع المحدد بس (طلب أنس: كل قطعة على الخط الزمني لحالها).
    styles[seg] = own;
    scales.remove(seg);
    setState(() => _style = _style.copyWith(segmentStyles: styles, segmentScales: scales));
    _saveEdits();
  }

  /// رجّع الآية المحددة للشكل العام.
  void _resetAyahStyle() {
    final sel = _selectedSegment;
    if (sel == null) return;
    _checkpoint();
    final styles = {..._style.segmentStyles};
    final scales = {..._style.segmentScales};
    styles.remove(sel);
    scales.remove(sel);
    setState(() => _style = _style.copyWith(segmentStyles: styles, segmentScales: scales));
    _saveEdits();
  }

  void _setPlacement(OverlayElement e, ElementPlacement Function(ElementPlacement) f) =>
      _setStyle(_es.copyWith(layout: _es.layout.update(e, f)));

  String? _surahLookup(int n) => _surahNames[n];

  // ---------------------------------------------------------------------
  // سحب العناصر بالإصبع: بنقيس مكان كل عنصر ظاهر بإحداثيات الفيديو
  // (بكسلات الفيديو الحقيقية، مهما كان تصغير الشاشة)، وبنخزّن الموقع نسبي.
  // ---------------------------------------------------------------------

  Offset? _toVideo(Offset global) {
    final ro = _videoKey.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    return ro.globalToLocal(global);
  }

  /// مكان العنصر الظاهر حالياً بإحداثيات الفيديو، أو null لو مش ظاهر.
  Rect? _rectOf(OverlayElement e) {
    final frame = _videoKey.currentContext?.findRenderObject();
    final el = _keys[e]!.currentContext?.findRenderObject();
    if (frame is! RenderBox ||
        el is! RenderBox ||
        !frame.attached ||
        !el.attached ||
        !el.hasSize) {
      return null;
    }
    final a = frame.globalToLocal(el.localToGlobal(Offset.zero));
    final b = frame.globalToLocal(el.localToGlobal(el.size.bottomRight(Offset.zero)));
    return Rect.fromPoints(a, b);
  }

  OverlayElement? _hit(Offset p) {
    final unit = (_w < _h ? _w : _h).toDouble();
    final slop = unit * 0.02;
    // المنسحب فوق الباقي (بينرسم آخر)، وبعدين بترتيب عكسي.
    final order = [
      ..._es.layout.detached.reversed,
      ...OverlayElement.values.reversed,
    ];
    for (final e in order) {
      if (!_es.layout.isEnabled(e)) continue;
      final r = _rectOf(e);
      if (r != null && r.inflate(slop).contains(p)) return e;
    }
    return null;
  }

  /// زي ستوري إنستغرام: الضغطة الواضحة بس بتحدد عنصر (أو بتلغي التحديد لو
  /// ضغطت مكان فاضي). بعد التحديد، السحب من أي مكان بالشاشة بيحرّك العنصر
  /// المحدد، والإصبعين بيكبّروه/بيصغّروه، بدون ما تلمس العنصر نفسه.
  void _onTapUp(TapUpDetails d) {
    final p = _toVideo(d.globalPosition);
    final hit = p == null ? null : _hit(p);
    setState(() {
      _selected = hit;
      // (طلب أنس 2026-11-28) كبسة على نص آية بالمعاينة = تحديد هالآية كمان، فالسحب
      // والتكبير بيغيّروا مكانها هي بس (إلا لو اختار "كل الآيات").
      final cur = _cue.value?.item.index;
      if (hit != null && cur != null && cur != _selectedSegment) {
        _selectedSegment = cur;
        _applyToAll = false;
      }
    });
  }

  /// شريط صغير فوق المعاينة لما يكون عنصر محدد: التحريك لهالآية بس أو للكل.
  Widget _previewScopeBar() {
    final sel = _selectedSegment;
    if (_selected == null || sel == null || sel >= _segments.length) {
      return const SizedBox.shrink();
    }
    final own = _style.segmentStyles.containsKey(sel);
    Widget chip(String label, bool on, VoidCallback tap) => GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            tap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: on ? _gold : const Color(0xCC0A1F17),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _gold.withValues(alpha: 0.7)),
            ),
            child: Text(label,
                style: TextStyle(
                    fontFamily: kUiFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: on ? AyahColors.ink : Colors.white)),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip(context.tr('ed.thisAyahOnly'), !_applyToAll, () => setState(() => _applyToAll = false)),
        const SizedBox(width: 6),
        chip(context.tr('ed.allAyahs'), _applyToAll, () => setState(() => _applyToAll = true)),
        if (own && !_applyToAll) ...[
          const SizedBox(width: 6),
          chip(context.tr('ed.resetToGeneral'), false, _resetAyahStyle),
        ],
      ],
    );
  }

  List<OverlayElement> get _sizable => [
        for (final e in OverlayElement.values)
          if (_es.layout.isEnabled(e) && e.available) e
      ];

  /// المقطع اللي بيتعدّل حجمه: null = كل المقاطع (الحجم العام)، أو رقم المقطع
  /// الظاهر هلأ لما "كل مقطع لحاله" شغّال. [_noSegment] = لحاله بس ما في مقطع ظاهر.
  int? get _targetSeg => _perSegment && _scopeSeg == null ? _segIdx.value : null;
  bool get _noSegment => _perSegment && _scopeSeg == null && _segIdx.value == null;

  double _scaleOf(OverlayElement e, int? seg) =>
      seg == null ? _es.layout[e].scale : _es.forSegment(seg).layout[e].scale;

  void _applyScales(Map<OverlayElement, double> scales, {int? seg}) {
    if (seg == null) {
      var l = _es.layout;
      scales.forEach((e, v) => l = l.update(e, (p) => p.copyWith(scale: clampScale(v))));
      _setStyle(_es.copyWith(layout: l));
      return;
    }
    final mine = {...?_style.segmentScales[seg]};
    scales.forEach((e, v) => mine[e] = clampScale(v));
    _setStyle(_style.copyWith(segmentScales: {..._style.segmentScales, seg: mine}));
    _saveEdits(); // أحجام كل مقطع بتنحفظ مع تعديلات المقاطع (يوم 10)
  }

  /// رجّع حجم المقطع [seg] للحجم العام.
  void _resetSegment(int seg) {
    final m = {..._style.segmentScales}..remove(seg);
    _setStyle(_style.copyWith(segmentScales: m));
    _saveEdits();
  }

  /// تغيير حجم [e] لـ [v] (للمقطع الظاهر لو "كل مقطع لحاله"): لو "الكل مع بعض"
  /// كل العناصر بتتضرب بنفس النسبة.
  void _scaleTo(OverlayElement e, double v) {
    if (_noSegment) return;
    final seg = _targetSeg;
    final old = _scaleOf(e, seg);
    if (!_linkSizes || old <= 0) {
      _applyScales({e: v}, seg: seg);
      return;
    }
    final f = v / old;
    _applyScales({for (final x in _sizable) x: _scaleOf(x, seg) * f}, seg: seg);
  }

  void _setGuides(List<SnapGuide> g) {
    if (g.isNotEmpty && g.length != _guides.value.length) {
      HapticFeedback.selectionClick();
    }
    _guides.value = g;
  }

  double get _snapThreshold => (_w < _h ? _w : _h) * 0.018;

  void _onScaleStart(ScaleStartDetails d) {
    final e = _selected;
    if (!_can || e == null || !_es.layout.isEnabled(e)) return;
    final p = _toVideo(d.focalPoint);
    final r = _rectOf(e);
    if (p == null || r == null) return;
    final a = _es.layout[e].anchor;
    _dragEl = e;
    _dragStart = p;
    _dragSize = r.size;
    _baseCx = a != null ? a.cx * _w : r.center.dx;
    _baseTop = a != null ? a.top * _h : r.top;
    _pinching = false;
    _pinchSeg = _targetSeg;
    _pinchBase = {for (final x in _sizable) x: _scaleOf(x, _pinchSeg)};
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final e = _dragEl;
    final p = _toVideo(d.focalPoint);
    if (e == null || p == null) return;
    final video = Size(_w.toDouble(), _h.toDouble());
    List<Rect> others() => [
          for (final x in OverlayElement.values)
            if (x != e && _es.layout.isEnabled(x))
              if (_rectOf(x) case final r?) r
        ];
    if (d.pointerCount >= 2) {
      _pinching = true;
      final f = d.scale;
      if (_perSegment && _pinchSeg == null) {
        // ما في مقطع ظاهر: ما في شي نكبّره لحاله.
      } else if (_linkSizes) {
        _applyScales({for (final x in _pinchBase.keys) x: _pinchBase[x]! * f},
            seg: _pinchSeg);
      } else if (_pinchBase.containsKey(e)) {
        _applyScales({e: _pinchBase[e]! * f}, seg: _pinchSeg);
      }
      final r = _rectOf(e);
      if (r != null) {
        _setGuides(snapRect(r,
                video: video, others: others(), threshold: _snapThreshold, snap: false)
            .guides);
      }
      return;
    }
    if (_pinching) return; // رفع إصبع وسط التكبير: ما نحرّك فجأة.
    final cx = _baseCx + (p.dx - _dragStart.dx);
    final top = _baseTop + (p.dy - _dragStart.dy);
    final raw = Rect.fromLTWH(cx - _dragSize.width / 2, top, _dragSize.width, _dragSize.height);
    final s = snapRect(raw, video: video, others: others(), threshold: _snapThreshold);
    _setGuides(s.guides);
    final anchor = anchorFromPixels(s.rect.center.dx, s.rect.top, _w, _h);
    _setPlacement(e, (pl) => pl.copyWith(anchor: anchor));
  }

  void _onScaleEnd([Object? _]) {
    _dragEl = null;
    _pinching = false;
    _guides.value = const [];
  }

  // ---------------------------------------------------------------------
  // تعديل المقاطع يدوياً (يوم 10، المحرر 2: التصحيح اليدوي). كل العمليات
  // بـ `lib/editor/segment_edits.dart` (صافية ومختبرة)؛ هون بس منطبّقها على
  // الحالة، ومنعيد ربط `segmentScales` لما العدد أو الترتيب يتغيّر.
  // ---------------------------------------------------------------------

  double get _duration {
    final d = widget.input.videoInfo.durationSeconds;
    if (d > 0) return d;
    final m = _master?.value.duration.inMilliseconds ?? 0;
    if (m > 0) return m / 1000;
    return _segments.isEmpty ? 1 : _segments.last.end + 1;
  }

  Future<QuranTextSource> _text() async =>
      _textSource ??= await RecitationPipeline.instance.textSource;

  void _applyEdit(SegmentEdit e,
      {bool select = true, bool saveNow = false, bool continuous = false}) {
    if (!continuous) _checkpoint();
    setState(() {
      _segments = e.segments;
      _style = _style.copyWith(
          segmentScales: e.remapScales(_style.segmentScales),
          segmentStyles: e.remapMap(_style.segmentStyles));
      if (select) {
        _selectedSegment = e.focus;
      } else if (_selectedSegment != null) {
        final m = _selectedSegment! < e.mapping.length
            ? e.mapping[_selectedSegment!]
            : null;
        _selectedSegment = m;
      }
      _rebuildTimeline();
    });
    _saveEdits(now: saveNow);
  }

  /// [seek]: روح لأول المقطع لو مش ظاهر. الكبسة على الخط الزمني بتحدد بس
  /// (طلب أنس 2026-11-28: ما يرجعني لأوله)؛ التالية/السابقة/المراجعة بتروح.
  void _selectSegment(int? i, {bool seek = false}) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (i != _selectedSegment) _applyToAll = false;
      _selectedSegment = i;
      if (i != null) {
        _track = null;
        _piece = null;
      }
      if (i == null && _tool == _Tool.split) _tool = null;
    });
    if (i != null && i < _segments.length) {
      final s = _segments[i];
      final t = _time.value;
      // المقطع برا اللي ظاهر هلأ → روح لأوله (عشان المعاينة تعرضه).
      if (seek && (t < s.start || t >= s.end)) {
        _seek(Duration(milliseconds: (s.start * 1000).round() + 30));
      }
    }
  }

  void _onHandleStart(int index, bool isStart) {
    _checkpoint();
    _timeBeforeHandle = _time.value;
    if (_master?.value.isPlaying ?? false) {
      for (final c in [_video!, if (_audio != null) _audio!]) {
        c.pause();
      }
    }
  }

  void _onDragHandle(int index, bool isStart, double v) {
    if (index < 0 || index >= _segments.length) return;
    final s = _segments[index];
    _applyEdit(
        setBounds(_segments, index, isStart ? v : s.start, isStart ? s.end : v,
            duration: _duration),
        select: false,
        continuous: true);
    // (طلب أنس 2026-11-28) بدون seek وقت السحب: كان السهم والوقت يقفزوا مع
    // كل حركة والخط "يرجرج". النص بالمعاينة بيتحدّث لحاله من التوقيت الجديد.
    _updateCue();
  }

  void _onHandleEnd() {
    _saveEdits(now: true);
    _timeBeforeHandle = null;
  }

  void _onBounds(int index, double start, double end) {
    if (index < 0 || index >= _segments.length) return;
    _applyEdit(setBounds(_segments, index, start, end, duration: _duration), select: false);
  }

  Future<void> _changeAyahFlow(int index) async {
    final s = _segments[index];
    final initial = s.surah != null && s.ayah != null
        ? (s.surah!, s.ayah!)
        : parseRef(s.suggestedRef);
    final picked = await showAyahPicker(context,
        initial: initial, title: s.isAyah ? context.tr('ed.changeAyah') : context.tr('ed.whichAyah'));
    if (picked == null || !mounted) return;
    final text = await _text();
    if (!mounted || index >= _segments.length) return;
    _applyEdit(changeAyah(text, _segments, index, picked.$1, picked.$2), saveNow: true);
  }

  Future<void> _convertToNonQuran(int index) async {
    final text = await _text();
    if (!mounted || index >= _segments.length) return;
    _applyEdit(convertToNonQuran(text, _segments, index), saveNow: true);
  }

  void _onUserText(int index, String value) {
    if (index < 0 || index >= _segments.length) return;
    _applyEdit(setUserText(_segments, index, value), select: false);
  }

  void _confirm(int index) {
    _applyEdit(confirmSegment(_segments, index), select: false, saveNow: true);
    // على المقطع الجاي اللي بده مراجعة (لو في).
    final next = nextNeedingReview(_segments, after: index);
    if (next != null && next != index) _selectSegment(next, seek: true);
  }

  Future<void> _delete(int index) async {
    final text = await _text().catchError((_) => QuranTextSource.fromRows(const []));
    if (!mounted || index >= _segments.length) return;
    _applyEdit(deleteSegment(text, _segments, index), select: false, saveNow: true);
    setState(() => _selectedSegment = null);
  }

  Map<OverlayElement, double> _segmentScalesFor(int index) => {
        for (final e in OverlayElement.values)
          if (e.available && _style.layout.isEnabled(e))
            e: _style.forSegment(index).layout[e].scale,
      };

  void _setSegmentScale(int index, OverlayElement e, double v) {
    final mine = {...?_style.segmentScales[index]};
    mine[e] = clampScale(v);
    setState(() => _style =
        _style.copyWith(segmentScales: {..._style.segmentScales, index: mine}));
    _saveEdits();
  }

  void _resetSegmentScales(int index) {
    final m = {..._style.segmentScales}..remove(index);
    setState(() => _style = _style.copyWith(segmentScales: m));
    _saveEdits();
  }

  Future<void> _playSegment(int index) async {
    final s = _segments[index];
    await _seek(Duration(milliseconds: (s.start * 1000).round()));
    await _playAll();
  }

  /// إضافة مقطع يدوياً: نوعه (آية أو نص غير قرآني) + نطاق وقت (مقترح: من
  /// موقع التشغيل لأول فراغ، والمستخدم بيعدّله بلوحة التفاصيل بعدين).
  Future<void> _addSegmentFlow() async {
    final after = _time.value;
    final ranges = [for (final s in _segments) (s.start, s.end)];
    final free = nextFreeRange(ranges, afterSeconds: after, duration: _duration) ??
        nextFreeRange(ranges, afterSeconds: 0, duration: _duration) ??
        nextFreeRange(ranges,
            afterSeconds: after, duration: _duration, length: minSegmentSeconds * 2) ??
        nextFreeRange(ranges,
            afterSeconds: 0, duration: _duration, length: minSegmentSeconds * 2);
    if (free == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('ed.noFreeTime'))));
      return;
    }
    final kind = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(ctx.tr('ed.addSegmentRange', {'a': formatClock(free.$1), 'b': formatClock(free.$2)})),
        children: [
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.pop(ctx, 'ayah'),
            child: Text(ctx.tr('ed.kindAyah'), style: const TextStyle(fontSize: 16)),
          ),
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.pop(ctx, 'text'),
            child: Text(ctx.tr('ed.kindText'), style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
    if (kind == null || !mounted) return;
    RecitationSegment seg;
    if (kind == 'ayah') {
      final last = _segments.lastWhere((s) => s.isAyah && s.start <= after,
          orElse: () => const RecitationSegment(start: 0, end: 0, kind: SegmentKind.nonQuran, confidence: 0));
      final picked = await showAyahPicker(context,
          initial: last.surah == null ? null : (last.surah!, (last.ayah ?? 0) + 1),
          title: context.tr('ed.newSegmentAyah'));
      if (picked == null || !mounted) return;
      final text = await _text();
      seg = buildWholeAyahSegment(
          text: text, surah: picked.$1, ayah: picked.$2, start: free.$1, end: free.$2);
    } else {
      seg = buildUserTextSegment(start: free.$1, end: free.$2);
    }
    if (!mounted) return;
    final e = insertSegment(_segments, seg);
    if (e == null) return;
    _applyEdit(e, saveNow: true);
    _selectSegment(e.focus);
  }

  /// رجوع لنتيجة التحليل الأصلية (بيمسح كل التعديلات اليدوية لهالمشروع).
  Future<void> _resetEdits() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('ed.resetTitle')),
        content: Text(ctx.tr('ed.resetBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('ed.back'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _saveTimer?.cancel();
    await _editStore?.clear();
    if (!mounted) return;
    setState(() {
      // يوم 14: الآيات تبقى مع شريط التلاوة المزاح.
      _segments = shiftSegments([...widget.segments], _tools.recitationOffset);
      _style = _style.copyWith(segmentScales: const {}, segmentStyles: const {});
      _selectedSegment = null;
      _hasEdits = false;
      _rebuildTimeline();
    });
  }

  // ---------------------------------------------------------------------
  // البناء (تصميم زي CapCut)
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // الاتجاه من لغة الواجهة (يوم 12)؛ الخط الزمني LTR دائمًا، والنص القرآني RTL.
    return Theme(
      data: _editorTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            systemNavigationBarColor: _panelBg, statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: _editorBg,
          body: SafeArea(
            child: _error != null
                ? _errorView()
                : !_ready
                    ? const Center(child: GoldLoader(size: 70))
                    : _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _errorView() => Column(
        children: [
          _topBar(),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            ),
          ),
        ],
      );

  Widget _topBar() {
    final q = _quality;
    return SizedBox(
      height: 54,
      child: Row(
        children: [
          IconButton(
            tooltip: context.tr('ed.back'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close_rounded, size: 28, color: Colors.white),
          ),
          const Spacer(),
          Tooltip(
            message: context.tr('eq.button'),
            child: Material(
              color: const Color(0x1AFFFFFF),
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: const ValueKey('ed.quality'),
                borderRadius: BorderRadius.circular(8),
                onTap: _ready ? _openQuality : null,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 4, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(q.label,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              fontFamily: kUiFont,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                      const Icon(Icons.arrow_drop_down_rounded, size: 20, color: Colors.white70),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: GoldButton(
              label: context.tr('ed.export'),
              icon: Icons.file_upload_outlined,
              height: 38,
              fontSize: 15,
              expand: false,
              onPressed: _ready ? _openExport : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final w = _w, h = _h;
    final unit = (w < h ? w : h).toDouble();
    return Column(
      children: [
        _topBar(),
        // ------------------------------ المعاينة ------------------------------
        Expanded(
          child: Stack(
           children: [
            Positioned.fill(
            child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _onTapUp,
            onScaleStart: (d) {
              if (_selected != null) _checkpoint();
              _onScaleStart(d);
            },
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            child: Container(
              color: Colors.black,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 6),
              // مساحة الفيديو الحقيقية بالبكسل (نفس التصدير) مصغّرة بالـ FittedBox.
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  key: _videoKey,
                  width: w.toDouble(),
                  height: h.toDouble(),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(child: VideoPlayer(_video!)),
                      // يوم 11: التغميق تحت النص (نفس قيمة التصدير).
                      if (_tools.darken > 0.001)
                        IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, _tools.darken))),
                      RepaintBoundary(
                        child: ValueListenableBuilder<OverlayCue?>(
                          valueListenable: _cue,
                          builder: (_, cue, __) => _overlayFor(cue),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _GuidesPainter(guides: _guides, unit: unit),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _SelectionPainter(
                            repaint: _cue,
                            unit: unit,
                            rect: () => _selected == null ? null : _rectOf(_selected!),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
            ),
            Positioned(
              top: 10,
              left: 0,
              right: 0,
              child: Center(child: _previewScopeBar()),
            ),
           ],
          ),
        ),
        _controlsRow(),
        // اللوحة (أداة مفتوحة) بتاخد مكان الخط الزمني والشريط، زي CapCut.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, anim) => SizeTransition(
            sizeFactor: anim,
            axisAlignment: -1,
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: _tool != null
              ? KeyedSubtree(key: ValueKey(_tool), child: _toolPanel(_tool!))
              : Column(
                  key: const ValueKey('timeline'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _timelineArea(),
                    _toolbar(),
                  ],
                ),
        ),
      ],
    );
  }

  // كاش لويدجت النص: نفس المدخلات = نفس الويدجت (Flutter ما بيعيد بناءه).
  Widget? _overlayCache;
  OverlayCue? _overlayCue;
  OverlayStyle? _overlayStyle;
  Map<int, String>? _overlayNames;
  OverlayTranslationTexts? _overlayTr;

  Widget _overlayFor(OverlayCue? cue) {
    _ensureTranslations();
    if (_overlayCache != null &&
        identical(cue, _overlayCue) &&
        identical(_style, _overlayStyle) &&
        identical(_surahNames, _overlayNames) &&
        identical(_trTexts, _overlayTr)) {
      return _overlayCache!;
    }
    _overlayCue = cue;
    _overlayStyle = _style;
    _overlayNames = _surahNames;
    _overlayTr = _trTexts;
    return _overlayCache = AyahOverlayFrame(
      videoWidth: _w,
      videoHeight: _h,
      cue: cue,
      style: _style,
      surahName: _surahLookup,
      elementKeys: _keys,
      translations: _trTexts,
    );
  }

  String _clockText(double t) {
    final ms = (t * 1000).round();
    final m = ms ~/ 60000, sec = (ms ~/ 1000) % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  /// سطر التشغيل: الوقت | تشغيل | تراجع/إعادة (زي CapCut).
  Widget _controlsRow() {
    final total = _clockText(_duration);
    return Container(
      height: 52,
      color: _editorBg,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            ValueListenableBuilder<double>(
              valueListenable: _time,
              builder: (_, t, __) => RichText(
                text: TextSpan(
                  style: const TextStyle(fontFamily: kUiFont, fontSize: 13),
                  children: [
                    TextSpan(text: _clockText(t), style: const TextStyle(color: Colors.white)),
                    TextSpan(text: ' / $total', style: const TextStyle(color: Colors.white54)),
                  ],
                ),
              ),
            ),
            const Spacer(),
            ValueListenableBuilder<bool>(
              valueListenable: _playing,
              builder: (_, playing, __) => GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF)),
                  child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 34, color: Colors.white),
                ),
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: context.tr('ed.undo'),
              onPressed: _undo.isEmpty ? null : _doUndo,
              icon: const Icon(Icons.undo_rounded),
              color: Colors.white,
              disabledColor: Colors.white24,
            ),
            IconButton(
              tooltip: context.tr('ed.redo'),
              onPressed: _redo.isEmpty ? null : _doRedo,
              icon: const Icon(Icons.redo_rounded),
              color: Colors.white,
              disabledColor: Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _timelineArea() {
    return Container(
      color: _panelBg,
      padding: const EdgeInsets.only(top: 6),
      child: Stack(
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: EditorTimeline(
              key: _timelineKey,
              segments: _segments,
              duration: _duration,
              peaks: _peaks,
              thumbs: _thumbs,
              playhead: _time,
              selectedIndex: _selectedSegment,
              onScrubStart: _onScrubStart,
              onScrub: _onScrub,
              onScrubEnd: _onScrubEnd,
              onSelect: _selectSegment,
              onHandleStart: _onHandleStart,
              onDragHandle: _onDragHandle,
              onHandleEnd: _onHandleEnd,
              onAdd: _addSegmentFlow,
              trimStart: _trimStart,
              trimEnd: _trimEnd < _duration - 0.005 ? _trimEnd : null,
              originalPieces: _videoHasAudio ? _trackPieces(MediaTrack.originalAudio) : null,
              recitationPieces: _hasExternal ? _trackPieces(MediaTrack.recitation) : null,
              selectedTrack: _track,
              selectedPiece: _piece,
              originalMuted: !_videoHasAudio || _trackMuted(MediaTrack.originalAudio),
              recitationMuted: _trackMuted(MediaTrack.recitation),
              onSelectTrack: _onSelectTrack,
              onTrackHandleStart: _onTrackHandleStart,
              onTrackHandleDrag: _onTrackHandleDrag,
              onTrackHandleEnd: _onTrackHandleEnd,
              recitationOffset: _recOffset,
              onTrackMoveStart: _hasExternal ? _onTrackMoveStart : null,
              onTrackMove: _hasExternal ? _onTrackMove : null,
              onTrackMoveEnd: _hasExternal ? _onTrackMoveEnd : null,
            ),
          ),
          // زر "+" ثابت عطرف مسار الآيات (زي زر الإضافة بـ CapCut).
          Positioned(
            right: 8,
            top: 6 + TimelineMetrics.ayahTop + (TimelineMetrics.ayahH - 36) / 2,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
              elevation: 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: _addSegmentFlow,
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(Icons.add_rounded, color: Colors.black, size: 26),
                ),
              ),
            ),
          ),
          if (_peaks == null)
            const Positioned(
              left: 10,
              top: 6 + TimelineMetrics.audioTop + 6,
              child: SizedBox(
                  width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
        ],
      ),
    );
  }

  int get _reviewCount => [
        for (final s in _segments)
          if ((s.needsReview || s.inferred) && s.kind != SegmentKind.istiadha) s
      ].length;

  /// شريط الأدوات السفلي: أدوات عامة، أو أدوات الآية المحددة (زي CapCut).
  Widget _toolbar() {
    final sel = _selectedSegment;
    final hasSel = sel != null && sel < _segments.length;
    final items = <Widget>[];
    if (_track != null && !hasSel) {
      items.addAll(_trackToolItems(_track!));
    } else if (hasSel) {
      final s = _segments[sel];
      items.addAll([
        _ToolButton(
          icon: Icons.chevron_right_rounded,
          label: context.tr('ed.back'),
          onTap: () => _selectSegment(null),
          dim: true,
        ),
        _ToolButton(icon: Icons.swap_horiz_rounded, label: context.tr('ed.changeAyah'), onTap: () => _changeAyahFlow(sel)),
        if (s.isAyah)
          _ToolButton(icon: Icons.call_split_rounded, label: context.tr('ed.split'), onTap: _openSplit),
        _ToolButton(icon: Icons.tune_rounded, label: context.tr('ed.timing'), onTap: () => _openTool(_Tool.details)),
        if (s.isVisible) ...[
          // يوم 12 (طلب أنس): "خطها" و"حجمها" كبستان منفصلتان.
          _ToolButton(icon: _Tool.fonts.icon, label: context.tr('ed.itsFont'), onTap: () => _openTool(_Tool.fonts)),
          _ToolButton(icon: _Tool.sizes.icon, label: context.tr('ed.itsSize'), onTap: () => _openTool(_Tool.sizes)),
          _ToolButton(icon: _Tool.colors.icon, label: context.tr('ed.itsColors'), onTap: () => _openTool(_Tool.colors)),
          _ToolButton(icon: _Tool.elements.icon, label: context.tr('ed.itsElements'), onTap: () => _openTool(_Tool.elements)),
          _ToolButton(icon: _Tool.templates.icon, label: context.tr('ed.itsTemplate'), onTap: () => _openTool(_Tool.templates)),
          if (_style.segmentStyles.containsKey(sel))
            _ToolButton(
                icon: Icons.format_color_reset_rounded,
                label: context.tr('ed.generalStyle'),
                dim: true,
                onTap: _resetAyahStyle),
        ],
        _ToolButton(icon: Icons.play_circle_outline_rounded, label: context.tr('ed.playIt'), onTap: () => _playSegment(sel)),
        if (s.needsReview || s.inferred)
          _ToolButton(
              icon: Icons.check_circle_outline_rounded,
              label: context.tr('ed.correct'),
              color: AyahColors.review,
              onTap: () => _confirm(sel)),
        if (s.kind == SegmentKind.nonQuran)
          _ToolButton(icon: Icons.edit_note_rounded, label: context.tr('ed.text'), onTap: () => _openTool(_Tool.details))
        else
          _ToolButton(
              icon: Icons.text_snippet_outlined, label: context.tr('ed.customText'), onTap: () => _convertToNonQuran(sel)),
        _ToolButton(icon: Icons.skip_previous_rounded, label: context.tr('ed.prev'), onTap: () => _step(-1)),
        _ToolButton(icon: Icons.skip_next_rounded, label: context.tr('ed.next'), onTap: () => _step(1)),
        _ToolButton(
            icon: Icons.delete_outline_rounded,
            label: context.tr('ed.delete'),
            color: AyahColors.danger,
            onTap: () => _confirmDelete(sel)),
      ]);
    } else {
      final review = _reviewCount;
      items.addAll([
        _ToolButton(icon: Icons.add_box_outlined, label: context.tr('ed.add'), onTap: _addSegmentFlow),
        _ToolButton(icon: _Tool.elements.icon, label: context.tr('tool.elements'), onTap: () => _openTool(_Tool.elements)),
        // يوم 12 (طلب أنس): "الخطوط" و"الأحجام" أداتان منفصلتان.
        _ToolButton(icon: _Tool.fonts.icon, label: context.tr('tool.fonts'), onTap: () => _openTool(_Tool.fonts)),
        _ToolButton(icon: _Tool.sizes.icon, label: context.tr('tool.sizes'), onTap: () => _openTool(_Tool.sizes)),
        _ToolButton(icon: _Tool.colors.icon, label: context.tr('ed.colors'), onTap: () => _openTool(_Tool.colors)),
        _ToolButton(icon: _Tool.templates.icon, label: context.tr('tool.templates'), onTap: () => _openTool(_Tool.templates)),
        _ToolButton(icon: _Tool.trim.icon, label: context.tr('tool.trim'), onTap: () => _openTool(_Tool.trim)),
        _ToolButton(icon: _Tool.audio.icon, label: context.tr('tool.audio'), onTap: () => _openTool(_Tool.audio)),
        _ToolButton(icon: _Tool.darken.icon, label: context.tr('tool.darken'), onTap: () => _openTool(_Tool.darken)),
        if (review > 0)
          _ToolButton(
            icon: Icons.priority_high_rounded,
            label: context.tr('ed.review'),
            badge: review,
            color: AyahColors.review,
            onTap: () => _selectSegment(nextNeedingReview(_segments, after: -1), seek: true),
          ),
        _ToolButton(icon: Icons.zoom_in_rounded, label: context.tr('ed.zoomIn'), onTap: () => _timelineKey.currentState?.zoomBy(1.6)),
        _ToolButton(icon: Icons.zoom_out_rounded, label: context.tr('ed.zoomOut'), onTap: () => _timelineKey.currentState?.zoomBy(1 / 1.6)),
        if (_hasEdits)
          _ToolButton(icon: Icons.restore_rounded, label: context.tr('ed.original'), onTap: _resetEdits, dim: true),
      ]);
    }
    return Container(
      height: 78,
      decoration: const BoxDecoration(
        color: _editorBg,
        border: Border(top: BorderSide(color: Color(0x14FFFFFF))),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        children: items,
      ),
    );
  }

  void _step(int d) {
    final sel = _selectedSegment;
    if (sel == null) return;
    _selectSegment((sel + d).clamp(0, _segments.length - 1), seek: true);
  }

  Future<void> _confirmDelete(int index) async {
    final ok = await showAyahDialog<bool>(
      context,
      (ctx) => AlertDialog(
        title: Text(ctx.tr('ed.deleteTitle')),
        content: Text(ctx.tr('ed.deleteBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AyahColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('ed.delete')),
          ),
        ],
      ),
    );
    if (ok == true) await _delete(index);
  }

  void _openTool(_Tool t) {
    HapticFeedback.selectionClick();
    setState(() => _tool = t);
  }

  void _closeTool() => setState(() => _tool = null);

  /// اختيار: التعديل على الآية المحددة بس، أو على كل الآيات (الشكل العام).
  Widget _scopeBar() {
    final sel = _selectedSegment!;
    final s = _segments[sel];
    final name = s.isAyah
        ? '${_surahLookup(s.surah ?? 0) ?? context.tr('project.surahN', {'n': '${s.surah}'})} • ${s.ayah ?? ''}'
        : context.tr('ed.thisSegment');
    final own = _style.segmentStyles.containsKey(sel);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: false,
                    label: FitText(context.tr('ed.thisAyahOnlyNamed', {'name': name}),
                        alignment: Alignment.center)),
                ButtonSegment(
                    value: true,
                    label: FitText(context.tr('ed.allAyahs'), alignment: Alignment.center)),
              ],
              selected: {_applyToAll},
              onSelectionChanged: (v) => setState(() => _applyToAll = v.first),
            ),
          ),
          if (own && !_applyToAll)
            IconButton(
              tooltip: context.tr('ed.resetToGeneral'),
              onPressed: _resetAyahStyle,
              icon: const Icon(Icons.format_color_reset_rounded, color: _gold),
            ),
        ],
      ),
    );
  }

  /// فتح أداة التقسيم: بنجيب كلمات الآية المحددة.
  Future<void> _openSplit() async {
    final sel = _selectedSegment;
    if (sel == null || sel >= _segments.length) return;
    final s = _segments[sel];
    if (!s.isAyah || s.surah == null || s.ayah == null) return;
    final text = await _text();
    if (!mounted) return;
    setState(() {
      _splitWords = ayahWords(text, s.surah!, s.ayah!);
      _tool = _Tool.split;
    });
  }

  /// تطبيق حدود التقسيم (عدد الكلمات قبل كل حد) على آية المقطع المحدد.
  Future<void> _applyCuts(List<int> cuts) async {
    final sel = _selectedSegment;
    if (sel == null || sel >= _segments.length) return;
    final text = await _text();
    if (!mounted || sel >= _segments.length) return;
    final hadStyle = _groupOf(sel).map((i) => _style.segmentStyles[i]).whereType<OverlayStyle>().firstOrNull;
    final e = splitAyahAtWords(text, _segments, sel, cuts);
    _applyEdit(e, saveNow: true);
    // الشكل الخاص بالآية بيشمل كل أجزائها الجديدة.
    if (hadStyle != null && _selectedSegment != null) {
      final styles = {..._style.segmentStyles};
      for (final i in _groupOf(_selectedSegment!)) {
        styles[i] = hadStyle;
      }
      setState(() => _style = _style.copyWith(segmentStyles: styles));
      _saveEdits();
    }
    HapticFeedback.selectionClick();
  }

  /// لوحة التقسيم: كلمات الآية، وبينها فواصل بتنكبس لتقسم السطر هون.
  Widget _splitPanel() {
    final sel = _selectedSegment;
    if (sel == null || sel >= _segments.length || !_segments[sel].isAyah) {
      return _Note(context.tr('ed.pickAyahFirst'));
    }
    final words = _splitWords;
    if (words.isEmpty) return const Center(child: GoldLoader());
    final cuts = wordCutsAt(_segments, sel).toSet();
    final parts = cuts.length + 1;
    // رقم الجزء (من 0) لكل كلمة، عشان نلوّن الأجزاء.
    int partOf(int w) => cuts.where((c) => c <= w).length;
    const partColors = [Color(0xFFDDB45C), Color(0xFF52C7B8), Color(0xFFE8A0BF), Color(0xFF9DB7F5)];
    void toggle(int c) {
      final next = {...cuts};
      if (!next.remove(c)) next.add(c);
      _applyCuts(next.toList()..sort());
    }

    void every(int n) => _applyCuts([for (var c = n; c < words.length; c += n) c]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: GoldOutlineButton(
                label: context.tr('ed.wholeAyah'),
                icon: Icons.notes_rounded,
                height: 44,
                onPressed: cuts.isEmpty ? null : () => _applyCuts(const []),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _gold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(parts == 1 ? context.tr('ed.oneLine') : context.tr('ed.nLines', {'n': parts}),
                  style: const TextStyle(fontFamily: kUiFont, color: _gold, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Note(context.tr('ed.splitHint')),
        const SizedBox(height: 6),
        Wrap(
          textDirection: TextDirection.rtl,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 10,
          children: [
            for (var w = 0; w < words.length; w++) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: partColors[partOf(w) % partColors.length].withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: partColors[partOf(w) % partColors.length].withValues(alpha: 0.6)),
                ),
                child: Text(words[w],
                    style: const TextStyle(
                        fontFamily: 'Amiri Quran', fontSize: 19, height: 1.9, color: Colors.white)),
              ),
              if (w < words.length - 1)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => toggle(w + 1),
                  child: SizedBox(
                    width: 26,
                    height: 44,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: cuts.contains(w + 1) ? 5 : 2,
                        height: cuts.contains(w + 1) ? 36 : 20,
                        decoration: BoxDecoration(
                          color: cuts.contains(w + 1) ? _gold : Colors.white24,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Text(context.tr('ed.quickSplit'), style: const TextStyle(fontFamily: kUiFont, color: Colors.white70)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in [2, 3, 4, 5, 6])
              if (n < words.length)
                ActionChip(label: Text(context.tr('ed.everyN', {'n': n})), onPressed: () => every(n)),
          ],
        ),
      ],
    );
  }

  /// لوحة الأداة (مكان الخط الزمني) بعنوان وزر ✓.
  Widget _toolPanel(_Tool t) {
    final maxH = MediaQuery.sizeOf(context).height * 0.42;
    Widget body;
    switch (t) {
      case _Tool.elements:
        body = _elementsTab();
      case _Tool.fonts:
        body = _fontsTab();
      case _Tool.sizes:
        body = ValueListenableBuilder<int?>(
          valueListenable: _segIdx,
          builder: (_, __, ___) => _sizesSection(),
        );
      case _Tool.colors:
        body = _colorsTab();
      case _Tool.templates:
        body = _templatesTab();
      case _Tool.split:
        body = _splitPanel();
      case _Tool.trim:
        body = _trimPanel();
      case _Tool.audio:
        body = _audioPanel();
      case _Tool.darken:
        body = _darkenPanel();
      case _Tool.shift:
        body = _shiftPanel();
      case _Tool.details:
        final sel = _selectedSegment;
        body = sel == null || sel >= _segments.length
            ? _Note(context.tr('ed.pickAyahFirst'))
            : SegmentDetailPanel(
                segment: _segments[sel],
                index: sel,
                count: _segments.length,
                playhead: _time,
                surahName: (n) => _surahLookup(n) ?? context.tr('project.surahN', {'n': '$n'}),
                scales: _can ? _segmentScalesFor(sel) : const {},
                hasOwnScales: _style.segmentScales.containsKey(sel),
                onBounds: (a, b) => _onBounds(sel, a, b),
                onChangeAyah: () => _changeAyahFlow(sel),
                onConvertToNonQuran: () => _convertToNonQuran(sel),
                onUserText: (x) => _onUserText(sel, x),
                onConfirm: () => _confirm(sel),
                onDelete: () => _confirmDelete(sel),
                onScale: (e, v) => _setSegmentScale(sel, e, v),
                onResetScales: () => _resetSegmentScales(sel),
                onPlay: () => _playSegment(sel),
                onStep: (d) => _step(d),
                onClose: _closeTool,
              );
    }
    return Container(
      constraints: BoxConstraints(maxHeight: maxH, minHeight: 200),
      decoration: const BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: Color(0x40DDB45C))),
      ),
      // Material شفاف فوق خلفية اللوحة: أثر الضغط على مفاتيح العناصر يظهر.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 50,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Icon(t.icon, color: _gold, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(t.label(context),
                        style: const TextStyle(
                            fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                  IconButton(
                    tooltip: context.tr('ed.done'),
                    onPressed: _closeTool,
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AyahColors.goldVertical),
                      child: const Icon(Icons.check_rounded, color: AyahColors.ink, size: 22),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            if (_selectedSegment != null &&
                _selectedSegment! < _segments.length &&
                _segments[_selectedSegment!].isVisible &&
                t != _Tool.details &&
                t != _Tool.split &&
                !_isVideoTool(t))
              _scopeBar(),
            if (!_can && t != _Tool.templates && t != _Tool.details && t != _Tool.split && !_isVideoTool(t))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _Note(context.tr('ed.paidNote')),
              ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------- أدوات الفيديو (يوم 11) -------------------------

  bool _isVideoTool(_Tool t) => t == _Tool.trim || t == _Tool.audio || t == _Tool.darken || t == _Tool.shift;

  double get _trimStart => _duration > 0 ? _tools.startFor(_duration) : 0;
  double get _trimEnd => _duration > 0 ? _tools.endFor(_duration) : _duration;

  bool get _hasExternal => _audio != null;
  bool get _videoHasAudio => widget.input.videoInfo.hasAudioTrack;

  /// الصوت بالمعاينة = نفس كسب التصدير.
  Future<void> _applyVolumes() async {
    _lastVGain = _lastAGain = null;
    _gateVolumes();
  }

  /// يوم 13: الكسب الفعلي بالمعاينة = كسب الأداة × (هل اللحظة داخل جزء محفوظ
  /// من المسار؟). نفس الأجزاء التي يكتمها التصدير (`GainEnvelopeAudioProcessor`).
  void _gateVolumes() {
    final d = _duration;
    final t = _time.value;
    final vg = !_videoHasAudio
        ? 0.0
        : (d > 0 && !keepsAt(_tools.piecesOf(MediaTrack.originalAudio, d), t) ? 0.0 : _tools.originalGain);
    final ag = d > 0 && !keepsAt(_tools.piecesOf(MediaTrack.recitation, d), t) ? 0.0 : _tools.recitationGain;
    try {
      if (vg != _lastVGain && _video != null) {
        _lastVGain = vg;
        _video!.setVolume(vg);
      }
      if (_audio != null && ag != _lastAGain) {
        _lastAGain = ag;
        _audio!.setVolume(ag);
      }
    } catch (_) {}
  }

  // ------------------- يوم 13: مسارا الفيديو والصوت -------------------

  List<TimeRange> _trackPieces(MediaTrack t) =>
      _duration > 0 ? _tools.piecesOf(t, _duration) : const [];

  void _onSelectTrack(MediaTrack? track, int? piece) {
    FocusScope.of(context).unfocus();
    if (track == MediaTrack.originalAudio && !_videoHasAudio) return;
    setState(() {
      _track = track;
      _piece = track == null ? null : (track == MediaTrack.video ? 0 : piece);
      if (track != null) _selectedSegment = null;
      if (_tool != null && !_isVideoTool(_tool!)) _tool = null;
    });
  }

  void _onTrackHandleStart(MediaTrack track, int piece, bool isStart) {
    _checkpoint();
    if (_master?.value.isPlaying ?? false) {
      for (final c in [_video!, if (_audio != null) _audio!]) {
        c.pause();
      }
    }
  }

  void _onTrackHandleDrag(MediaTrack track, int piece, bool isStart, double v) {
    final d = _duration;
    if (d <= 0) return;
    if (track == MediaTrack.video) {
      final (ns, ne) = dragTrimHandle(start: _trimStart, end: _trimEnd, duration: d, isStart: isStart, to: v);
      _setTools(
          _tools.copyWith(trimStart: ns, trimEnd: ne >= d - 0.005 ? null : ne, clearTrimEnd: ne >= d - 0.005),
          save: false);
      // المعاينة تُظهر الإطار عند الحد المسحوب (seek محدود بالمعدّل في _seekTo).
      _seekTo(isStart ? ns : ne);
      return;
    }
    final pieces = _trackPieces(track);
    if (piece >= pieces.length) return;
    _setKeep(track, dragPieceEdge(pieces, piece, isStart, v, d), save: false);
  }

  void _onTrackHandleEnd() => _saveEdits(now: true);

  void _setKeep(MediaTrack track, List<TimeRange> pieces, {bool save = true}) {
    _setTools(
        // يوم 14: أجزاء التلاوة تُخزَّن بزمن الملف (تتحرك معه حين يُزاح).
        track == MediaTrack.recitation
            ? _tools.withRecitationPieces(pieces, _duration)
            : _tools.copyWith(originalKeep: pieces),
        save: save);
  }

  // -------------------- يوم 14: إزاحة شريط التلاوة --------------------

  /// إزاحة شريط التلاوة إلى [o] ثانية، والآيات تتحرك معه بالفرق نفسه. الحدّ:
  /// يبقى من الملف ما يُسمع داخل الفيديو ([kMinTrackPiece] على الأقل).
  void _setRecitationOffset(double o, {bool save = true}) {
    final d = _duration, a = _audio;
    if (a == null || d <= 0) return;
    final aDur = a.value.duration.inMicroseconds / 1e6;
    final lo = aDur > kMinTrackPiece ? -(aDur - kMinTrackPiece) : -kMaxRecitationLead;
    final next =
        _tools.withRecitationOffset(o.clamp(lo, d - kMinTrackPiece).toDouble(), d).normalized(d);
    final delta = next.recitationOffset - _tools.recitationOffset;
    if (delta.abs() < 1e-6) return;
    setState(() {
      _tools = next;
      _segments = shiftSegments(_segments, delta);
      _rebuildTimeline();
    });
    _updateCue();
    _applyVolumes();
    // الساعة الرئيسية قد تتغير (الإزاحة 0 ↔ غيرها)، وملف التلاوة إلى موضعه الجديد.
    _seekTo(_time.value, now: save);
    if (save) _saveEdits();
  }

  /// بداية سحب شريط التلاوة نفسه على الخط الزمني.
  double _offsetAtDragStart = 0;

  void _onTrackMoveStart() {
    _checkpoint();
    _offsetAtDragStart = _tools.recitationOffset;
    if (_master?.value.isPlaying ?? false) {
      for (final c in [_video!, if (_audio != null) _audio!]) {
        c.pause();
      }
    }
  }

  /// [dx] ثوانٍ منذ بداية السحب. التقاط عند 0 وعند المؤشر (أول الملف عند المؤشر).
  void _onTrackMove(double dx) {
    var o = _offsetAtDragStart + dx;
    final snapTo = [0.0, _time.value];
    final tol = 0.12;
    for (final s in snapTo) {
      if ((o - s).abs() < tol) {
        if ((_tools.recitationOffset - s).abs() > 1e-6) HapticFeedback.selectionClick();
        o = s;
        break;
      }
    }
    _setRecitationOffset(o, save: false);
  }

  void _onTrackMoveEnd() {
    _seekTo(_time.value, now: true);
    _saveEdits(now: true);
  }

  void _nudgeOffset(double by) {
    _checkpoint();
    _setRecitationOffset(((_tools.recitationOffset + by) * 10).round() / 10);
  }

  Widget _shiftPanel() {
    final o = _tools.recitationOffset;
    final sign = o > 0 ? '+' : (o < 0 ? '−' : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Note(context.tr('ed.shiftHint')),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: '−0.1 ${context.tr('ed.secondsSuffix')}',
              onPressed: () => _nudgeOffset(-0.1),
              icon: const Icon(Icons.remove_rounded),
            ),
            const SizedBox(width: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text('$sign${o.abs().toStringAsFixed(2)} ${context.tr('ed.secondsSuffix')}',
                  style: const TextStyle(
                      fontFamily: kUiFont, color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              tooltip: '+0.1 ${context.tr('ed.secondsSuffix')}',
              onPressed: () => _nudgeOffset(0.1),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            _secondsField(context.tr('ed.shiftValue'), o, (v) {
              _checkpoint();
              _setRecitationOffset(v);
            }, signed: true),
            OutlinedButton.icon(
              onPressed: () {
                _checkpoint();
                _setRecitationOffset(_time.value);
              },
              icon: const Icon(Icons.vertical_align_center_rounded),
              label: Text(context.tr('ed.shiftToPlayhead')),
            ),
            TextButton(
              onPressed: o == 0
                  ? null
                  : () {
                      _checkpoint();
                      _setRecitationOffset(0);
                    },
              child: Text(context.tr('ed.shiftReset')),
            ),
          ],
        ),
      ],
    );
  }

  void _splitTrack() {
    final track = _track;
    if (track == null || track == MediaTrack.video) return;
    final out = splitPieceAt(_trackPieces(track), _time.value);
    if (out == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('tl.splitFailed'))));
      return;
    }
    _checkpoint();
    _setKeep(track, out);
    setState(() => _piece = pieceAt(out, _time.value));
  }

  void _deleteTrackPiece() {
    final track = _track, i = _piece;
    if (track == null || track == MediaTrack.video || i == null) return;
    final pieces = _trackPieces(track);
    if (i >= pieces.length) return;
    _checkpoint();
    _setKeep(track, deletePiece(pieces, i));
    setState(() => _piece = null);
  }

  void _restoreTrack() {
    final track = _track;
    if (track == null) return;
    _checkpoint();
    if (track == MediaTrack.video) {
      _setTools(_tools.copyWith(trimStart: 0, clearTrimEnd: true));
    } else {
      _setTools(track == MediaTrack.recitation
          ? _tools.copyWith(clearRecitationKeep: true)
          : _tools.copyWith(clearOriginalKeep: true));
      setState(() => _piece = 0);
    }
  }

  void _toggleTrackMute() {
    final track = _track;
    if (track == null) return;
    _checkpoint();
    if (track == MediaTrack.recitation) {
      _setTools(_tools.copyWith(recitationVolume: _tools.recitationGain > 0 ? 0 : 1));
    } else {
      _setTools(_tools.copyWith(originalMuted: !_tools.originalMuted));
    }
  }

  bool _trackMuted(MediaTrack t) => t == MediaTrack.recitation
      ? _tools.recitationGain <= 0
      : (_tools.originalMuted || _tools.originalVolume <= 0);

  /// حذف ما قبل المؤشر أو ما بعده من مسار الفيديو (= قص البداية أو النهاية).
  void _cutVideo({required bool before}) {
    final d = _duration, t = _time.value;
    if (d <= 0) return;
    final ok = before ? _trimEnd - t >= kMinTrimmedDuration : t - _trimStart >= kMinTrimmedDuration;
    if (!ok || t <= 0 || t >= d) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('tl.cutFailed'))));
      return;
    }
    _checkpoint();
    _setTools(before
        ? _tools.copyWith(trimStart: t)
        : _tools.copyWith(trimEnd: t >= d - 0.005 ? null : t, clearTrimEnd: t >= d - 0.005));
  }

  List<Widget> _trackToolItems(MediaTrack track) {
    final muted = _trackMuted(track);
    return [
      _ToolButton(icon: Icons.chevron_right_rounded, label: context.tr('ed.back'), onTap: () => _onSelectTrack(null, null)),
      if (track == MediaTrack.video) ...[
        _ToolButton(icon: _Tool.trim.icon, label: context.tr('tool.trim'), onTap: () => _openTool(_Tool.trim)),
        _ToolButton(
            icon: Icons.first_page_rounded, label: context.tr('tl.cutBefore'), onTap: () => _cutVideo(before: true)),
        _ToolButton(
            icon: Icons.last_page_rounded, label: context.tr('tl.cutAfter'), onTap: () => _cutVideo(before: false)),
        _ToolButton(icon: _Tool.audio.icon, label: context.tr('tool.audio'), onTap: () => _openTool(_Tool.audio)),
        _ToolButton(icon: _Tool.darken.icon, label: context.tr('tool.darken'), onTap: () => _openTool(_Tool.darken)),
      ] else ...[
        _ToolButton(icon: Icons.content_cut_rounded, label: context.tr('ed.split'), onTap: _splitTrack),
        if (_piece != null)
          _ToolButton(
              icon: Icons.delete_outline_rounded,
              label: context.tr('tl.deletePiece'),
              color: AyahColors.danger,
              onTap: _deleteTrackPiece),
        _ToolButton(
            icon: muted ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            label: context.tr(muted ? 'tl.unmute' : 'tl.mute'),
            onTap: _toggleTrackMute),
        _ToolButton(icon: Icons.graphic_eq_rounded, label: context.tr('tl.volume'), onTap: () => _openTool(_Tool.audio)),
        if (track == MediaTrack.recitation)
          _ToolButton(icon: _Tool.shift.icon, label: context.tr('tool.shift'), onTap: () => _openTool(_Tool.shift)),
      ],
      _ToolButton(icon: Icons.restore_rounded, label: context.tr('tl.restore'), onTap: _restoreTrack, dim: true),
    ];
  }

  void _setTools(VideoTools t, {bool save = true}) {
    setState(() => _tools = _duration > 0 ? t.normalized(_duration) : t);
    _applyVolumes();
    if (save) _saveEdits();
  }

  Future<void> _pauseAtTrimEnd() async {
    final all = [_video!, if (_audio != null) _audio!];
    await Future.wait([for (final c in all) c.pause()]);
    await _seekTo(_trimEnd, now: true);
  }

  Widget _secondsField(String label, double value, ValueChanged<double> onSubmit, {bool signed = false}) {
    final c = TextEditingController(text: value.toStringAsFixed(2));
    return SizedBox(
      width: 120,
      child: TextField(
        controller: c,
        keyboardType: TextInputType.numberWithOptions(decimal: true, signed: signed),
        textAlign: TextAlign.center,
        decoration: InputDecoration(labelText: label, suffixText: context.tr('ed.secondsSuffix'), isDense: true),
        onSubmitted: (txt) {
          final v = signed ? parseSignedSecondsInput(txt) : parseSecondsInput(txt);
          if (v != null) onSubmit(v);
        },
      ),
    );
  }

  Widget _trimPanel() {
    final d = _duration;
    final s = _trimStart, e = _trimEnd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Note(context.tr('ed.trimHint')),
        const SizedBox(height: 10),
        TrimBar(
          duration: d,
          start: s,
          end: e,
          thumbs: _thumbs,
          onChanged: (ns, ne, isStart) {
            setState(() => _tools = _tools.copyWith(
                trimStart: ns, trimEnd: ne >= d - 0.005 ? null : ne, clearTrimEnd: ne >= d - 0.005));
            _seekTo(isStart ? ns : ne);
          },
          onDragEnd: () => _setTools(_tools),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            _secondsField(context.tr('ed.start'), s, (v) => _setTools(_tools.copyWith(trimStart: v))),
            _secondsField(context.tr('ed.end'), e, (v) => _setTools(v >= d ? _tools.copyWith(clearTrimEnd: true) : _tools.copyWith(trimEnd: v))),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => _setTools(_tools.copyWith(trimStart: _time.value)),
              icon: const Icon(Icons.first_page_rounded),
              label: Text(context.tr('ed.startHere')),
            ),
            TextButton.icon(
              onPressed: () => _setTools(_tools.copyWith(trimEnd: _time.value)),
              icon: const Icon(Icons.last_page_rounded),
              label: Text(context.tr('ed.endHere')),
            ),
            TextButton.icon(
              onPressed: () => _setTools(_tools.copyWith(trimStart: 0, clearTrimEnd: true)),
              icon: const Icon(Icons.restore_rounded),
              label: Text(context.tr('ed.noTrim')),
            ),
          ],
        ),
        Text(context.tr('ed.outputDuration', {'t': _clockText(e - s)}),
            textAlign: TextAlign.center, style: const TextStyle(fontFamily: kUiFont, color: Colors.white70)),
      ],
    );
  }

  Widget _volumeRow(String label, IconData icon, double value, bool muted, ValueChanged<double> onChanged,
      {VoidCallback? onMute, String? note}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: _gold),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontFamily: kUiFont, color: Colors.white))),
            Text(muted ? context.tr('ed.muted') : context.tr('common.percent', {'p': (value * 100).round()}),
                style: const TextStyle(fontFamily: kUiFont, color: Colors.white70)),
            if (onMute != null)
              IconButton(
                tooltip: muted ? context.tr('ed.unmute') : context.tr('ed.mute'),
                onPressed: onMute,
                icon: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    color: muted ? AyahColors.danger : Colors.white),
              ),
          ],
        ),
        Slider(value: value, onChanged: muted ? null : onChanged, onChangeEnd: (_) => _saveEdits()),
        if (note != null) _Note(note),
      ],
    );
  }

  Widget _audioPanel() {
    final t = _tools;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_videoHasAudio)
          _Note(context.tr('ed.videoNoAudio'))
        else
          _volumeRow(
            context.tr('ed.originalAudio'),
            Icons.movie_outlined,
            t.originalVolume,
            t.originalMuted,
            (v) => _setTools(t.copyWith(originalVolume: v), save: false),
            onMute: () => _setTools(t.copyWith(originalMuted: !t.originalMuted)),
          ),
        if (_hasExternal) ...[
          const SizedBox(height: 8),
          _volumeRow(
            context.tr('ed.recitationFile'),
            Icons.record_voice_over_outlined,
            t.recitationVolume,
            false,
            (v) => _setTools(t.copyWith(recitationVolume: v), save: false),
            note: t.originalGain > 0 && _videoHasAudio
                ? context.tr('ed.mixedNote')
                : context.tr('ed.mutedNote'),
          ),
        ],
      ],
    );
  }

  Widget _darkenPanel() {
    final t = _tools;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Note(context.tr('ed.darkenHint')),
        Row(
          children: [
            const Icon(Icons.brightness_6_rounded, color: _gold),
            Expanded(
              child: Slider(
                value: t.darken,
                max: kMaxDarken,
                onChanged: (v) => _setTools(t.copyWith(darken: v), save: false),
                onChangeEnd: (_) => _saveEdits(),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(context.tr('common.percent', {'p': (t.darken * 100).round()}),
                  style: const TextStyle(fontFamily: kUiFont, color: Colors.white70)),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final v in const [0.0, 0.15, 0.3, 0.45])
              ChoiceChip(
                label: Text(v == 0 ? context.tr('ed.none') : context.tr('common.percent', {'p': (v * 100).round()})),
                selected: (t.darken - v).abs() < 0.01,
                onSelected: (_) => _setTools(t.copyWith(darken: v)),
              ),
          ],
        ),
      ],
    );
  }

  // --------------------------- تبويب العناصر ---------------------------

  Widget _elementsTab() {
    final layout = _es.layout;
    Widget elementSwitch(OverlayElement e) => SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: layout.isEnabled(e),
          onChanged: _can && e.available
              ? (v) => _setPlacement(e, (p) => p.copyWith(enabled: v))
              : null,
          title: Text(context.elementLabel(e)),
          subtitle: layout[e].isDetached ? Text(context.tr('ed.customPos')) : null,
          secondary: layout[e].isDetached && layout.isEnabled(e)
              ? IconButton(
                  tooltip: context.tr('ed.resetPos'),
                  icon: const Icon(Icons.restart_alt, color: _gold),
                  onPressed: _can
                      ? () => _setPlacement(e, (p) => p.copyWith(clearAnchor: true))
                      : null,
                )
              : null,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Note(context.tr('ed.dragHint')),
        if (!_canTranslate) _Note(context.tr('trn.paid')),
        // كل عنصر، وتحته مباشرة خيار ترجمته ولغتها (طلب أنس، يوم 12).
        for (final e in OverlayElement.values)
          if (e != OverlayElement.translation) ...[
            elementSwitch(e),
            if (e == OverlayElement.reciter && layout.isEnabled(e))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: TextField(
                  controller: _reciterCtl,
                  enabled: _can,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                      isDense: true,
                      border: const OutlineInputBorder(),
                      labelText: context.tr('ed.reciterField')),
                  onChanged: (v) => setState(() => _style = _style.copyWith(reciterName: v)),
                ),
              ),
            if (layout.isEnabled(e)) _translationRow(e),
          ],
        if (layout.detached.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _can
                  ? () => _setStyle(_es.copyWith(
                      layout: OverlayLayout.of({
                        for (final e in OverlayElement.values)
                          e: layout[e].copyWith(clearAnchor: true),
                      })))
                  : null,
              icon: const Icon(Icons.restart_alt),
              label: Text(context.tr('ed.resetAllPos')),
            ),
          ),
      ],
    );
  }

  // ------------------------- الترجمة لكل عنصر (يوم 12) -------------------------

  bool get _canTranslate => _can && widget.capabilities.canTranslate;

  /// اللغة المقترحة أول ما يفعّل المستخدم ترجمة: لغة الواجهة لو لاتينية.
  String get _defaultTrLang {
    final l = context.appLang;
    return l == AppLang.ar ? 'en' : l.code;
  }

  void _setTranslation(OverlayTranslation t) {
    final layout = t.ayah != null
        ? _es.layout.update(OverlayElement.translation, (p) => p.copyWith(enabled: true))
        : _es.layout.update(OverlayElement.translation, (p) => p.copyWith(enabled: false));
    _setStyle(_es.copyWith(translation: t, layout: layout));
    _saveEdits();
  }

  /// أزرار اللغات (بأسمائها بلغاتها). [disabled]: لغات بلا مصدر موثوق.
  Widget _langChips(String? selected, ValueChanged<String> onPick, {Set<String> disabled = const {}}) {
    const names = {'en': 'English', 'id': 'Bahasa Indonesia', 'ms': 'Bahasa Melayu'};
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8, bottom: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final l in kTranslationLangs)
            ChoiceChip(
              key: ValueKey('tr-lang-$l'),
              label: Text(names[l]!, textDirection: TextDirection.ltr),
              selected: selected == l,
              onSelected: _canTranslate && !disabled.contains(l) ? (_) => onPick(l) : null,
            ),
        ],
      ),
    );
  }

  /// خيار الترجمة تحت العنصر [e] مباشرة: تشغيل + اختيار اللغة.
  Widget _translationRow(OverlayElement e) {
    final t = _es.translation;
    Widget sw(String key, bool on, ValueChanged<bool> f, {String? note}) => SwitchListTile(
          key: ValueKey('tr-switch-${e.name}'),
          dense: true,
          contentPadding: const EdgeInsetsDirectional.only(start: 18),
          secondary: const Icon(Icons.translate_rounded, color: _gold, size: 20),
          value: on,
          onChanged: _canTranslate ? f : null,
          title: Text(context.tr(key), style: const TextStyle(fontSize: 13)),
          subtitle: note == null ? null : Text(note, style: const TextStyle(fontSize: 11)),
        );
    switch (e) {
      case OverlayElement.ayah:
        final onA = t.ayah != null && _es.layout.isEnabled(OverlayElement.translation);
        final src = onA ? TranslationCatalog.ayahFor(t.ayah!) : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          sw('trn.ayah', onA,
              (v) => _setTranslation(v ? t.copyWith(ayah: t.ayah ?? _defaultTrLang) : t.copyWith(clearAyah: true)),
              note: context.tr('trn.ayahNote')),
          if (onA) _langChips(t.ayah, (l) => _setTranslation(t.copyWith(ayah: l))),
          if (onA) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 26, top: 4, bottom: 2),
              child: Text(context.tr('trn.splitTitle'), style: const TextStyle(fontSize: 12)),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 18, bottom: 4),
              child: SegmentedButton<bool>(
                key: const ValueKey('tr-ayah-split'),
                showSelectedIcon: false,
                segments: [
                  // سطر واحد يصغر عند الحاجة: لا قص بالملايوية الطويلة.
                  ButtonSegment(
                      value: true,
                      label: FitText(context.tr('trn.splitParts'), alignment: Alignment.center)),
                  ButtonSegment(
                      value: false,
                      label: FitText(context.tr('trn.splitFull'), alignment: Alignment.center)),
                ],
                selected: {t.ayahSplit},
                onSelectionChanged:
                    _canTranslate ? (s) => _setTranslation(t.copyWith(ayahSplit: s.first)) : null,
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 26, bottom: 4),
              child: _Note(context.tr('trn.splitNote')),
            ),
          ],
          if (src != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 26, bottom: 6),
              child: _Note(context.tr('trn.source', {'s': src.credit})),
            ),
        ]);
      case OverlayElement.tafsir:
        final onT = t.tafsir != null;
        final noSource = {for (final l in kTranslationLangs) if (TranslationCatalog.tafsirFor(l) == null) l};
        String pickDefault() {
          final d = _defaultTrLang;
          return noSource.contains(d) ? 'en' : d;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          sw('trn.tafsir', onT,
              (v) => _setTranslation(v ? t.copyWith(tafsir: t.tafsir ?? pickDefault()) : t.copyWith(clearTafsir: true))),
          if (onT) ...[
            _langChips(t.tafsir, (l) => _setTranslation(t.copyWith(tafsir: l)), disabled: noSource),
            if (noSource.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 26),
                child: _Note('Bahasa Melayu: ${context.tr('trn.noTafsir')}'),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 18, bottom: 6),
              child: SegmentedButton<TafsirTranslationMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: TafsirTranslationMode.translationOnly, label: Text(context.tr('trn.tafsirOnly'))),
                  ButtonSegment(value: TafsirTranslationMode.both, label: Text(context.tr('trn.tafsirBoth'))),
                ],
                selected: {t.tafsirMode},
                onSelectionChanged:
                    _canTranslate ? (s) => _setTranslation(t.copyWith(tafsirMode: s.first)) : null,
              ),
            ),
          ],
        ]);
      case OverlayElement.surahRef:
        final onS = t.surahRef != null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          sw('trn.surahRef', onS,
              (v) => _setTranslation(
                  v ? t.copyWith(surahRef: t.surahRef ?? _defaultTrLang) : t.copyWith(clearSurahRef: true))),
          if (onS) _langChips(t.surahRef, (l) => _setTranslation(t.copyWith(surahRef: l))),
        ]);
      case OverlayElement.reciter:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          sw('trn.reciter', t.reciterLatin, (v) => _setTranslation(t.copyWith(reciterLatin: v))),
          if (t.reciterLatin)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 18, bottom: 6),
              child: TextField(
                controller: _reciterLatinCtl,
                enabled: _canTranslate,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText: context.tr('trn.reciterField')),
                onChanged: (v) {
                  setState(() => _style = _style.copyWith(reciterNameLatin: v));
                  _saveEdits();
                },
              ),
            ),
        ]);
      case OverlayElement.translation:
        return const SizedBox.shrink();
    }
  }

  /// نصوص الترجمة المحمّلة للمعاينة والتصدير (حسب اختيارات كل الآيات).
  OverlayTranslationTexts _trTexts = OverlayTranslationTexts.empty;
  String _trLoadedKey = '';

  Set<String> get _neededTr => {
        ..._style.translation.languages,
        for (final s in _style.segmentStyles.values) ...s.translation.languages,
      };

  /// تحميل نصوص اللغات المطلوبة (مرة لكل تغيير بالمجموعة).
  void _ensureTranslations() {
    final need = _neededTr.toList()..sort();
    final key = need.join(',');
    if (key == _trLoadedKey) return;
    _trLoadedKey = key;
    () async {
      try {
        await SurahNames.instance.ensureLoaded();
        TranslationRepository.instance.surahNames = {
          for (final l in kTranslationLangs) l: SurahNames.instance.latinNames(l),
        };
        final ayah = <String, List<String>>{};
        final tafsir = <String, List<String>>{};
        for (final l in need) {
          final a = await TranslationRepository.instance.ayah(l);
          if (a != null) ayah[l] = a.texts;
          final f = await TranslationRepository.instance.tafsir(l);
          if (f != null) tafsir[l] = f.texts;
        }
        if (!mounted || key != _trLoadedKey) return;
        setState(() => _trTexts = OverlayTranslationTexts(
            ayah: ayah, tafsir: tafsir, surahNames: TranslationRepository.instance.surahNames));
      } catch (_) {
        // بدون ترجمة: يظهر العربي فقط.
      }
    }();
  }

  // ---------------------------- تبويب الخطوط ----------------------------

  Widget _fontsTab() {
    final layout = _es.layout;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('ed.ayahFont')),
        SegmentedButton<AyahFont>(
          showSelectedIcon: false,
          segments: [
            for (final f in AyahFont.values) ButtonSegment(value: f, label: Text(context.ayahFontLabel(f))),
          ],
          selected: {_es.font},
          onSelectionChanged: _can ? (s) => _setStyle(_es.copyWith(font: s.first)) : null,
        ),
        const SizedBox(height: 8),
        Text(context.tr('ed.tafsirFont')),
        SegmentedButton<TafsirFont>(
          showSelectedIcon: false,
          segments: [
            for (final f in TafsirFont.values) ButtonSegment(value: f, label: Text(context.tafsirFontLabel(f))),
          ],
          selected: {_es.tafsirFont},
          onSelectionChanged:
              _can ? (s) => _setStyle(_es.copyWith(tafsirFont: s.first)) : null,
        ),
        const SizedBox(height: 8),
        Text(context.tr('ed.tafsirSplitMode')),
        SegmentedButton<TafsirMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: TafsirMode.split, label: Text(context.tr('ed.tafsirSplit'))),
            ButtonSegment(value: TafsirMode.fullUnderEachPart, label: Text(context.tr('ed.tafsirFull'))),
          ],
          selected: {_es.tafsirMode},
          onSelectionChanged:
              _can ? (s) => _setStyle(_es.copyWith(tafsirMode: s.first)) : null,
        ),
      ],
    );
  }

  // ---------------------------- تبويب الأحجام ----------------------------
  // (يوم 12، طلب أنس: الأحجام أداة لحالها، منفصلة عن الخطوط.)

  /// قسم الأحجام: زرين: (1) المقاطع: كل المقاطع مع بعض / المقطع الظاهر لحاله،
  /// (2) العناصر: كل العناصر مع بعض / العنصر لحاله.
  Widget _sizesSection() {
    final seg = _targetSeg;
    final idx = _segIdx.value;
    final cur = idx == null
        ? null
        : _timeline.items.where((i) => i.index == idx).firstOrNull?.segment;
    final curName = cur == null
        ? context.tr('ed.noVisible')
        : '${_surahLookup(cur.surah ?? 0) ?? context.tr('project.surahN', {'n': '${cur.surah}'})} • ${cur.ayah ?? ''}'
            '${cur.partCount > 1 ? context.tr('ed.partOf', {'a': '${cur.part}', 'b': '${cur.partCount}'}) : ''}';
    final hasOverride = seg != null && _style.segmentScales.containsKey(seg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(context.tr('tool.sizes'))),
            if (_scopeSeg == null)
            FilterChip(
              avatar: Icon(_perSegment ? Icons.looks_one_outlined : Icons.layers, size: 18),
              label: Text(_perSegment ? context.tr('ed.perSegment') : context.tr('ed.allSegments')),
              selected: _perSegment,
              onSelected: _can ? (v) => setState(() => _perSegment = v) : null,
            ),
            const SizedBox(width: 6),
            FilterChip(
              avatar: Icon(_linkSizes ? Icons.link : Icons.link_off, size: 18),
              label: Text(_linkSizes ? context.tr('ed.allElements') : context.tr('ed.eachElement')),
              selected: _linkSizes,
              onSelected: _can ? (v) => setState(() => _linkSizes = v) : null,
            ),
          ],
        ),
        if (_perSegment && _scopeSeg == null)
          Row(
            children: [
              Expanded(
                child: Text(context.tr('ed.visibleSegment', {'name': curName}),
                    style: const TextStyle(fontSize: 12, color: _gold)),
              ),
              if (hasOverride)
                TextButton(
                  onPressed: () => _resetSegment(seg),
                  child: Text(context.tr('ed.resetSize')),
                ),
            ],
          ),
        _Note(context.tr(_scopeSeg != null
            ? 'ed.sizeThisAyah'
            : _perSegment
                ? 'ed.sizePerSegment'
                : 'ed.sizeAll')),
        _Note(context.tr('ed.selectHint')),
        for (final e in OverlayElement.values)
          if (_es.layout.isEnabled(e) && e.available)
            Row(
              children: [
                SizedBox(width: 92, child: Text(context.elementLabel(e), style: const TextStyle(fontSize: 12))),
                Expanded(
                  child: Slider(
                    value: _scaleOf(e, seg),
                    min: ElementPlacement.minScale,
                    max: ElementPlacement.maxScale,
                    divisions: 20,
                    label: context.tr('common.percent', {'p': (_scaleOf(e, seg) * 100).round()}),
                    onChanged: _can && !_noSegment ? (v) => _scaleTo(e, v) : null,
                  ),
                ),
                SizedBox(
                    width: 40,
                    child: Text(context.tr('common.percent', {'p': (_scaleOf(e, seg) * 100).round()}),
                        style: const TextStyle(fontSize: 12))),
              ],
            ),
      ],
    );
  }

  // ----------------------------- تبويب الألوان -----------------------------

  Widget _colorsTab() {
    final bg = _es.background;
    final shadowOn = _es.shadowStrength > 0;
    final opposite = context.tr(_es.color == OverlayTextColor.white ? 'color.black' : 'color.white');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // لون النص: أبيض أو أسود بس (قرار أنس).
        SegmentedButton<OverlayTextColor>(
          showSelectedIcon: false,
          segments: [
            for (final c in OverlayTextColor.values)
              ButtonSegment(
                value: c,
                icon: Icon(Icons.circle, color: c.text, shadows: const [
                  Shadow(color: Colors.grey, blurRadius: 2),
                ]),
                label: Text(context.tr('ed.textColor', {'c': context.colorLabel(c)})),
              ),
          ],
          selected: {_es.color},
          onSelectionChanged: _can
              ? (s) {
                  _setStyle(_es.copyWith(color: s.first));
                  setState(() {
                    _colorTouched = true;
                    _colorNote = null;
                  });
                }
              : null,
        ),
        if (_colorNote != null) _Note(_colorNote!),
        const SizedBox(height: 4),
        _Note(context.tr('ed.colorsNote')),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: shadowOn,
          onChanged: _can
              ? (v) => _setStyle(_es.copyWith(shadowStrength: v ? _lastShadow : 0))
              : null,
          title: Text(context.tr('ed.shadowFor', {'c': opposite})),
        ),
        Row(
          children: [
            SizedBox(width: 74, child: Text(context.tr('ed.shadowStrength'), style: const TextStyle(fontSize: 12))),
            Expanded(
              child: Slider(
                value: _es.shadowStrength,
                divisions: 20,
                label: context.tr('common.percent', {'p': (_es.shadowStrength * 100).round()}),
                onChanged: _can
                    ? (v) {
                        if (v > 0) _lastShadow = v;
                        _setStyle(_es.copyWith(shadowStrength: v));
                      }
                    : null,
              ),
            ),
            SizedBox(
                width: 44,
                child: Text(context.tr('common.percent', {'p': (_es.shadowStrength * 100).round()}),
                    style: const TextStyle(fontSize: 12))),
          ],
        ),
        _Note(context.tr('ed.shadowNote')),
        const SizedBox(height: 4),
        Text(context.tr('ed.bgTitle')),
        SegmentedButton<OverlayBackgroundMode>(
          showSelectedIcon: false,
          segments: [
            for (final m in OverlayBackgroundMode.values)
              ButtonSegment(value: m, label: Text(context.backgroundLabel(m))),
          ],
          selected: {bg.mode},
          onSelectionChanged:
              _can ? (s) => _setStyle(_es.copyWith(background: bg.copyWith(mode: s.first))) : null,
        ),
        if (bg.mode != OverlayBackgroundMode.none)
          Row(
            children: [
              SizedBox(width: 74, child: Text(context.tr('ed.opacity'), style: const TextStyle(fontSize: 12))),
              Expanded(
                child: Slider(
                  value: bg.opacity,
                  max: OverlayBackground.maxOpacity,
                  divisions: 18,
                  label: context.tr('common.percent', {'p': (bg.opacity * 100).round()}),
                  onChanged: _can
                      ? (v) => _setStyle(_es.copyWith(background: bg.copyWith(opacity: v)))
                      : null,
                ),
              ),
              SizedBox(
                  width: 44,
                  child: Text(context.tr('common.percent', {'p': (bg.opacity * 100).round()}),
                      style: const TextStyle(fontSize: 12))),
            ],
          ),
      ],
    );
  }

  // ---------------------------- تبويب القوالب ----------------------------

  Widget _templatesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('ed.readyTemplates')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in builtInTemplates)
              ActionChip(
                label: Text(context.templateName(t)),
                onPressed: () => _apply(t),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(context.tr('ed.myTemplates'))),
            TextButton.icon(
              onPressed: _can ? _saveCurrent : null,
              icon: const Icon(Icons.add),
              label: Text(context.tr('ed.saveCurrent')),
            ),
          ],
        ),
        if (!_can)
          _Note(context.tr('ed.paidTemplates'))
        else if (_templates.userTemplates.isEmpty)
          _Note(context.tr('ed.noTemplates')),
        for (final t in _templates.userTemplates)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            onTap: _can ? () => _apply(t) : null,
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: context.tr('ed.updateTemplate'),
                  icon: const Icon(Icons.save_as, size: 20),
                  onPressed: _can ? () => _updateTemplate(t) : null,
                ),
                IconButton(
                  tooltip: context.tr('ed.rename'),
                  icon: const Icon(Icons.edit, size: 20),
                  onPressed: _can ? () => _renameTemplate(t) : null,
                ),
                IconButton(
                  tooltip: context.tr('ed.delete'),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: _can ? () => _deleteTemplate(t) : null,
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _apply(OverlayTemplate t) {
    if (_scopeSeg != null) {
      _setStyle(t.applyTo(_es));
      setState(() => _selected = null);
      return;
    }
    _checkpoint();
    setState(() {
      _style = t.applyTo(_style).copyWith(segmentStyles: _style.segmentStyles);
      // قالب المستخدم بيرجّع لونه؛ والجاهز بيحافظ على اللون الحالي.
      if (!t.builtIn) _colorTouched = true;
      if (_es.shadowStrength > 0) _lastShadow = _es.shadowStrength;
      _colorNote = null;
      _selected = null;
    });
    // القالب بيمسح أحجام كل مقطع (قرار يوم 9): الملف المحفوظ لازم يتبعه.
    if (_hasEdits) _saveEdits();
  }

  Future<String?> _askName(String title, {String initial = ''}) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: ctx.tr('ed.templateName')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('common.cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text), child: Text(ctx.tr('common.save'))),
        ],
      ),
    );
    c.dispose();
    return r;
  }

  Future<void> _saveCurrent() async {
    final name = await _askName(context.tr('ed.saveAsTemplate'));
    if (name == null || !mounted) return;
    await _templates.add(name, _es);
    if (mounted) setState(() {});
  }

  Future<void> _updateTemplate(OverlayTemplate t) async {
    await _templates.updateStyle(t.id, _es);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr('ed.templateUpdated', {'name': t.name}))));
  }

  Future<void> _renameTemplate(OverlayTemplate t) async {
    final name = await _askName(context.tr('ed.rename'), initial: t.name);
    if (name == null || !mounted) return;
    await _templates.rename(t.id, name);
    if (mounted) setState(() {});
  }

  Future<void> _deleteTemplate(OverlayTemplate t) async {
    await _templates.delete(t.id);
    if (mounted) setState(() {});
  }
}

/// زر بشريط الأدوات السفلي (أيقونة + اسم)، زي CapCut.
class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final int? badge;
  final bool dim;

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.badge,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? (dim ? Colors.white60 : Colors.white);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: SizedBox(
        width: 70,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: c, size: 26),
                if (badge != null)
                  Positioned(
                    top: -6,
                    left: -10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                          color: AyahColors.review, borderRadius: BorderRadius.circular(10)),
                      child: Text('$badge',
                          style: const TextStyle(
                              fontFamily: kUiFont, fontSize: 10, fontWeight: FontWeight.w700, color: Colors.black)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            FitText(label,
                alignment: Alignment.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 11.5, color: c)),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text, style: const TextStyle(fontSize: 11, color: Colors.white60)),
      );
}

/// إطار ذهبي حوالين العنصر المختار (بإحداثيات الفيديو).
class _SelectionPainter extends CustomPainter {
  final Rect? Function() rect;
  final double unit;

  _SelectionPainter({required Listenable repaint, required this.rect, required this.unit})
      : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final r = rect();
    if (r == null) return;
    final paint = Paint()
      ..color = _gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.004 < 2 ? 2 : unit * 0.004;
    canvas.drawRRect(
        RRect.fromRectAndRadius(r.inflate(unit * 0.01), Radius.circular(unit * 0.012)),
        paint);
  }

  @override
  bool shouldRepaint(covariant _SelectionPainter old) => true;
}

/// خطوط الإرشاد: وسط الفيديو بالذهبي، والمحاذاة مع عناصر ثانية بالسماوي.
class _GuidesPainter extends CustomPainter {
  final ValueListenable<List<SnapGuide>> guides;
  final double unit;

  _GuidesPainter({required this.guides, required this.unit}) : super(repaint: guides);

  @override
  void paint(Canvas canvas, Size size) {
    final w = unit * 0.003 < 1.5 ? 1.5 : unit * 0.003;
    for (final g in guides.value) {
      final paint = Paint()
        ..color = g.kind == GuideKind.center ? _gold : Colors.cyanAccent
        ..strokeWidth = w;
      if (g.axis == GuideAxis.vertical) {
        canvas.drawLine(Offset(g.position, 0), Offset(g.position, size.height), paint);
      } else {
        canvas.drawLine(Offset(0, g.position), Offset(size.width, g.position), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GuidesPainter old) => true;
}
