// يوم 13 (طلب أنس 2026-12-11): التحكم بمسارَي الفيديو والصوت من الخط الزمني
// نفسه، بالسحب، كما تُسحب الآية.
//
// النموذج (غير مدمِّر: الملف الأصلي لا يتغيّر، نخزّن الحدود فقط):
// - **مسار الفيديو** = مقطع واحد [in, out] من الفيديو الأصلي. هو نفسه
//   `VideoTools.trimStart/trimEnd` (يوم 11)، فأداة "القص" ومقابض الخط الزمني
//   تعدّلان المصدر نفسه، والتصدير يقرأه من مكان واحد.
// - **مسار صوت المقطع الأصلي** و**مسار صوت التلاوة المنفصل**: كلٌّ منهما قائمة
//   **أجزاء محفوظة** (نطاقات زمنية على خط الفيديو الأصلي). الافتراضي جزء واحد
//   يغطي الفيديو كله. سحب مقبض جزء = قص طرفه، "تقسيم" عند المؤشر = جزآن،
//   "حذف" جزء = صمت في وقته. خارج الأجزاء لا يُسمع هذا المسار في المعاينة ولا
//   في التصدير. السحب للخلف يعيد ما قُصّ.
// - مدة الناتج = مدة مسار الفيديو بعد القص؛ حذف جزء من الصوت لا يغيّر المدة.
//
// جزء صافٍ بلا Flutter، مختبر في test/editor/media_tracks_test.dart.
import 'dart:math' as math;

/// نطاق زمني (بداية، نهاية) بالثواني.
typedef TimeRange = (double, double);

/// أقصر جزء صوت مسموح (ثوانٍ)، كأقصر آية (`minSegmentSeconds`).
const double kMinTrackPiece = 0.3;

/// مسار من مسارات الخط الزمني يمكن تحديده.
enum MediaTrack { video, originalAudio, recitation }

double _r3(double v) => (v * 1000).round() / 1000;

/// أجزاء مضبوطة: داخل [0, duration]، مرتبة، بلا تداخل (المتداخل يُدمج)، والأقصر
/// من 1ms يُحذف. `null` = المسار كله.
List<TimeRange> normalizePieces(List<TimeRange>? pieces, double duration) {
  if (duration <= 0) return const [];
  if (pieces == null) return [(0, duration)];
  final sorted = [
    for (final (a, b) in pieces)
      (a.clamp(0.0, duration).toDouble(), b.clamp(0.0, duration).toDouble())
  ]
    ..removeWhere((p) => p.$2 - p.$1 < 0.001)
    ..sort((x, y) => x.$1.compareTo(y.$1));
  final out = <TimeRange>[];
  for (final p in sorted) {
    if (out.isNotEmpty && p.$1 <= out.last.$2 + 1e-9) {
      out[out.length - 1] = (out.last.$1, math.max(out.last.$2, p.$2));
    } else {
      out.add(p);
    }
  }
  return out;
}

/// هل الأجزاء تغطي [a, b] كاملًا (فلا حاجة لمعالجة صوت إضافية)؟
bool coversRange(List<TimeRange> pieces, double a, double b) {
  var at = a;
  for (final (s, e) in pieces) {
    if (s > at + 1e-3) return false;
    if (e >= at) at = e;
    if (at >= b - 1e-3) return true;
  }
  return at >= b - 1e-3;
}

/// هل [t] داخل جزء محفوظ؟
bool keepsAt(List<TimeRange> pieces, double t) {
  for (final (s, e) in pieces) {
    if (t >= s && t < e) return true;
    if (s > t) break;
  }
  return false;
}

/// رقم الجزء الذي يحوي [t]، أو null.
int? pieceAt(List<TimeRange> pieces, double t) {
  for (var i = 0; i < pieces.length; i++) {
    if (t >= pieces[i].$1 && t < pieces[i].$2) return i;
  }
  return null;
}

/// تقسيم الجزء الذي يحوي [t] إلى جزأين عند [t]. يرفض (null) إن لم يكن [t] داخل
/// جزء، أو إن كان أحد الجزأين أقصر من [kMinTrackPiece].
List<TimeRange>? splitPieceAt(List<TimeRange> pieces, double t) {
  final i = pieceAt(pieces, t);
  if (i == null) return null;
  final (s, e) = pieces[i];
  if (t - s < kMinTrackPiece || e - t < kMinTrackPiece) return null;
  return [...pieces]..replaceRange(i, i + 1, [(s, _r3(t)), (_r3(t), e)]);
}

/// حذف الجزء [i] (يصبح وقته صامتًا في هذا المسار).
List<TimeRange> deletePiece(List<TimeRange> pieces, int i) =>
    [...pieces]..removeAt(i);

/// سحب طرف الجزء [i] إلى [to]: لا يتخطى الجار ولا [0, duration]، ولا يقل طوله
/// عن [kMinTrackPiece]. السحب للخارج يعيد ما قُصّ (غير مدمِّر).
List<TimeRange> dragPieceEdge(
    List<TimeRange> pieces, int i, bool isStart, double to, double duration) {
  final (s, e) = pieces[i];
  final lo = i > 0 ? pieces[i - 1].$2 : 0.0;
  final hi = i + 1 < pieces.length ? pieces[i + 1].$1 : duration;
  final minLen = math.min(kMinTrackPiece, e - s);
  final out = [...pieces];
  if (isStart) {
    out[i] = (_r3(to.clamp(lo, e - minLen).toDouble()), e);
  } else {
    out[i] = (s, _r3(to.clamp(s + minLen, hi).toDouble()));
  }
  return out;
}

/// الأجزاء على خط الناتج بعد قص الفيديو [trimStart, trimEnd]: إزاحة وقص عند
/// الحدّين، والفارغ يُحذف.
List<TimeRange> piecesOnOutput(List<TimeRange> pieces, double trimStart, double trimEnd) {
  final d = trimEnd - trimStart;
  final out = <TimeRange>[];
  for (final (s, e) in pieces) {
    final a = math.max(0.0, s - trimStart), b = math.min(d, e - trimStart);
    if (b - a > 0.001) out.add((a, b));
  }
  return out;
}

/// قراءة الأجزاء من JSON (`[[a, b], ...]`)؛ أي شكل غير صالح = null (المسار كله).
List<TimeRange>? piecesFromJson(Object? j) {
  if (j is! List) return null;
  final out = <TimeRange>[];
  for (final p in j) {
    if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
      out.add(((p[0] as num).toDouble(), (p[1] as num).toDouble()));
    }
  }
  return out;
}

List<List<double>> piecesToJson(List<TimeRange> pieces) => [
      for (final (a, b) in pieces) [_r3(a), _r3(b)]
    ];

bool samePieces(List<TimeRange>? a, List<TimeRange>? b) {
  if (a == null || b == null) return a == b;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if ((a[i].$1 - b[i].$1).abs() > 1e-6 || (a[i].$2 - b[i].$2).abs() > 1e-6) return false;
  }
  return true;
}
