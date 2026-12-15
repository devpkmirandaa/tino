import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';

/// Tela de Ajustes e as que abrem dela (Ajustes, Sobre): voltar 48 e título
/// 28, rolando sobre o `canvas`.
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.back,
    required this.children,
  });

  /// Título da tela; vazio no Sobre, onde a marca faz o papel.
  final String title;

  /// Para onde o voltar leva quando não há tela atrás.
  final String back;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            TinoSpace.s16,
            TinoSpace.s8,
            TinoSpace.s16,
            TinoSpace.s24,
          ),
          children: [
            Row(
              children: [
                Transform.translate(
                  offset: const Offset(-TinoSpace.s12, 0),
                  child: TinoIconButton(
                    key: const ValueKey('settings-back'),
                    icon: TinoIcons.chevronLeft,
                    semanticLabel: 'Voltar',
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go(back),
                  ),
                ),
                if (title.isNotEmpty)
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TinoType.tituloTela.withColor(c.textPrimary),
                    ),
                  ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Rótulo de seção 13/600 `text-secondary`, a 4 da borda.
class SettingsSectionTitle extends StatelessWidget {
  const SettingsSectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: TinoSpace.s4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TinoType.secundario
            .withColor(context.tino.textSecondary)
            .weight(FontWeight.w600),
      ),
    ),
  );
}

/// Bloco `surface` de raio 24, linhas separadas por divisória a 16.
class SettingsBlock extends StatelessWidget {
  const SettingsBlock({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.card),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: TinoSpace.s16,
                  color: c.border,
                ),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Linha de 56: título 15/500, apoio 13/500 e o que vem à direita.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.detail,
    required this.trailing,
    required this.onPressed,
    required this.semantics,
  });
  final String title;
  final String? detail;
  final Widget trailing;
  final VoidCallback onPressed;
  final SemanticsProperties semantics;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Semantics.fromProperties(
      properties: semantics,
      excludeSemantics: true,
      child: TinoPressable(
        scale: TinoPressScale.surface,
        onPressed: onPressed,
        builder: (context, pressed) => AnimatedContainer(
          duration: tinoSurfacePressDuration,
          curve: TinoCurves.easeOut,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(
            horizontal: TinoSpace.s16,
            vertical: TinoSpace.s12,
          ),
          color: pressed ? c.surfaceSoft : c.surface,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TinoType.corpo.withColor(c.textPrimary)),
                    if (detail != null)
                      Text(
                        detail!,
                        style: TinoType.secundario.withColor(c.textSecondary),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: TinoSpace.s12),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Linha com chave: a linha inteira liga e desliga.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.title,
    this.detail,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => _Row(
    title: title,
    detail: detail,
    onPressed: () => onChanged(!value),
    semantics: SemanticsProperties(
      label: [title, ?detail].join(', '),
      toggled: value,
    ),
    trailing: ExcludeSemantics(
      child: TinoSwitch(value: value, onChanged: onChanged),
    ),
  );
}

/// Linha que abre outra tela (chevron) ou um link fora do app
/// ([external], seta para fora), ícone 20 `text-secondary`.
class SettingsLinkRow extends StatelessWidget {
  const SettingsLinkRow({
    super.key,
    required this.title,
    this.detail,
    this.external = false,
    required this.onPressed,
  });
  final String title;
  final String? detail;
  final bool external;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _Row(
    title: title,
    detail: detail,
    onPressed: onPressed,
    semantics: SemanticsProperties(
      label: [title, ?detail].join(', '),
      button: true,
      link: external,
    ),
    trailing: Icon(
      external ? TinoIcons.openInNew : TinoIcons.chevronRight,
      size: TinoSize.iconCompact,
      color: context.tino.textSecondary,
    ),
  );
}
