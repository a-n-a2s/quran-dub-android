// مخزن الختمات بالتطبيق: قائمة قابلة للمراقبة (ValueNotifier) محفوظة بملف JSON محلي،
// وتزامن التنبيه اليومي مع النظام عند كل تغيير.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/strings.dart';
import '../platform/khatma_reminders.dart';
import 'khatma.dart';
import 'khatma_plan.dart';

class KhatmaRepository {
  KhatmaRepository._();
  static final KhatmaRepository instance = KhatmaRepository._();

  final ValueNotifier<KhatmaList> list = ValueNotifier(KhatmaList.empty);
  KhatmaStore? _store;
  Future<void>? _loaded;

  @visibleForTesting
  set storeForTest(KhatmaStore s) {
    _store = s;
    _loaded = null;
    list.value = KhatmaList.empty;
  }

  /// يُلغي مزامنة التنبيهات (بالاختبارات).
  @visibleForTesting
  bool syncRemindersEnabled = true;

  Future<KhatmaStore> _getStore() async {
    final s = _store;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _store = KhatmaStore(File('${dir.path}/khatmas.json'));
  }

  Future<void> load() => _loaded ??= () async {
        try {
          list.value = await (await _getStore()).load();
        } catch (_) {
          return; // تعذّر الوصول للتخزين: تبقى القائمة فارغة.
        }
        for (final k in list.value.items) {
          await syncReminder(k);
        }
      }();

  Future<void> _save() async {
    try {
      await (await _getStore()).save(list.value);
    } catch (_) {}
  }

  /// يضبط تنبيه الختمة بالنظام (أو يلغيه) بحسب حالتها.
  Future<void> syncReminder(Khatma k, {DateTime? now}) async {
    if (!syncRemindersEnabled) return;
    final today = dateOnly(now ?? DateTime.now());
    final m = k.reminderMinutes;
    if (m == null || k.finished || k.end.isBefore(today)) {
      await KhatmaReminders.cancel(k.notificationId);
      return;
    }
    await KhatmaReminders.schedule(
      id: k.notificationId,
      minutes: m,
      lastDay: k.end,
      title: k.name,
      body: trNow('khatma.reminderBody'),
      channelName: trNow('khatma.reminderChannel'),
    );
  }

  /// ينشئ ختمة جديدة ويحفظها.
  Future<Khatma> create({
    required String name,
    required DateTime start,
    required KhatmaPlan plan,
    required KhatmaSplit split,
    int? reminderMinutes,
    DateTime? now,
  }) async {
    await load();
    final t = now ?? DateTime.now();
    final k = Khatma(
      id: '${t.millisecondsSinceEpoch}',
      name: name,
      start: dateOnly(start),
      plan: plan,
      split: split,
      reminderMinutes: reminderMinutes,
      createdAt: t,
    );
    list.value = list.value.upsert(k);
    await _save();
    await syncReminder(k, now: t);
    return k;
  }

  Future<void> update(Khatma k) async {
    list.value = list.value.upsert(k);
    await _save();
    await syncReminder(k);
  }

  Future<void> toggleDay(String id, int day) async {
    final k = list.value.byId(id);
    if (k == null) return;
    await update(k.toggleDay(day));
  }

  Future<void> delete(String id) async {
    final k = list.value.byId(id);
    list.value = list.value.remove(id);
    await _save();
    if (k != null && syncRemindersEnabled) await KhatmaReminders.cancel(k.notificationId);
  }
}
