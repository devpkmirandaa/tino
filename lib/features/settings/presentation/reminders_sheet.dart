import 'package:flutter/material.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';

/// Permissão pra avisar (design/telas/Notif-permissao.dc.html): aparece ao
/// ligar Lembretes, antes do pedido do sistema. true em "Permitir".
Future<bool> showRemindersSheet(BuildContext context) async =>
    await showTinoSheet<bool>(
      context,
      barrierLabel: 'Fechar lembretes',
      blocks: [const _Message(), const _Actions()],
    ) ??
    false;

/// Círculo 64 `action-soft` com o sino, título 17/700 e a frase.
class _Message extends StatelessWidget {
  const _Message();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Padding(
      padding: const EdgeInsets.only(top: TinoSpace.s8),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: c.actionSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(TinoIcons.bell, size: 32, color: c.actionSoftText),
          ),
          const SizedBox(height: TinoSpace.s16),
          Semantics(
            header: true,
            child: Text(
              'Lembretes',
              textAlign: TextAlign.center,
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
          ),
          const SizedBox(height: TinoSpace.s12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              // A planta cita também a lista pra hoje, que ainda não existe.
              'Aviso de compra que ficou aberta. Nada de propaganda.',
              textAlign: TextAlign.center,
              style: TinoType.corpo.withColor(c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TinoButton.primary(
        key: const ValueKey('reminders-allow'),
        label: 'Permitir',
        expand: true,
        onPressed: () => Navigator.pop(context, true),
      ),
      const SizedBox(height: TinoSpace.s4),
      TinoButton.text(
        key: const ValueKey('reminders-not-now'),
        label: 'Agora não',
        expand: true,
        muted: true,
        onPressed: () => Navigator.pop(context, false),
      ),
    ],
  );
}
