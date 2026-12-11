// اختبار وحدة لتنظيف كود الدخول (lib/access/auto_access.dart). لا يختبر
// redeemAccessCode نفسها لأنها تتصل بخادم خارجي حقيقي (Cloudflare Worker).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/access/auto_access.dart';

void main() {
  group('normalizeAccessCode', () {
    test('يحذف المسافات والشرطات ويحوّل لحروف كابيتال', () {
      expect(normalizeAccessCode('ayah-2026-a1b2'), 'AYAH2026A1B2');
      expect(normalizeAccessCode('  AYAH 2026  '), 'AYAH2026');
      expect(normalizeAccessCode('Ayah-2026-A1B2'), 'AYAH2026A1B2');
    });

    test('إدخال فاضي يرجع فاضي', () {
      expect(normalizeAccessCode(''), '');
      expect(normalizeAccessCode('   '), '');
      expect(normalizeAccessCode('---'), '');
    });

    test('يحذف أي رمز غير حرف/رقم إنجليزي', () {
      expect(normalizeAccessCode('a!b@c#1\$2%3'), 'ABC123');
    });
  });
}
