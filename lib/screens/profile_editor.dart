// تعديل الاسم والعمر من الإعدادات (يوم 11). نفس حقل الاسم ومسطرة العمر تبع
// شاشة التسجيل، بلوحة سفلية.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../profile/user_profile.dart';
import '../ui/app_settings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import 'onboarding_screen.dart';

Future<void> showProfileEditor(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: const ProfileEditorPanel(),
      ),
    ),
  );
}

class ProfileEditorPanel extends StatefulWidget {
  const ProfileEditorPanel({super.key});

  @override
  State<ProfileEditorPanel> createState() => _ProfileEditorPanelState();
}

class _ProfileEditorPanelState extends State<ProfileEditorPanel> {
  late final UserProfile? _old = AppSettings.profile.value;
  late final _name = TextEditingController(text: _old?.name ?? '');
  late int _age = _old?.age ?? kDefaultAge;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final err = validateName(_name.text);
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = err);
      return;
    }
    final old = _old;
    final p = old == null
        ? UserProfile.create(name: _name.text, age: _age)
        : old.copyWith(name: _name.text, age: _age);
    await AppSettings.saveProfile(p);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ملفك الشخصي',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 4),
            Text('يبقى على جهازك فقط',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
            const SizedBox(height: 18),
            NameField(
              controller: _name,
              error: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 14),
            AgeInput(age: _age, onChanged: (v) => setState(() => _age = v)),
            const SizedBox(height: 18),
            GoldButton(label: 'حفظ', icon: Icons.check_rounded, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
