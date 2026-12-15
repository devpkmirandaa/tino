import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../data/settings_preferences.dart';
import 'settings_rows.dart';

/// Ajustes (design/telas/Ajustes.dc.html): fora das abas, abre pela
/// engrenagem do Comprar e volta para ele. Só aparece o que já funciona:
/// Sons, Lembretes, Ajudar a Florence, Termos e Apoiar entram quando
/// existirem. O aviso de 90% veio da folha Orçamento.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autoAdd = ref.watch(autoAddProvider).value ?? true;
    final vibration = ref.watch(vibrationProvider).value ?? true;
    final nearAlert = ref.watch(nearBudgetAlertProvider).value ?? true;
    final appearance = ref.watch(appearanceProvider).value ?? Appearance.system;
    return SettingsScaffold(
      title: 'Ajustes',
      back: '/',
      children: [
        const SizedBox(height: TinoSpace.s20),
        const SettingsSectionTitle('Na compra'),
        const SizedBox(height: TinoSpace.s12),
        SettingsBlock(
          children: [
            SettingsSwitchRow(
              key: const ValueKey('settings-auto-add'),
              title: 'Adicionar direto',
              detail: 'O item lido entra no carrinho sem confirmar.',
              value: autoAdd,
              onChanged: ref.read(autoAddProvider.notifier).set,
            ),
            SettingsSwitchRow(
              key: const ValueKey('settings-vibrate'),
              title: 'Vibração',
              value: vibration,
              onChanged: ref.read(vibrationProvider.notifier).set,
            ),
            SettingsSwitchRow(
              key: const ValueKey('settings-near-alert'),
              title: 'Avisar perto do limite',
              detail: 'Ao chegar a 90% do orçamento.',
              value: nearAlert,
              onChanged: ref.read(nearBudgetAlertProvider.notifier).set,
            ),
          ],
        ),
        const SizedBox(height: TinoSpace.s20),
        const SettingsSectionTitle('Aparência'),
        const SizedBox(height: TinoSpace.s12),
        TinoSegmented<Appearance>(
          key: const ValueKey('settings-appearance'),
          segments: const [
            (value: Appearance.system, label: 'Automático'),
            (value: Appearance.light, label: 'Claro'),
            (value: Appearance.dark, label: 'Escuro'),
          ],
          selected: appearance,
          onChanged: ref.read(appearanceProvider.notifier).set,
        ),
        const SizedBox(height: TinoSpace.s24),
        SettingsBlock(
          children: [
            SettingsLinkRow(
              key: const ValueKey('settings-about'),
              title: 'Sobre o Tino',
              onPressed: () => context.push('/ajustes/sobre'),
            ),
            SettingsLinkRow(
              title: 'Rever apresentação',
              onPressed: () => context.push('/apresentacao?rever=true'),
            ),
          ],
        ),
      ],
    );
  }
}
