import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/profile/user_profile.dart';

void main() {
  test('validateName: فاضي ومسافات وبدون حروف مرفوض، والاسم العادي مقبول', () {
    expect(validateName(''), isNotNull);
    expect(validateName('    '), isNotNull);
    expect(validateName('١٢٣'), isNotNull);
    expect(validateName('أنس'), isNull);
    expect(validateName('  Anas  '), isNull);
  });

  test('cleanName: مسافات زيادة وعلامات اتجاه وقص الطول', () {
    expect(cleanName('  أنس   محمد ‏'), 'أنس محمد');
    expect(cleanName('ا' * 60).runes.length, kMaxNameLength);
  });

  test('validateAge: بين 5 و100 بس', () {
    expect(validateAge(null), isNotNull);
    expect(validateAge(4), isNotNull);
    expect(validateAge(101), isNotNull);
    expect(validateAge(5), isNull);
    expect(validateAge(100), isNull);
    expect(validateAge(kDefaultAge), isNull);
  });

  test('parseAgeInput: أرقام عربية-هندية وفارسية ولاتينية', () {
    expect(parseAgeInput('٢٧'), 27);
    expect(parseAgeInput('۳۵'), 35);
    expect(parseAgeInput(' 42 '), 42);
    expect(parseAgeInput('4a'), isNull);
    expect(parseAgeInput(''), isNull);
    expect(parseAgeInput('1234'), isNull);
  });

  test('JSON: ذهاب ورجوع، وبيانات غلط = null، وأقل من 13 = طفل', () {
    final p = UserProfile.create(name: ' أنس ', age: 12, now: DateTime(2026, 11, 28));
    expect(p.name, 'أنس');
    expect(p.isChild, isTrue);
    final back = UserProfile.fromJson(p.toJson());
    expect(back, p);
    expect(back!.createdAt, DateTime(2026, 11, 28));
    expect(UserProfile.fromJson({'id': 'x', 'name': '', 'age': 20}), isNull);
    expect(UserProfile.fromJson({'id': 'x', 'name': 'a', 'age': 300}), isNull);
    expect(UserProfile.fromJson('junk'), isNull);
    final edited = p.copyWith(name: 'أنس م', age: 30);
    expect(edited.id, p.id);
    expect(edited.age, 30);
    expect(edited.isChild, isFalse);
  });

  test('المخزن: حفظ وقراءة، ملف تالف = null، ومسح', () async {
    final dir = await Directory.systemTemp.createTemp('profile');
    addTearDown(() => dir.delete(recursive: true));
    final store = UserProfileStore(File('${dir.path}/sub/user_profile.json'));
    expect(await store.load(), isNull);
    final p = UserProfile.create(name: 'أنس', age: 27);
    await store.save(p);
    expect(await store.load(), p);
    await store.file.writeAsString('{not json');
    expect(await store.load(), isNull);
    await store.save(p);
    await store.clear();
    expect(await store.load(), isNull);
  });
}
