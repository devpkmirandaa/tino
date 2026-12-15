import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_button.dart';
import '../data/onboarding_preference.dart';
import 'welcome_hero.dart';

/// Boas-vindas (design/telas/Boas-vindas.dc.html): uma tela só, sem
/// carrossel. Bloco verde com a conta do Tino em cima; embaixo o slogan, uma
/// frase e Começar no alcance do polegar. Na primeira abertura, Começar
/// grava a preferência e vai pro Comprar. Em [review] (Ajustes → Rever
/// apresentação), Começar e o Voltar só voltam pra Ajustes.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, this.review = false});
  final bool review;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const _maxWidth = 560.0;

  bool _saving = false;
  String? _error;

  void _exitReview() {
    if (_saving) return;
    setState(() => _saving = true);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/ajustes');
    }
  }

  Future<void> _finish() async {
    if (_saving) return;
    if (widget.review) {
      _exitReview();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(onboardingPreferenceProvider).markSeen();
      if (mounted) context.go('/');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Não foi possível salvar sua escolha. Tente novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget limit(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: child,
      ),
    );

    final bottom = Padding(
      padding: EdgeInsets.fromLTRB(
        TinoSpace.s24,
        TinoSpace.s32,
        TinoSpace.s24,
        TinoSpace.s40 + bottomInset,
      ),
      child: limit(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Compra com tino.',
                style: TinoType.apresentacao.withColor(c.textPrimary),
              ),
            ),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Aponte pra etiqueta e o Tino soma. Funciona sem internet.',
              style: TinoType.tituloSecao
                  .withColor(c.textSecondary)
                  .weight(FontWeight.w500),
            ),
            const SizedBox(height: TinoSpace.s32),
            if (_error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TinoType.secundario.withColor(c.textPrimary),
                ),
              ),
              const SizedBox(height: TinoSpace.s12),
            ],
            TinoButton.primary(
              key: const ValueKey('onboarding-start'),
              label: _saving && !widget.review ? 'Salvando…' : 'Começar',
              onPressed: _saving ? null : _finish,
              expand: true,
            ),
          ],
        ),
      ),
    );

    return PopScope(
      // Primeira abertura: Voltar sai do app sem marcar como vista.
      // Revisão: volta pra Ajustes, sem gravar nada.
      canPop: !_saving,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // Ícones claros da barra de status sobre o bloco verde.
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: c.canvas,
          systemNavigationBarIconBrightness: c.brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: c.canvas,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(child: WelcomeHero()),
              bottom,
            ],
          ),
        ),
      ),
    );
  }
}
