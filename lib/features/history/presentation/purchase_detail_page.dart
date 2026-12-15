import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../../shopping/domain/budget.dart';
import '../../shopping/domain/finished_purchase.dart';
import '../../shopping/presentation/budget_line.dart';
import '../../shopping/presentation/cart_item_row.dart';
import '../domain/history_summary.dart';

/// Resumo da compra (design/telas/Resumo-compra.dc.html), somente leitura:
/// data e mercado, total em destaque com quanto ficou do orçamento, e os
/// itens com o preço em coluna (os primeiros e "Ver os N itens"). Quilo
/// mostra a conta na linha de baixo.
class PurchaseDetailPage extends ConsumerStatefulWidget {
  const PurchaseDetailPage({super.key, required this.id});
  final int id;

  @override
  ConsumerState<PurchaseDetailPage> createState() => _PurchaseDetailState();
}

class _PurchaseDetailState extends ConsumerState<PurchaseDetailPage> {
  bool _all = false;

  static const _preview = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final history = ref.watch(historyProvider);
    final purchase = history.value?.where((p) => p.id == widget.id).firstOrNull;
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s8,
        TinoSpace.s16,
        TinoSpace.s24,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: const Offset(-TinoSpace.s12, 0),
              child: TinoIconButton(
                key: const ValueKey('purchase-back'),
                icon: TinoIcons.chevronLeft,
                semanticLabel: 'Voltar ao Histórico',
                onPressed: () => context.go('/historico'),
              ),
            ),
            if (purchase != null)
              Expanded(
                child: Transform.translate(
                  offset: const Offset(-TinoSpace.s8, TinoSpace.s8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          dayMonth(purchase.finishedAt, now),
                          style: TinoType.tituloTela.withColor(c.textPrimary),
                        ),
                      ),
                      const SizedBox(height: TinoSpace.s2),
                      Text(
                        summarySubtitle(purchase),
                        style: TinoType.secundario.withColor(c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: TinoSpace.s24),
        if (purchase != null) ...[
          _TotalCard(purchase),
          const SizedBox(height: TinoSpace.s24),
          Padding(
            padding: const EdgeInsets.only(left: TinoSpace.s4),
            child: Semantics(
              header: true,
              child: Text(
                'Itens',
                style: TinoType.tituloSecao.withColor(c.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: TinoSpace.s12),
          _Items(
            purchase,
            limit: _all ? null : _preview,
            onShowAll: () => setState(() => _all = true),
          ),
        ] else if (!history.isLoading)
          Text(
            'Compra não encontrada.',
            style: TinoType.corpo.withColor(c.textPrimary),
          ),
      ],
    );
  }
}

/// "Total · 18 itens · lista", valor 44 e a linha do orçamento.
class _TotalCard extends StatelessWidget {
  const _TotalCard(this.purchase);
  final FinishedPurchase purchase;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final line = finishBudgetLine(purchase.cart.total, purchase.budget);
    return Container(
      padding: const EdgeInsets.all(TinoSpace.s16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(TinoRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summaryTotalLine(purchase),
            style: TinoType.secundario.withColor(c.textSecondary),
          ),
          const SizedBox(height: TinoSpace.s4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TinoAmount(
              purchase.cart.total.formatAmount(),
              key: const ValueKey('purchase-total'),
            ),
          ),
          if (line != null) ...[
            const SizedBox(height: TinoSpace.s8),
            BudgetLine(
              line,
              key: ValueKey(line.over ? 'purchase-seal-over' : 'purchase-seal'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bloco de itens: nome 15/500, conta 13/500 e preço 15/600 em coluna;
/// com [limit], mostra só os primeiros e "Ver os N itens".
class _Items extends StatelessWidget {
  const _Items(this.purchase, {required this.limit, required this.onShowAll});
  final FinishedPurchase purchase;
  final int? limit;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final items = purchase.cart.items;
    final cut = limit != null && items.length > limit!;
    final shown = cut ? items.take(limit!) : items;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.card),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, item) in shown.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: TinoSpace.s16,
                  color: c.border,
                ),
              MergeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 64),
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
                              cartItemName(item),
                              style: TinoType.corpo.withColor(
                                item.unnamed ? c.textSecondary : c.textPrimary,
                              ),
                            ),
                            Text(
                              cartItemDetail(item),
                              style: TinoType.secundario.withColor(
                                c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: TinoSpace.s12),
                      Text(
                        item.total.format(),
                        style: TinoType.preco.withColor(c.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (cut) ...[
              Divider(height: 1, thickness: 1, color: c.border),
              TinoPressable(
                key: const ValueKey('purchase-show-all'),
                scale: TinoPressScale.surface,
                onPressed: onShowAll,
                semanticLabel: 'Ver os ${items.length} itens',
                excludeSemantics: true,
                builder: (context, pressed) => Container(
                  height: TinoSize.buttonHeight,
                  alignment: Alignment.center,
                  color: pressed ? c.surfaceSoft : null,
                  child: Text(
                    'Ver os ${items.length} itens',
                    style: TinoType.corpo
                        .withColor(c.textSecondary)
                        .weight(FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
