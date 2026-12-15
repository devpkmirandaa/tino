import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_wordmark.dart';
import '../data/lab_mode.dart';
import 'settings_rows.dart';

/// Endereço do código do Tino.
final tinoSourceUrl = Uri.parse('https://github.com/devpkmirandaa/tino');

/// Sobre o Tino (design/telas/Sobre.dc.html): logotipo de 24 de altura,
/// slogan e versão; código aberto no GitHub e as licenças.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// Altura do logotipo, o mesmo peso visual do título de tela.
  static const _wordmarkHeight = 24.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return SettingsScaffold(
      title: '',
      back: '/ajustes',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 36, 0, TinoSpace.s32),
          child: Column(
            children: [
              TinoWordmark(
                width: _wordmarkHeight * TinoWordmark.aspectRatio,
                color: c.textPrimary,
              ),
              const SizedBox(height: TinoSpace.s20),
              Text(
                'Compra com tino',
                textAlign: TextAlign.center,
                style: TinoType.tituloSecao.withColor(c.textPrimary),
              ),
              const SizedBox(height: TinoSpace.s2),
              const _DeveloperTaps(child: _Version()),
            ],
          ),
        ),
        SettingsBlock(
          children: [
            SettingsLinkRow(
              key: const ValueKey('about-source'),
              title: 'Código aberto',
              detail: 'Ver no GitHub',
              external: true,
              onPressed: () => _openSource(context),
            ),
            SettingsLinkRow(
              key: const ValueKey('about-licenses'),
              title: 'Licenças',
              detail: 'Fontes e bibliotecas usadas',
              onPressed: () => _showLicenses(context),
            ),
          ],
        ),
        const SizedBox(height: TinoSpace.s24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s4),
          child: Text(
            'O Tino lê os preços no próprio celular, sem internet.',
            style: TinoType.corpo.withColor(c.textSecondary),
          ),
        ),
      ],
    );
  }

  static Future<void> _openSource(BuildContext context) async {
    final opened = await launchUrl(
      tinoSourceUrl,
      mode: LaunchMode.externalApplication,
    );
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não deu pra abrir o navegador.')),
    );
  }

  static Future<void> _showLicenses(BuildContext context) async {
    final info = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    showLicensePage(
      context: context,
      applicationName: 'Tino',
      applicationVersion: info.version,
      applicationLegalese: 'Gratuito, de código aberto e sem anúncios. Ícones: Material Symbols (Apache 2.0).',
    );
  }
}

/// "Versão 0.1.0 beta", lida do pacote instalado.
class _Version extends StatelessWidget {
  const _Version();

  static final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _info,
    builder: (context, snapshot) => Text(
      snapshot.hasData ? 'Versão ${snapshot.data!.version} beta' : 'Beta',
      textAlign: TextAlign.center,
      style: TinoType.secundario.withColor(context.tino.textSecondary),
    ),
  );
}

/// Opção de desenvolvedor escondida: 7 toques seguidos na versão ligam ou
/// desligam o modo laboratório do scanner.
class _DeveloperTaps extends ConsumerStatefulWidget {
  const _DeveloperTaps({required this.child});
  final Widget child;

  @override
  ConsumerState<_DeveloperTaps> createState() => _DeveloperTapsState();
}

class _DeveloperTapsState extends ConsumerState<_DeveloperTaps> {
  var _taps = 0;
  var _last = DateTime(0);

  Future<void> _tap() async {
    final now = DateTime.now();
    _taps = now.difference(_last) < const Duration(seconds: 1) ? _taps + 1 : 1;
    _last = now;
    if (_taps < 7) return;
    _taps = 0;
    final on = await ref.read(labModeProvider.notifier).toggle();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          on ? 'Modo laboratório ligado.' : 'Modo laboratório desligado.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _tap,
    child: widget.child,
  );
}
