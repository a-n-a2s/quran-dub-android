import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../export/export_plan.dart';
import '../export/export_request.dart';
import '../export/export_settings.dart';
import '../export/export_status.dart';
import '../export/overlay_renderer.dart';
import '../overlay/overlay_colors.dart';
import '../overlay/overlay_metrics.dart';
import '../platform/video_exporter.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../l10n/strings.dart';

/// شاشة التصدير (يوم 8، بسيطة، مش التصميم النهائي): ملخص → تجهيز النص (صور
/// بـ AyahOverlayFrame) → تصدير بالخلفية (إشعار) → نجاح (مشاركة/فتح/حفظ) أو
/// خطأ بالعربي. بتنفتح من شاشة المعاينة بنفس اختيارات المستخدم هناك.
class ExportScreen extends StatefulWidget {
  final ExportRequest request;

  /// للتجربة (integration test): بيبلّش لحاله.
  final bool autoStart;

  /// بينادى لما التصدير يخلص (نجاح/خطأ/إلغاء) — للتجربة.
  final void Function(ExportStatus status, ExportPlan? plan, String? workDir)?
      onFinished;

  const ExportScreen({
    super.key,
    required this.request,
    this.autoStart = false,
    this.onFinished,
  });

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final OverlayRenderController _renderer = OverlayRenderController();
  ExportStatus _status = ExportStatus.idle;
  ExportPlan? _plan;

  /// التصدير اللي الشاشة بتتابعه (الحالي، أو واحد شغّال من قبل ما تنفتح:
  /// المستخدم طلع من الشاشة ورجع).
  String? _activeId;
  String? _workDir;
  StreamSubscription<ExportStatus>? _sub;
  bool _cancelRequested = false;
  bool _otherExportRunning = false;
  bool _notificationsOff = false;
  bool _finishedReported = false;
  final Stopwatch _prepareWatch = Stopwatch();
  int? _prepareMs;

  @override
  void initState() {
    super.initState();
    _sub = VideoExporter.statusStream.listen(_onStatus, onError: (_) {});
    VideoExporter.status().then((s) {
      if (!mounted || _activeId != null) return;
      // تصدير لسا شغّال بالخلفية (طلعنا من الشاشة ورجعنا): بنكمّل نتابعه.
      if (s.phase.isRunning && s.id != null) {
        setState(() {
          _activeId = s.id;
          _status = s;
        });
      }
    }).catchError((_) {});
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onStatus(ExportStatus s) {
    if (!mounted) return;
    final id = _activeId;
    if (id == null) {
      // تصدير ثاني (من قبل) لسا شغّال؟
      if (s.phase.isRunning != _otherExportRunning) {
        setState(() => _otherExportRunning = s.phase.isRunning);
      }
      return;
    }
    if (s.id != id && !(s.id == null && s.phase.isFinished)) return;
    if (s.phase == ExportPhase.idle) return;
    setState(() => _status = s);
    if (s.phase.isFinished) _reportFinished(s);
  }

  void _reportFinished(ExportStatus s) {
    if (_finishedReported) return;
    _finishedReported = true;
    widget.onFinished?.call(s, _plan, _workDir);
  }

  void _fail(ExportErrorKind kind, String detail) {
    final s = ExportStatus(
        id: _activeId,
        phase: ExportPhase.failed,
        error: kind,
        errorDetail: detail);
    setState(() => _status = s);
    _reportFinished(s);
  }

  Future<void> _start() async {
    if (_status.phase.isRunning) return;
    setState(() {
      _status = const ExportStatus(phase: ExportPhase.preparing);
      _cancelRequested = false;
      _finishedReported = false;
      _plan = null;
      _activeId = null;
      _prepareMs = null;
    });
    _prepareWatch
      ..reset()
      ..start();
    try {
      await VideoExporter.trace('START');
      await VideoExporter.trace('dart:permissions');
      // صلاحيات وقت الحاجة بس: الإشعارات (13+)، والتخزين (7–9 بس).
      final notif = await VideoExporter.requestNotificationPermission();
      await VideoExporter.requestStoragePermission();
      if (mounted) setState(() => _notificationsOff = !notif);

      final tmp = await getTemporaryDirectory();
      final now = DateTime.now();
      final id = 'exp${now.millisecondsSinceEpoch}';
      final workDir = '${tmp.path}/export/$id';
      await Directory('$workDir/overlays').create(recursive: true);
      _workDir = workDir;
      final req = widget.request;
      final plan = planForRequest(req, id: id, workDir: workDir, now: now);

      final free = await VideoExporter.freeBytes(workDir);
      final needed = plan.estimatedBytes * 2 + 50 * 1024 * 1024;
      if (free >= 0 && free < needed) {
        _fail(ExportErrorKind.noSpace,
            'المتاح ${formatBytes(free)}، والمطلوب ~${formatBytes(needed)}'); // l10n-ignore
        return;
      }

      await VideoExporter.trace(
          'dart:plan ${plan.size.width}x${plan.size.height} cues=${plan.cues.length} band=${plan.band.height}');
      // صور النص: نفس AyahOverlayFrame ونفس الخط الزمني تبع المعاينة.
      final tl = req.timeline;
      final metrics = OverlayMetrics.forSize(plan.size.width, plan.size.height);
      assert(overlayBandForLayouts(metrics, req.style.allLayouts).top == plan.band.top);
      for (var i = 0; i < tl.items.length; i++) {
        if (_cancelRequested || !mounted) {
          await _cleanup(workDir);
          if (mounted) {
            setState(() => _status = const ExportStatus(phase: ExportPhase.cancelled));
          }
          return;
        }
        await VideoExporter.trace('dart:render ${i + 1}/${tl.items.length}');
        final png = await _renderer.renderPng(OverlayRenderJob(
          width: plan.size.width,
          height: plan.size.height,
          band: plan.band,
          item: tl.items[i],
          style: req.style,
          surahNames: req.surahNames,
          translations: req.translations,
        ));
        await File(plan.cues[i].png).writeAsBytes(png, flush: false);
        if (mounted) {
          setState(() => _status = ExportStatus(
              phase: ExportPhase.preparing,
              fraction: (i + 1) / tl.items.length));
        }
      }
      _prepareMs = _prepareWatch.elapsedMilliseconds;
      await VideoExporter.trace('dart:rendered all, writing plan');

      final json = plan.toJson()
        ..['keepWorkFiles'] = req.keepWorkFiles
        ..['style'] = req.style.toJson();
      final planPath = '$workDir/plan.json';
      await File(planPath).writeAsString(jsonEncode(json));
      if (_cancelRequested || !mounted) {
        await _cleanup(workDir);
        if (mounted) {
          setState(() => _status = const ExportStatus(phase: ExportPhase.cancelled));
        }
        return;
      }
      _plan = plan;
      _activeId = plan.id;
      setState(() => _status = ExportStatus(id: plan.id, phase: ExportPhase.encoding));
      await VideoExporter.trace('dart:calling start');
      await VideoExporter.start(planPath);
      await VideoExporter.trace('dart:start returned');
    } on PlatformException catch (e) {
      _fail(ExportErrorKind.unknown, '${e.code}: ${e.message}');
    } catch (e) {
      _fail(ExportErrorKind.overlay, e.toString());
    }
  }

  Future<void> _cleanup(String workDir) async {
    try {
      await Directory(workDir).delete(recursive: true);
    } catch (_) {}
  }

  Future<void> _cancel() async {
    if (_status.phase == ExportPhase.preparing) {
      setState(() => _cancelRequested = true);
    } else {
      await VideoExporter.cancel();
    }
  }

  Future<void> _call(Future<void> Function() f, String failMsg) async {
    try {
      await f();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$failMsg ($e)')));
    }
  }

  String _report() {
    final s = _status;
    final p = _plan;
    final req = widget.request;
    final b = StringBuffer()
      ..writeln('تقرير التصدير (آية ستوديو)') // l10n-ignore
      ..writeln('الحالة: ${s.phase.name}${s.error != null ? ' (${s.error!.name})' : ''}') // l10n-ignore
      ..writeln('الأصل: ${req.input.videoInfo}') // l10n-ignore
      ..writeln('الشكل: ${req.style}'); // l10n-ignore
    if (p != null) {
      b
        ..writeln('الناتج المطلوب: ${p.size}، ${(p.videoBitrate / 1e6).toStringAsFixed(1)}Mbps، ' // l10n-ignore
            '${p.fps.toStringAsFixed(2)}fps، صوت ${p.audio.kind}') // l10n-ignore
        ..writeln('شريط النص: ${p.band}، صور النص: ${p.cues.length}') // l10n-ignore
        ..writeln('الملف: ${p.fileName}'); // l10n-ignore
    }
    if (_prepareMs != null) b.writeln('تجهيز النص: ${_prepareMs}ms'); // l10n-ignore
    if (s.phase == ExportPhase.done) {
      b
        ..writeln('الناتج الفعلي: ${s.width}×${s.height}، ' // l10n-ignore
            '${s.fileSizeBytes != null ? formatBytes(s.fileSizeBytes!) : '?'}، ' // l10n-ignore
            '${((s.averageVideoBitrate ?? 0) / 1e6).toStringAsFixed(1)}Mbps')
        ..writeln('المدة: ${((s.durationMs ?? 0) / 1000).toStringAsFixed(2)}s، ' // l10n-ignore
            'وقت التصدير: ${((s.elapsedMs ?? 0) / 1000).toStringAsFixed(1)}s') // l10n-ignore
        ..writeln('المرمّز: ${s.videoEncoder}') // l10n-ignore
        ..writeln(s.savedToGallery ? 'في المعرض: ${s.galleryPath}' : 'غير محفوظ في المعرض'); // l10n-ignore
    }
    if (s.errorDetail != null) b.writeln('تفاصيل: ${s.errorDetail}'); // l10n-ignore
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('export.title'))),
      body: AyahBackground(
        child: Stack(
          children: [
            Positioned.fill(child: SafeArea(child: _body())),
            // مكان رسم صور النص (مخفي، حجمه صفر).
            Positioned(left: 0, top: 0, child: OverlayRenderHost(controller: _renderer)),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    final p = AyahPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: p.accentText),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text, style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.text))),
        ],
      ),
    );
  }

  Widget _body() {
    final p = AyahPalette.of(context);
    final tt = Theme.of(context).textTheme;
    final s = _status;
    final req = widget.request;
    final size = req.size;
    final info = req.input.videoInfo;
    final audio = ExportAudio.forInput(req.input, req.effectiveTools);
    final idleLike = s.phase == ExportPhase.idle ||
        s.phase == ExportPhase.failed ||
        s.phase == ExportPhase.cancelled;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('export.summary'), style: tt.titleMedium),
              const SizedBox(height: 6),
              _infoRow(Icons.aspect_ratio_rounded,
                  '${size.width}×${size.height}'
                  '${size.width != info.rotatedWidth || size.height != info.rotatedHeight ? context.tr('export.original', {'w': '${info.rotatedWidth}', 'h': '${info.rotatedHeight}'}) : ''}'
                  '${context.tr('export.seconds', {'s': (req.outputDuration ?? info.durationSeconds).toStringAsFixed(1)})}'
                  '${req.effectiveTools.isTrimmed(info.durationSeconds) ? context.tr('export.afterTrim') : ''}'),
              _infoRow(
                  Icons.graphic_eq_rounded,
                  switch (audio) {
                    ExternalAudio() => context.tr('export.audioExternal'),
                    MixedAudio() => context.tr('export.audioMixed'),
                    NoAudio() =>
                      info.hasAudioTrack ? context.tr('export.audioMuted') : context.tr('export.noAudio'),
                    OriginalAudio(:final gain) => gain < 0.999
                        ? context.tr('export.audioVideoGain', {'p': (gain * 100).round()})
                        : context.tr('export.audioOriginal'),
                  }),
              if (req.effectiveTools.darken > 0.001)
                _infoRow(Icons.brightness_6_rounded,
                    context.tr('export.darken', {'p': (req.effectiveTools.darken * 100).round()})),
              _infoRow(Icons.text_fields_rounded,
                  '${context.tr('export.textColor', {'c': context.tr(req.style.color == OverlayTextColor.white ? 'color.white' : 'color.black')})}'
                  '${req.style.shadowStrength > 0 ? context.tr('export.shadow', {'p': (req.style.shadowStrength * 100).round()}) : ''}'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_otherExportRunning && !s.phase.isRunning)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(context.tr('export.other'),
                style: TextStyle(fontFamily: kUiFont, color: AyahColors.review)),
          ),
        if (idleLike)
          GlassCard(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
            borderColor: s.phase == ExportPhase.failed ? AyahColors.danger.withValues(alpha: 0.7) : null,
            child: Column(
              children: [
                ShaderMask(
                  shaderCallback: (r) => AyahColors.goldVertical.createShader(r),
                  child: Icon(
                      s.phase == ExportPhase.failed
                          ? Icons.error_outline_rounded
                          : Icons.movie_filter_rounded,
                      size: 64,
                      color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  s.phase == ExportPhase.idle ? context.tr('export.ready') : s.label,
                  textAlign: TextAlign.center,
                  style: tt.titleMedium?.copyWith(
                      color: s.phase == ExportPhase.failed ? AyahColors.danger : null),
                ),
                const SizedBox(height: 6),
                Text(context.tr('export.burnHint'),
                    textAlign: TextAlign.center, style: tt.bodySmall),
                const SizedBox(height: 18),
                GoldButton(
                  onPressed: _otherExportRunning ? null : _start,
                  icon: Icons.file_download_rounded,
                  label: s.phase == ExportPhase.idle ? context.tr('export.start') : context.tr('common.retry'),
                ),
              ],
            ),
          ),
        if (s.phase.isRunning)
          GlassCard(
            highlight: true,
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            child: Column(
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: s.progress,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          backgroundColor: p.dark ? Colors.white10 : Colors.black12,
                        ),
                      ),
                      Text(context.tr('common.percent', {'p': (s.progress * 100).round()}),
                          style: TextStyle(
                              fontFamily: kUiFont,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: p.accentText)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(s.label, textAlign: TextAlign.center, style: tt.titleMedium),
                const SizedBox(height: 8),
                Text(
                  s.phase == ExportPhase.preparing
                      ? context.tr('export.stayHint')
                      : context.tr('export.leaveHint') +
                          context.tr(_notificationsOff ? 'export.notifOff' : 'export.notifOn'),
                  textAlign: TextAlign.center,
                  style: tt.bodySmall,
                ),
                const SizedBox(height: 16),
                GoldOutlineButton(
                  onPressed: _cancelRequested ? null : _cancel,
                  icon: Icons.close_rounded,
                  label: context.tr('common.cancel'),
                ),
              ],
            ),
          ),
        if (s.phase == ExportPhase.done)
          GlassCard(
            highlight: true,
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
            child: Column(
              children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AyahColors.goldVertical),
                  child: const Icon(Icons.check_rounded, size: 44, color: AyahColors.ink),
                ),
                const SizedBox(height: 14),
                Text(s.label, textAlign: TextAlign.center, style: tt.titleLarge),
                const SizedBox(height: 6),
                Text(
                    '${s.width}×${s.height} • ${s.fileSizeBytes != null ? formatBytes(s.fileSizeBytes!) : ''}'
                    '${context.tr('export.finishedIn', {'s': ((s.elapsedMs ?? 0) / 1000).round()})}',
                    textAlign: TextAlign.center,
                    style: tt.bodySmall),
                Text(s.savedToGallery ? context.tr('export.inGallery') : context.tr('export.notInGallery'),
                    style: tt.bodySmall?.copyWith(color: p.accentText)),
                const SizedBox(height: 18),
                GoldButton(
                  onPressed: () => _call(VideoExporter.share, context.tr('export.shareFail')),
                  icon: Icons.share_rounded,
                  label: context.tr('export.share'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GoldOutlineButton(
                        onPressed: () => _call(VideoExporter.open, context.tr('export.noOpener')),
                        icon: Icons.play_circle_outline_rounded,
                        label: context.tr('export.open'),
                      ),
                    ),
                    if (!s.savedToGallery) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: GoldOutlineButton(
                          onPressed: () => _call(() async {
                            await VideoExporter.requestStoragePermission();
                            await VideoExporter.saveToGallery();
                          }, context.tr('export.notSaved')),
                          icon: Icons.save_alt_rounded,
                          label: context.tr('export.saveToGallery'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        if (s.phase != ExportPhase.idle && !s.phase.isRunning) ...[
          const SizedBox(height: 14),
          Center(
            child: TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _report()));
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(context.tr('export.reportCopied'))));
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(context.tr('export.copyReport')),
            ),
          ),
        ],
      ],
    );
  }
}
