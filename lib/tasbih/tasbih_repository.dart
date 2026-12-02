// حالة المسبحة المحفوظة محليًا (tasbih.json): قائمة قابلة للمراقبة، وكل ضغطة تُحسب
// بإحصائيات الاستخدام (عدّاد `tasbih`).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../usage/usage_tracker.dart';
import 'tasbih_model.dart';

class TasbihRepository {
  TasbihRepository._();
  static final TasbihRepository instance = TasbihRepository._();

  final ValueNotifier<TasbihState> state = ValueNotifier(const TasbihState());
  TasbihStore? _store;
  Future<void>? _loaded;
  Future<void> _saving = Future.value();

  @visibleForTesting
  set storeForTest(TasbihStore s) {
    _store = s;
    _loaded = null;
    state.value = const TasbihState();
  }

  Future<TasbihStore> _getStore() async {
    final s = _store;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _store = TasbihStore(File('${dir.path}/tasbih.json'));
  }

  Future<void> load() => _loaded ??= () async {
        try {
          state.value = await (await _getStore()).load();
        } catch (_) {}
      }();

  void _save() {
    _saving = _saving.then((_) async {
      try {
        await (await _getStore()).save(state.value);
      } catch (_) {}
    });
  }

  void _set(TasbihState s) {
    state.value = s;
    _save();
  }

  TapOutcome tap() {
    final (next, outcome) = state.value.tap();
    UsageTracker.instance.addCount('tasbih', 1);
    _set(next);
    return outcome;
  }

  void undo() => _set(state.value.undo());
  void resetCurrent() => _set(state.value.resetCurrent());
  void selectPreset(String id) => _set(state.value.selectPreset(id));
  void setTarget(int t) => _set(state.value.withTarget(t));
  void setShape(TasbihShape s) => _set(state.value.copyWith(shape: s));
  void setVolumeKeys(bool v) => _set(state.value.copyWith(volumeKeys: v));
}
