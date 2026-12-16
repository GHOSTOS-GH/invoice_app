// lib/screens/settings/appearance_page.dart
// Apparence : mode clair/sombre, accent personnalisé et variante sombre.

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/ui/amount_text.dart';
import '../../widgets/ui/app_card.dart';
import '../../widgets/ui/app_snack.dart';
import '../../widgets/ui/section_header.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  Future<void> _selectMode(BuildContext context, ThemeMode mode) async {
    await ThemeController.instance.setMode(mode);
    if (!context.mounted) return;
    AppSnack.neutral(
      context,
      'Thème : ${ThemeController.labelOf(mode)}',
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final controller = ThemeController.instance;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Apparence')),
      body: ValueListenableBuilder<ThemeMode>(
        valueListenable: controller,
        builder: (context, mode, _) {
          final accent = controller.accent;
          final darkVariant = controller.darkVariant;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              const SectionHeader(
                title: 'Thème de l\'application',
                subtitle: 'Le mode Système suit le réglage du téléphone.',
                icon: Icons.palette_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: RadioGroup<ThemeMode>(
                  groupValue: mode,
                  onChanged: (selected) {
                    if (selected == null) return;
                    _selectMode(context, selected);
                  },
                  child: Column(
                    children: [
                      for (final option in ThemeMode.values)
                        RadioListTile<ThemeMode>(
                          value: option,
                          activeColor: colors.primary,
                          title: Text(
                            ThemeController.labelOf(option),
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(color: colors.textStrong),
                          ),
                          subtitle: option == ThemeMode.system
                              ? Text(
                                  'Suit le mode clair / sombre du téléphone',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: colors.textMuted),
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(
                title: 'Couleur d\'accent',
                subtitle: 'Appliquée aux boutons, aux montants et aux héros.',
                icon: Icons.color_lens_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    for (final item in Accent.values)
                      _AccentDot(
                        accent: item,
                        selected: item == accent,
                        onTap: () => controller.setAccent(item),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(
                title: 'Variante sombre',
                icon: Icons.dark_mode_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  value: darkVariant == DarkVariant.deep,
                  activeTrackColor: colors.primary,
                  title: Text(
                    'Sombre profond',
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(color: colors.textStrong),
                  ),
                  subtitle: Text(
                    'Fonds plus noirs pour les écrans OLED',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: colors.textMuted),
                  ),
                  onChanged: (value) => controller.setDarkVariant(
                    value ? DarkVariant.deep : DarkVariant.normal,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(
                title: 'Aperçu',
                icon: Icons.visibility_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                variant: AppCardVariant.hero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chiffre d\'affaires du jour',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onPrimary.withValues(alpha: 0.86),
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AmountText(
                      125000,
                      size: AmountSize.hero,
                      color: colors.onPrimary,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Accent ${accent.label}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onPrimary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  final Accent accent;
  final bool selected;
  final VoidCallback onTap;

  const _AccentDot({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final brightness = Theme.of(context).brightness;
    final swatch = accent.swatch(brightness);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Accent ${accent.label}',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: swatch,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? colors.textStrong : colors.border,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: selected
              ? Icon(Icons.check, color: colors.onPrimary, size: 22)
              : null,
        ),
      ),
    );
  }
}
