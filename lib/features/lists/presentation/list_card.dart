import 'package:flutter/material.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../domain/shopping_list.dart';

/// Lista em uso no topo de Listas (design/telas/Listas.dc.html): cartão
/// `info-soft` de raio 24 com "Em uso", o nome 17/700, a barra de 12 e
/// "2 de 6 no carrinho" (M9).
class ActiveListCard extends StatelessWidget {
  const ActiveListCard({
    super.key,
    required this.list,
    required this.onPressed,
  });

  final ShoppingListInfo list;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final ink = c.infoSoftText;
    final count = '${list.doneCount} de ${list.itemCount} no carrinho';
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: 'Em uso: ${list.name}. $count',
      excludeSemantics: true,
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(TinoSpace.s16),
        decoration: BoxDecoration(
          color: c.infoSoft,
          borderRadius: BorderRadius.circular(TinoRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Em uso', style: TinoType.rotulo.withColor(ink)),
                      const SizedBox(height: TinoSpace.s2),
                      Text(
                        list.name,
                        style: TinoType.tituloSecao.withColor(ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: TinoSpace.s12),
                Icon(
                  TinoIcons.chevronRight,
                  size: TinoSize.iconCompact,
                  color: ink,
                ),
              ],
            ),
            if (list.itemCount > 0) ...[
              const SizedBox(height: TinoSpace.s12),
              TinoProgressBar(
                value: list.doneCount / list.itemCount,
                haptics: false,
                color: c.info,
                trackColor: c.surface,
              ),
              const SizedBox(height: TinoSpace.s8),
              Text(count, style: TinoType.secundario.withColor(ink)),
            ],
          ],
        ),
      ),
    );
  }
}

/// As outras listas num bloco `surface` só (raio 24): linhas de 64 com nome
/// 15/600, "24 itens · usada há 12 dias" e seta; divisória a 16.
class ListsBlock extends StatelessWidget {
  const ListsBlock({
    super.key,
    required this.lists,
    required this.now,
    required this.onOpen,
  });

  final List<ShoppingListInfo> lists;
  final DateTime now;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.card),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          children: [
            for (final (i, list) in lists.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: TinoSpace.s16,
                  color: c.border,
                ),
              _ListRow(
                key: ValueKey('list-card-${list.id}'),
                list: list,
                now: now,
                onPressed: () => onOpen(list.id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    super.key,
    required this.list,
    required this.now,
    required this.onPressed,
  });

  final ShoppingListInfo list;
  final DateTime now;
  final VoidCallback onPressed;

  static const _minHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final summary = listSummary(list, inUse: false, now: now);
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: '${list.name}. $summary',
      excludeSemantics: true,
      builder: (context, pressed) => Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        color: pressed ? c.surfaceSoft : null,
        padding: const EdgeInsets.symmetric(
          horizontal: TinoSpace.s16,
          vertical: TinoSpace.s12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    list.name,
                    style: TinoType.corpo
                        .withColor(c.textPrimary)
                        .weight(FontWeight.w600),
                  ),
                  Text(
                    summary,
                    style: TinoType.secundario.withColor(c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: TinoSpace.s12),
            Icon(
              TinoIcons.chevronRight,
              size: TinoSize.iconCompact,
              color: c.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
