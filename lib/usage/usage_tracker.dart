// تتبّع وقت الاستخدام: كل شاشة خاصية تفتح جلسة بدخولها وتغلقها بخروجها أو عند
// ذهاب التطبيق للخلفية. يُحفظ كل شيء محليًا (usage.json).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'usage_data.dart';

class UsageTracker {
  UsageTracker._();
  static final UsageTracker instance = UsageTracker._();

  UsageData data = UsageData();

  /// يزيد عند كل تغيير ليعيد الواجهة رسم الإحصائيات.
  final ValueNotifier<int> changes = ValueNotifier(0);

  bool enabled = true;
  DateTime Function() clock = DateTime.now;
  UsageStore? _store;
  Future<void>? _loaded;
  Future<void> _saving = Future.value();
  final Map<Object, ({String feature, DateTime start})> _open = {};

  /// أطول جلسة تُحتسب دفعة واحدة (حماية من شاشة تُركت مفتوحة).
  static const int maxSessionSecs = 4 * 3600;

  @visibleForTesting
  set storeForTest(UsageStore s) {
    _store = s;
    _loaded = null;
    data = UsageData();
    _open.clear();
  }

  Future<UsageStore> _getStore() async {
    final s = _store;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _store = UsageStore(File('${dir.path}/usage.json'));
  }

  Future<void> load() => _loaded ??= () async {
        try {
          final loaded = await (await _getStore()).load();
          // ما سُجّل قبل اكتمال التحميل يُدمج فوق المحمَّل.
          for (final e in data.days.entries) {
            final t = loaded.days.putIfAbsent(e.key, UsageDay.new);
            e.value.secs.forEach((k, v) => t.secs[k] = (t.secs[k] ?? 0) + v);
            t.pages.addAll(e.value.pages);
            e.value.counts.forEach((k, v) => t.counts[k] = (t.counts[k] ?? 0) + v);
          }
          data = loaded;
          changes.value++;
        } catch (_) {}
      }();

  void _save() {
    _saving = _saving.then((_) async {
      try {
        await (await _getStore()).save(data);
      } catch (_) {}
    });
  }

  void start(Object token, String feature) {
    if (!enabled) return;
    load();
    _open[token] = (feature: feature, start: clock());
  }

  void stop(Object token) {
    final s = _open.remove(token);
    if (s == null || !enabled) return;
    final now = clock();
    final secs = now.difference(s.start).inSeconds.clamp(0, maxSessionSecs);
    if (secs <= 0) return;
    data.addSeconds(s.feature, secs, now);
    changes.value++;
    _save();
  }

  void pageRead(int page) {
    if (!enabled) return;
    if (data.addPage(page, clock())) {
      changes.value++;
      _save();
    }
  }

  void addCount(String key, int n) {
    if (!enabled) return;
    data.addCount(key, n, clock());
    changes.value++;
    _save();
  }

  /// الثواني الجارية بجلسات مفتوحة الآن (لتحديث لحظي بالإحصائيات).
  int openSeconds(String feature) {
    final now = clock();
    var n = 0;
    for (final s in _open.values) {
      if (s.feature == feature) n += now.difference(s.start).inSeconds.clamp(0, maxSessionSecs);
    }
    return n;
  }
}

/// يضاف لـ State شاشة الخاصية: يفتح الجلسة بالدخول ويغلقها بالخروج وبذهاب التطبيق للخلفية.
mixin UsageTracking<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  String get usageFeature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    UsageTracker.instance.start(this, usageFeature);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      UsageTracker.instance.start(this, usageFeature);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      UsageTracker.instance.stop(this);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    UsageTracker.instance.stop(this);
    super.dispose();
  }
}

/// لشاشات بلا State خاص بها: يلفّها بجلسة.
class UsageScope extends StatefulWidget {
  final String feature;
  final Widget child;
  const UsageScope({super.key, required this.feature, required this.child});

  @override
  State<UsageScope> createState() => _UsageScopeState();
}

class _UsageScopeState extends State<UsageScope> with WidgetsBindingObserver, UsageTracking<UsageScope> {
  @override
  String get usageFeature => widget.feature;

  @override
  Widget build(BuildContext context) => widget.child;
}
