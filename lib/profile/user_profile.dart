// ملف المستخدم المحلي (يوم 11، طلب أنس): الاسم والعمر بس، بينسألوا مرة وحدة
// بأول فتح (شاشة الترحيب والتسجيل) وبيتعدّلوا من الإعدادات.
//
// **الخصوصية**: البيانات بتضل على الجوال بس (ملف JSON بمجلد التطبيق)، وما
// بتنبعت لأي مكان. جمع العمر بيأثّر على سياسات جوجل بلاي (تحت 13 = Families
// Policy) → لازم ينذكر بصفحة الخصوصية يوم 19 وبـ Play Console يوم 25.
//
// يوم 15 (Firebase Auth): الشكل جاهز ينربط بالحساب ([toJson] فيه `id` محلي و
// `accountId` فاضي)، بدون ما نغيّر الشاشات.
//
// جزء صافي (dart:io بس): بيشتغل بالاختبارات بدون Flutter.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import '../l10n/strings.dart';

/// حدود العمر المقبول (قرار يوم 11: 5–100).
const int kMinAge = 5;
const int kMaxAge = 100;

/// العمر الافتراضي اللي بتبلّش عليه المسطرة.
const int kDefaultAge = 25;

/// أقصى طول للاسم (حروف).
const int kMaxNameLength = 40;

class UserProfile {
  /// معرّف محلي ثابت (للربط بالحساب يوم 15).
  final String id;
  final String name;
  final int age;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// معرّف الحساب بعد تسجيل الدخول (يوم 15). فاضي هلأ.
  final String? accountId;

  const UserProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.createdAt,
    required this.updatedAt,
    this.accountId,
  });

  factory UserProfile.create({required String name, required int age, DateTime? now}) {
    final t = now ?? DateTime.now();
    final r = math.Random();
    final id = '${t.microsecondsSinceEpoch.toRadixString(36)}${r.nextInt(1 << 30).toRadixString(36)}';
    return UserProfile(
      id: id,
      name: cleanName(name),
      age: age,
      createdAt: t,
      updatedAt: t,
    );
  }

  /// أقل من 13 سنة (سياسة العائلات بجوجل بلاي). للمعلومة بس، ما بتنبعت.
  bool get isChild => age < 13;

  UserProfile copyWith({String? name, int? age, String? accountId, DateTime? now}) => UserProfile(
        id: id,
        name: name == null ? this.name : cleanName(name),
        age: age ?? this.age,
        createdAt: createdAt,
        updatedAt: now ?? DateTime.now(),
        accountId: accountId ?? this.accountId,
      );

  Map<String, Object?> toJson() => {
        'v': 1,
        'id': id,
        'name': name,
        'age': age,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        if (accountId != null) 'account_id': accountId,
      };

  /// بيرجع null لو البيانات ناقصة أو غلط (بدل ما ينهار).
  static UserProfile? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = j['name'];
    final age = j['age'];
    final id = j['id'];
    if (name is! String || age is! int || id is! String) return null;
    if (validateName(name) != null || validateAge(age) != null) return null;
    DateTime parse(Object? v) =>
        (v is String ? DateTime.tryParse(v) : null) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return UserProfile(
      id: id,
      name: cleanName(name),
      age: age,
      createdAt: parse(j['created_at']),
      updatedAt: parse(j['updated_at']),
      accountId: j['account_id'] is String ? j['account_id'] as String : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.id == id &&
      other.name == name &&
      other.age == age &&
      other.accountId == accountId;

  @override
  int get hashCode => Object.hash(id, name, age, accountId);
}

/// تنظيف الاسم: مسافات زيادة، علامات اتجاه، وقص للطول الأقصى.
String cleanName(String raw) {
  var s = raw.replaceAll(RegExp('[‎‏‪-‮⁦-⁩]'), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.runes.length > kMaxNameLength) {
    s = String.fromCharCodes(s.runes.take(kMaxNameLength)).trim();
  }
  return s;
}

/// null = الاسم مقبول، وإلا رسالة الخطأ بالعربي.
String? validateName(String raw) {
  final s = cleanName(raw);
  if (s.isEmpty) return trNow('profile.nameEmpty');
  if (!RegExp(r'[\p{L}]', unicode: true).hasMatch(s)) return trNow('profile.nameLetters');
  return null;
}

/// null = العمر مقبول، وإلا رسالة الخطأ.
String? validateAge(int? age) {
  if (age == null) return trNow('profile.ageEmpty');
  if (age < kMinAge || age > kMaxAge) {
    return trNow('profile.ageRange', {'a': '$kMinAge', 'b': '$kMaxAge'});
  }
  return null;
}

/// قراءة رقم العمر من نص المستخدم (أرقام عربية-هندية أو فارسية أو لاتينية).
/// بيرجع null لو مش رقم صحيح.
int? parseAgeInput(String raw) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else {
      b.write(ch);
    }
  }
  final s = b.toString();
  if (!RegExp(r'^\d{1,3}$').hasMatch(s)) return null;
  return int.parse(s);
}

/// تخزين الملف: JSON واحد بكتابة آمنة (ملف مؤقت ثم rename). ملف تالف أو
/// مفقود = ما في ملف (بترجع شاشة التسجيل بدون انهيار).
class UserProfileStore {
  final File file;
  UserProfileStore(this.file);

  Future<UserProfile?> load() async {
    try {
      if (!await file.exists()) return null;
      return UserProfile.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(UserProfile p) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(p.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  Future<void> clear() async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
