// "عن صانع التطبيق" (طلب أنس 2026-11-29): بطاقة بالإعدادات تفتح صفحة تعريفية
// فيها بياناته وطرق التواصل. كل النصوص من جدول اللغات.
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../platform/text_share.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';

const int kDeveloperAge = 18;
const String kDeveloperPhone = '0771173631';
const String kDeveloperWhatsAppUrl = 'https://wa.me/962771173631';
const String kDeveloperInstagram = 'a_n_a1s';
const String kDeveloperInstagramUrl = 'https://www.instagram.com/a_n_a1s/';

/// البطاقة المميزة في الإعدادات.
class AboutDeveloperCard extends StatelessWidget {
  const AboutDeveloperCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: const ValueKey('settings-about'),
      highlight: true,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      onTap: () => Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 750),
        reverseTransitionDuration: const Duration(milliseconds: 480),
        pageBuilder: (_, __, ___) => const AboutDeveloperScreen(),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      )),
      child: Row(
        children: [
          const _Avatar(size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('about.title'),
                    style: TextStyle(
                        fontFamily: kUiFont,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                const SizedBox(height: 2),
                Text(context.tr('about.sub'),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
        ],
      ),
    );
  }
}

class AboutDeveloperScreen extends StatelessWidget {
  const AboutDeveloperScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('about.openFail');
    if (!await TextShare.openUrl(url)) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: AyahBackground(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              StaggerReveal(index: 0, child: const Center(child: _Avatar(size: 112))),
              const SizedBox(height: 16),
              StaggerReveal(index: 1, child: Text(context.tr('about.name'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: kUiFont,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: p.text))),
              const SizedBox(height: 4),
              StaggerReveal(index: 2, child: Text(context.tr('about.role'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.accentText))),
              const SizedBox(height: 24),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    StaggerReveal(index: 3, child: _InfoRow(Icons.cake_rounded, context.tr('about.ageLabel'),
                        context.tr('about.age', {'n': kDeveloperAge}))),
                    const Divider(height: 1),
                    StaggerReveal(index: 4, child: _InfoRow(Icons.school_rounded, context.tr('about.universityLabel'),
                        context.tr('about.university'))),
                    const Divider(height: 1),
                    StaggerReveal(index: 5, child: _InfoRow(Icons.auto_awesome_rounded, context.tr('about.majorLabel'),
                        context.tr('about.major'))),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              StaggerReveal(index: 6, child: SectionTitle(context.tr('about.contact'))),
              const SizedBox(height: 12),
              StaggerReveal(index: 7, child: _ContactCard(
                key: const ValueKey('about-whatsapp'),
                icon: Icons.chat_rounded,
                colors: const [Color(0xFF25D366), Color(0xFF128C7E)],
                label: context.tr('about.whatsapp'),
                value: kDeveloperPhone,
                onTap: () => _open(context, kDeveloperWhatsAppUrl),
              )),
              const SizedBox(height: 12),
              StaggerReveal(index: 8, child: _ContactCard(
                key: const ValueKey('about-instagram'),
                icon: Icons.camera_alt_rounded,
                colors: const [Color(0xFF833AB4), Color(0xFFE1306C), Color(0xFFF77737)],
                label: context.tr('about.instagram'),
                value: kDeveloperInstagram,
                onTap: () => _open(context, kDeveloperInstagramUrl),
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final double size;
  const _Avatar({required this.size});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AyahColors.goldVertical,
          boxShadow: [
            BoxShadow(color: AyahColors.gold.withValues(alpha: 0.45), blurRadius: size * 0.25),
          ],
        ),
        child: Icon(Icons.person_rounded, size: size * 0.56, color: AyahColors.ink),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: p.accentText, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(
                        fontFamily: kUiFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final String label;
  final String value;
  final VoidCallback onTap;
  const _ContactCard({
    super.key,
    required this.icon,
    required this.colors,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: LinearGradient(
                  begin: Alignment.topRight, end: Alignment.bottomLeft, colors: colors),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontFamily: kUiFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                // الرقم واسم الحساب من اليسار إلى اليمين دائمًا.
                Text(value,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.open_in_new_rounded, color: p.accentText, size: 22),
        ],
      ),
    );
  }
}
