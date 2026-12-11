import 'dart:io';

import 'package:flutter/material.dart';

import '../asr/file_downloader.dart';
import '../data/quran_database.dart';
import '../editor/waveform.dart';
import '../pipeline/project_input.dart';
import '../pipeline/recitation_pipeline.dart';
import '../platform/media_picker.dart';
import '../platform/video_exporter.dart';
import '../projects/project_media.dart';
import '../projects/recent_projects.dart';
import '../ui/app_settings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import 'overlay_editor_screen.dart';
import '../l10n/strings.dart';

enum _AnalysisState { validating, analyzing, done, error }

/// شاشة تحليل بسيطة (يوم 6، **مش التصميم النهائي**): بتعرض المقطع المختار
/// ومعلوماته، وبعدها تقدّم التحليل بمراحل [PipelineStage]، وبالآخر قائمة
/// المقاطع (النص والتفسير). حالات الخطأ: ما في صوت، المقطع قصير، ما انلقط
/// قرآن، والنت مقطوع أول مرة (تحميل محرك التعرف).
class AnalysisScreen extends StatefulWidget {
  final ProjectInput input;
  const AnalysisScreen({super.key, required this.input});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late ProjectInput _input;
  _AnalysisState _state = _AnalysisState.validating;
  PipelineStage? _stage;
  double? _progress;
  PipelineResult? _result;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _input = widget.input;
    _validateAndRun();
  }

  Future<void> _validateAndRun() async {
    setState(() {
      _state = _AnalysisState.validating;
      _errorMessage = null;
    });
    final info = _input.videoInfo;
    if (info.tooShort) {
      setState(() {
        _state = _AnalysisState.error;
        _errorMessage =
            context.tr('analysis.tooShort', {'s': info.durationSeconds.toStringAsFixed(1)});
      });
      return;
    }
    if (!info.hasAudioTrack && !_input.useExternalAudio) {
      setState(() {
        _state = _AnalysisState.error;
        _errorMessage = context.tr('analysis.noAudio');
      });
      return;
    }
    await _run();
  }

  Future<void> _run() async {
    setState(() {
      _state = _AnalysisState.analyzing;
      _stage = null;
      _progress = null;
    });
    try {
      final result = await RecitationPipeline.instance.analyze(
        _input.recognitionSourcePath,
        onStage: (stage, progress) {
          if (!mounted) return;
          setState(() {
            _stage = stage;
            _progress = progress;
          });
        },
      );
      if (!mounted) return;
      final anyAyah = result.segments.any((s) => s.isAyah);
      if (!anyAyah) {
        setState(() {
          _state = _AnalysisState.error;
          _errorMessage = context.tr('analysis.noQuran');
        });
        return;
      }
      setState(() {
        _result = result;
        _state = _AnalysisState.done;
      });
      _remembering = _rememberProject(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _AnalysisState.error;
        _errorMessage = _describeError(e);
      });
    }
  }

  String _describeError(Object e) {
    if (e is DownloadException) {
      return context.tr('analysis.downloadError', {'e': e.message});
    }
    if (e is SocketException || e is HttpException) {
      return context.tr('analysis.offline');
    }
    return context.tr('common.errorOccurred', {'e': '$e'});
  }

  Future<void> _pickExternalAudio() async {
    final picked = await MediaPicker.pick();
    if (picked == null) return;
    setState(() => _input = _input.withExternalAudio(picked.path));
    await _validateAndRun();
  }

  /// المشروع بيتسجّل بـ "مشاريع القرآن الأخيرة" مع نتيجة التحليل (عشان يرجع
  /// يفتح المحرر بدون تحليل جديد) وموجة مصغّرة للبطاقة.
  Future<void> _rememberProject(PipelineResult r) async {
    try {
      Map<int, String> names = const {};
      try {
        final all = await QuranDatabase.instance.allSurahs();
        names = {for (final s in all) s.number: s.nameArabic};
      } catch (_) {}
      final d = describeProject(r.segments, (n) => names[n]);
      List<double> wave = const [];
      try {
        final peaks = await extractPeaksFromWavFile(r.wavPath);
        wave = downsampleWave(peaks.peaks);
      } catch (_) {}
      final v = _input.videoInfo;
      final store = await AppSettings.projects();
      // ملف داخل مجلد مشروع = نفس المشروع (لا نكرّره في القائمة).
      final id = isInside(_input.videoPath, store.mediaRoot)
          ? File(_input.videoPath).parent.uri.pathSegments.where((e) => e.isNotEmpty).last
          : recentProjectId(_input.videoPath);
      // يوم 13: الفيديو (وملف التلاوة) إلى مجلد المشروع، كي لا يضيع المشروع إن
      // حذف النظام نسخة cache. التعديلات تُحفظ من الآن باسم المسار الجديد.
      try {
        final paths = await importProjectMedia(
          mediaDir: store.mediaDirFor(id),
          video: _input.videoPath,
          audio: _input.externalAudioPath,
          freeBytes: VideoExporter.freeBytes,
          movable: (p) => p.contains('/cache/'),
        );
        if (mounted) setState(() => _input = _input.withPaths(video: paths.video, audio: paths.audio));
      } on NotEnoughSpaceException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.tr('project.noSpace', {'mb': (e.neededBytes / (1024 * 1024)).ceil()}))));
        }
      } catch (_) {
        // يبقى المسار الأصلي.
      }
      await store.upsert(
        RecentProject(
          id: id,
          videoPath: _input.videoPath,
          externalAudioPath: _input.externalAudioPath,
          useExternalAudio: _input.useExternalAudio,
          title: d.title,
          subtitle: d.subtitle,
          ayahCount: d.ayahs,
          durationSeconds: v.durationSeconds,
          width: v.width,
          height: v.height,
          rotation: v.rotationDegrees,
          fps: v.fps,
          hasAudioTrack: v.hasAudioTrack,
          updatedAt: DateTime.now(),
          wave: wave,
          surahs: d.surahs,
          firstAyah: d.first,
          lastAyah: d.last,
        ),
        analysis: r.segments,
      );
      AppSettings.projectsChanged();
    } catch (_) {
      // القائمة مش ضرورية للتحليل نفسه.
    }
  }

  /// حفظ المشروع (ونسخ ملفاته) الجاري، كي يفتح المحرر بالمسار النهائي.
  Future<void>? _remembering;

  Future<void> _openEditor() async {
    final r = _result;
    if (r == null) return;
    try {
      await _remembering;
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OverlayEditorScreen(
        input: _input,
        segments: r.segments,
        wavPath: r.wavPath,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final busy = _state == _AnalysisState.analyzing || _state == _AnalysisState.validating;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('analysis.title'))),
      body: AyahBackground(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            children: [
              _VideoInfoCard(input: _input),
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                child: Row(
                  children: [
                    Icon(Icons.graphic_eq_rounded, color: p.accentText),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_input.hasExternalAudio ? context.tr('analysis.externalFile') : context.tr('analysis.recitationAudio'),
                              style: Theme.of(context).textTheme.titleSmall),
                          Text(
                            _input.hasExternalAudio
                                ? _input.externalAudioPath!.split('/').last
                                : context.tr('analysis.fromVideo'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (_input.hasExternalAudio)
                      Switch(
                        value: _input.useExternalAudio,
                        onChanged: busy
                            ? null
                            : (v) {
                                setState(() => _input = _input.withUseExternalAudio(v));
                                _validateAndRun();
                              },
                      ),
                    IconButton(
                      tooltip: _input.hasExternalAudio ? context.tr('analysis.changeFile') : context.tr('analysis.addFile'),
                      onPressed: busy ? null : _pickExternalAudio,
                      icon: Icon(_input.hasExternalAudio ? Icons.swap_horiz_rounded : Icons.add_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: KeyedSubtree(key: ValueKey(_state), child: _buildBody()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final p = AyahPalette.of(context);
    final tt = Theme.of(context).textTheme;
    switch (_state) {
      case _AnalysisState.validating:
      case _AnalysisState.analyzing:
        final pct = _progress == null ? null : (_progress! * 100).round();
        return GlassCard(
          padding: const EdgeInsets.fromLTRB(22, 34, 22, 26),
          child: Column(
            children: [
              const GoldLoader(size: 96),
              const SizedBox(height: 22),
              Text(_stage == null ? context.tr('analysis.preparing') : _stage!.label(context.strings),
                  textAlign: TextAlign.center, style: tt.titleMedium),
              const SizedBox(height: 6),
              Text(pct == null ? context.tr('analysis.moments') : context.tr('common.percent', {'p': pct}),
                  style: TextStyle(
                      fontFamily: kUiFont, fontSize: 28, fontWeight: FontWeight.w700, color: p.accentText)),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(value: _progress, minHeight: 8),
              ),
              const SizedBox(height: 16),
              Text(context.tr('analysis.onDevice'),
                  textAlign: TextAlign.center, style: tt.bodySmall),
            ],
          ),
        );
      case _AnalysisState.error:
        return GlassCard(
          borderColor: AyahColors.danger.withValues(alpha: 0.7),
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const Icon(Icons.error_outline_rounded, size: 54, color: AyahColors.danger),
              const SizedBox(height: 12),
              Text(_errorMessage ?? context.tr('analysis.unknownError'),
                  textAlign: TextAlign.center, style: tt.bodyLarge),
              const SizedBox(height: 18),
              GoldButton(label: context.tr('common.retry'), icon: Icons.refresh_rounded, onPressed: _validateAndRun),
            ],
          ),
        );
      case _AnalysisState.done:
        final r = _result!;
        final refs = r.ayahRefs;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassCard(
              highlight: true,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, gradient: AyahColors.goldVertical),
                    child: const Icon(Icons.check_rounded, size: 38, color: AyahColors.ink),
                  ),
                  const SizedBox(height: 14),
                  Text(context.tr('analysis.found', {'n': refs.length}),
                      style: tt.headlineSmall),
                  const SizedBox(height: 4),
                  Text(context.tr('analysis.editHint'),
                      textAlign: TextAlign.center, style: tt.bodySmall),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final ref in refs.take(24)) AyahTag(toArabicDigits(ref)),
                      if (refs.length > 24) AyahTag('+${toArabicDigits('${refs.length - 24}')}', gold: false),
                    ],
                  ),
                  const SizedBox(height: 22),
                  GoldButton(
                    label: context.tr('analysis.openEditor'),
                    icon: Icons.movie_creation_rounded,
                    onPressed: _openEditor,
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

class _VideoInfoCard extends StatelessWidget {
  final ProjectInput input;
  const _VideoInfoCard({required this.input});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final v = input.videoInfo;
    final orientationLabel = switch (v.orientation) {
      VideoOrientation.portrait => context.tr('video.portrait'),
      VideoOrientation.landscape => context.tr('video.landscape'),
      VideoOrientation.square => context.tr('video.square'),
    };
    Widget chip(IconData i, String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AyahColors.gold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 14, color: p.accentText),
            const SizedBox(width: 5),
            Text(t, style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.text)),
          ]),
        );
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, gradient: AyahColors.goldVertical),
                child: Icon(
                    input.source == VideoSource.camera
                        ? Icons.videocam_rounded
                        : Icons.movie_rounded,
                    color: AyahColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(input.videoPath.split('/').last,
                    style: Theme.of(context).textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              chip(Icons.aspect_ratio_rounded, '${v.rotatedWidth}×${v.rotatedHeight} • $orientationLabel'),
              chip(Icons.timer_outlined, context.tr('video.seconds', {'s': v.durationSeconds.toStringAsFixed(1)})),
              if (v.fps > 0) chip(Icons.speed_rounded, '${v.fps.toStringAsFixed(0)}fps'),
              chip(v.hasAudioTrack ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  v.hasAudioTrack ? context.tr('video.hasAudio') : context.tr('video.noAudio')),
            ],
          ),
        ],
      ),
    );
  }
}
