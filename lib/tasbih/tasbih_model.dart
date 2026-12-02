// المسبحة الإلكترونية (طلب أنس 2026-12-02): نموذج العدّ بمراحل ودورات، بلا Flutter.
// الأذكار بحسب السنة: بعد الصلاة (٣٣+٣٣+٣٣ ثم تمام المئة)، قبل النوم (٣٣+٣٣+٣٤)، ومئة لكل
// من التسبيح والتهليل والاستغفار والحوقلة، وعشر للصلاة على النبي ﷺ، وعدّاد حر.
import 'dart:convert';
import 'dart:io';

enum TasbihShape {
  circle,
  square,
  rect;

  static TasbihShape parse(Object? v) =>
      TasbihShape.values.firstWhere((s) => s.name == v, orElse: () => TasbihShape.circle);
}

/// مرحلة بذكر (مفتاح نصه بجدول اللغات `tasbih.d.<dhikr>`) وعدد مستهدف.
class TasbihStage {
  final String dhikr;
  final int target;
  const TasbihStage(this.dhikr, this.target);
}

class TasbihPreset {
  final String id;
  final List<TasbihStage> stages;

  /// تخريج الحديث بالعربية وباللاتينية (فارغ للعدّاد الحر).
  final String refAr;
  final String refEn;
  const TasbihPreset(this.id, this.stages, {this.refAr = '', this.refEn = ''});

  bool get isFree => id == 'free';
  int get total => stages.fold(0, (a, s) => a + s.target);
}

const String kDefaultPreset = 'afterPrayer';

const List<TasbihPreset> kTasbihPresets = [
  TasbihPreset(
    'afterPrayer',
    [TasbihStage('subhanallah', 33), TasbihStage('alhamdulillah', 33), TasbihStage('allahuakbar', 33), TasbihStage('tahlil', 1)],
    refAr: 'مسلم 597',
    refEn: 'Muslim 597',
  ),
  TasbihPreset(
    'beforeSleep',
    [TasbihStage('subhanallah', 33), TasbihStage('alhamdulillah', 33), TasbihStage('allahuakbar', 34)],
    refAr: 'البخاري 3113، مسلم 2727',
    refEn: 'al-Bukhari 3113, Muslim 2727',
  ),
  TasbihPreset('subhan33', [TasbihStage('subhanallah', 33)], refAr: 'مسلم 597', refEn: 'Muslim 597'),
  TasbihPreset('tahmid33', [TasbihStage('alhamdulillah', 33)], refAr: 'مسلم 597', refEn: 'Muslim 597'),
  TasbihPreset('takbir33', [TasbihStage('allahuakbar', 33)], refAr: 'مسلم 597', refEn: 'Muslim 597'),
  TasbihPreset('subhanBihamdih100', [TasbihStage('subhanBihamdih', 100)],
      refAr: 'البخاري 6405، مسلم 2691', refEn: 'al-Bukhari 6405, Muslim 2691'),
  TasbihPreset('tahlil100', [TasbihStage('tahlil', 100)],
      refAr: 'البخاري 3293، مسلم 2691', refEn: 'al-Bukhari 3293, Muslim 2691'),
  TasbihPreset('istighfar100', [TasbihStage('istighfar', 100)], refAr: 'مسلم 2702', refEn: 'Muslim 2702'),
  TasbihPreset('hawqala100', [TasbihStage('hawqala', 100)],
      refAr: 'البخاري 4205، مسلم 2704', refEn: 'al-Bukhari 4205, Muslim 2704'),
  TasbihPreset('khafifatan100', [TasbihStage('subhanAzim', 100)],
      refAr: 'البخاري 6406، مسلم 2694', refEn: 'al-Bukhari 6406, Muslim 2694'),
  TasbihPreset('salawat10', [TasbihStage('salawat', 10)], refAr: 'مسلم 408', refEn: 'Muslim 408'),
  TasbihPreset('free', [TasbihStage('free', 33)]),
];

TasbihPreset presetOf(String id) =>
    kTasbihPresets.firstWhere((p) => p.id == id, orElse: () => kTasbihPresets.first);

/// أقصى عدد مستهدف مسموح للعدّاد الحر.
const int kMaxCustomTarget = 9999;

enum TapOutcome { none, stageDone, roundDone }

class TasbihState {
  final String presetId;
  final int stage;
  final int count;
  final int customTarget;
  final Map<String, int> rounds;
  final Map<String, int> totals;
  final TasbihShape shape;
  final bool volumeKeys;

  const TasbihState({
    this.presetId = kDefaultPreset,
    this.stage = 0,
    this.count = 0,
    this.customTarget = 33,
    this.rounds = const {},
    this.totals = const {},
    this.shape = TasbihShape.circle,
    this.volumeKeys = false,
  });

  TasbihPreset get preset => presetOf(presetId);

  TasbihStage get currentStage => preset.stages[stage.clamp(0, preset.stages.length - 1)];

  /// العدد المستهدف بالمرحلة الحالية.
  int get target => preset.isFree ? customTarget : currentStage.target;

  int get roundsDone => rounds[presetId] ?? 0;

  int get total => totals.values.fold(0, (a, b) => a + b);

  /// عدد النقاط المرسومة (حتى ١٠٠) وكم منها مضيء.
  int get dotCount => target > 100 ? 100 : target;
  int get litDots => target > 100 ? (count * 100 ~/ target) : count;

  TasbihState copyWith({
    String? presetId,
    int? stage,
    int? count,
    int? customTarget,
    Map<String, int>? rounds,
    Map<String, int>? totals,
    TasbihShape? shape,
    bool? volumeKeys,
  }) =>
      TasbihState(
        presetId: presetId ?? this.presetId,
        stage: stage ?? this.stage,
        count: count ?? this.count,
        customTarget: customTarget ?? this.customTarget,
        rounds: rounds ?? this.rounds,
        totals: totals ?? this.totals,
        shape: shape ?? this.shape,
        volumeKeys: volumeKeys ?? this.volumeKeys,
      );

  Map<String, int> _bump(Map<String, int> m, int d) {
    final next = {...m};
    final v = (next[presetId] ?? 0) + d;
    if (v <= 0) {
      next.remove(presetId);
    } else {
      next[presetId] = v;
    }
    return next;
  }

  /// ضغطة عدّ واحدة.
  (TasbihState, TapOutcome) tap() {
    final c = count + 1;
    final totals2 = _bump(totals, 1);
    if (c < target) return (copyWith(count: c, totals: totals2), TapOutcome.none);
    if (stage + 1 < preset.stages.length) {
      return (copyWith(stage: stage + 1, count: 0, totals: totals2), TapOutcome.stageDone);
    }
    return (copyWith(stage: 0, count: 0, totals: totals2, rounds: _bump(rounds, 1)), TapOutcome.roundDone);
  }

  /// يتراجع عن ضغطة واحدة (عبر المراحل والدورات إن لزم).
  TasbihState undo() {
    if (count > 0) return copyWith(count: count - 1, totals: _bump(totals, -1));
    if (stage > 0) {
      final prev = preset.isFree ? customTarget : preset.stages[stage - 1].target;
      return copyWith(stage: stage - 1, count: prev - 1, totals: _bump(totals, -1));
    }
    if (roundsDone > 0) {
      final last = preset.stages.length - 1;
      final t = preset.isFree ? customTarget : preset.stages[last].target;
      return copyWith(stage: last, count: t - 1, totals: _bump(totals, -1), rounds: _bump(rounds, -1));
    }
    return this;
  }

  /// يعيد عدّ الدورة الحالية من الصفر (لا يمسّ الدورات والمجاميع).
  TasbihState resetCurrent() => copyWith(stage: 0, count: 0);

  TasbihState selectPreset(String id) =>
      id == presetId ? this : copyWith(presetId: presetOf(id).id, stage: 0, count: 0);

  TasbihState withTarget(int t) => copyWith(customTarget: t.clamp(1, kMaxCustomTarget), count: 0, stage: 0);

  Map<String, Object?> toJson() => {
        'v': 1,
        'preset': presetId,
        'stage': stage,
        'count': count,
        'custom': customTarget,
        'rounds': rounds,
        'totals': totals,
        'shape': shape.name,
        'volume': volumeKeys,
      };

  static Map<String, int> _ints(Object? o) {
    final out = <String, int>{};
    if (o is Map) {
      o.forEach((k, v) {
        if (k is String && v is int && v > 0) out[k] = v;
      });
    }
    return out;
  }

  static TasbihState fromJson(Object? j) {
    if (j is! Map) return const TasbihState();
    final preset = presetOf(j['preset'] is String ? j['preset'] as String : kDefaultPreset);
    final custom = (j['custom'] is int ? j['custom'] as int : 33).clamp(1, kMaxCustomTarget);
    var stage = j['stage'] is int ? j['stage'] as int : 0;
    if (stage < 0 || stage >= preset.stages.length) stage = 0;
    final target = preset.isFree ? custom : preset.stages[stage].target;
    var count = j['count'] is int ? j['count'] as int : 0;
    if (count < 0 || count >= target) count = 0;
    return TasbihState(
      presetId: preset.id,
      stage: stage,
      count: count,
      customTarget: custom,
      rounds: _ints(j['rounds']),
      totals: _ints(j['totals']),
      shape: TasbihShape.parse(j['shape']),
      volumeKeys: j['volume'] == true,
    );
  }
}

class TasbihStore {
  final File file;
  TasbihStore(this.file);

  Future<TasbihState> load() async {
    try {
      if (!await file.exists()) return const TasbihState();
      return TasbihState.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      return const TasbihState();
    }
  }

  Future<void> save(TasbihState s) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(s.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
