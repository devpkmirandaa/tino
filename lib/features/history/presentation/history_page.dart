import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../../shopping/domain/finished_purchase.dart';
import '../../shopping/presentation/cart_entrance.dart';
import '../domain/history_summary.dart';

/// Histórico (design/telas/Historico.dc.html e Historico-vazio): barras dos
/// últimos 6 meses com total e compras do mês escolhido; tocar numa barra
/// troca o mês da lista. A compra recém-concluída entra no topo com M3c.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  Timer? _settle;

  /// Mês escolhido nas barras (0 = o mais antigo, 5 = o atual).
  int _selected = _months - 1;

  static const _months = 6;

  /// Depois da entrada, a linha recriada não repete o M3c.
  static const _settleAfter = Duration(milliseconds: 1500);

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final history = ref.watch(historyProvider);
    final fresh = ref.watch(freshPurchaseProvider);
    final purchases = history.value;
    // Só conta depois que a compra nova já está na lista.
    if (fresh != null &&
        _settle == null &&
        (purchases?.any((p) => p.id == fresh) ?? false)) {
      _settle = Timer(_settleAfter, () {
        _settle = null;
        ref.read(freshPurchaseProvider.notifier).set(null);
      });
    }
    final now = DateTime.now();
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s8,
        TinoSpace.s16,
        0,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TinoSize.touchTarget),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            header: true,
            child: Text(
              'Histórico',
              style: TinoType.tituloTela.withColor(c.textPrimary),
            ),
          ),
        ),
      ),
    );

    final Widget body = switch ((purchases, history)) {
      (final value?, _) when value.isEmpty => const _Empty(),
      (final value?, _) => _Months(
        purchases: value,
        now: now,
        selected: _selected,
        fresh: fresh,
        onSelect: (i) => setState(() => _selected = i),
      ),
      (null, AsyncError()) => Padding(
        padding: const EdgeInsets.all(TinoSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Não deu pra abrir o histórico.',
              style: TinoType.corpo.withColor(c.textPrimary),
            ),
            const SizedBox(height: TinoSpace.s12),
            TinoButton.outlined(
              label: 'Tentar de novo',
              onPressed: () => ref.invalidate(historyProvider),
            ),
          ],
        ),
      ),
      _ => const SizedBox.shrink(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(child: body),
      ],
    );
  }
}

/// Cartão das barras e a lista do mês escolhido.
class _Months extends StatelessWidget {
  const _Months({
    required this.purchases,
    required this.now,
    required this.selected,
    required this.fresh,
    required this.onSelect,
  });
  final List<FinishedPurchase> purchases;
  final DateTime now;
  final int selected;
  final int? fresh;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final months = lastMonths(purchases, now);
    final month = months[selected];
    final list = purchasesIn(purchases, month.year, month.month);
    // As barras alcançam 6 meses; o que é mais antigo segue embaixo.
    final older = olderMonths(purchases, now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s24,
        TinoSpace.s16,
        TinoSpace.s24,
      ),
      children: [
        _MonthsCard(months: months, selected: selected, onSelect: onSelect),
        const SizedBox(height: TinoSpace.s24),
        Padding(
          padding: const EdgeInsets.only(left: TinoSpace.s4),
          child: Semantics(
            header: true,
            child: Text(
              monthName(month.month),
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
          ),
        ),
        const SizedBox(height: TinoSpace.s12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: TinoSpace.s4),
            child: Text(
              'Nenhuma compra neste mês.',
              key: const ValueKey('history-month-empty'),
              style: TinoType.corpo.withColor(c.textSecondary),
            ),
          )
        else
          _PurchasesBlock(list, now: now, fresh: fresh),
        for (final group in older) ...[
          const SizedBox(height: TinoSpace.s24),
          Padding(
            padding: const EdgeInsets.only(left: TinoSpace.s4),
            child: Semantics(
              header: true,
              child: Text(
                group.label,
                style: TinoType.tituloSecao.withColor(c.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: TinoSpace.s12),
          _PurchasesBlock(group.purchases, now: now, fresh: fresh),
        ],
      ],
    );
  }
}

/// Bloco `surface` de raio 24 com as compras, divisória a 16.
class _PurchasesBlock extends StatelessWidget {
  const _PurchasesBlock(this.purchases, {required this.now, this.fresh});
  final List<FinishedPurchase> purchases;
  final DateTime now;
  final int? fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.card),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          children: [
            for (final (i, p) in purchases.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: TinoSpace.s16,
                  color: c.border,
                ),
              CartRowEntrance(
                key: ValueKey('history-row-${p.id}'),
                play: p.id == fresh,
                builder: (_) => _PurchaseRow(p, now: now),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Total e compras do mês escolhido (valor 30) e as barras de 6 meses: a
/// escolhida em `action`, as outras em `track`.
class _MonthsCard extends StatelessWidget {
  const _MonthsCard({
    required this.months,
    required this.selected,
    required this.onSelect,
  });
  final List<MonthTotal> months;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final month = months[selected];
    final heights = barHeights(months);
    return Container(
      key: const ValueKey('history-months'),
      padding: const EdgeInsets.all(TinoSpace.s16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(TinoRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            monthHeader(month),
            style: TinoType.secundario.withColor(c.textSecondary),
          ),
          const SizedBox(height: TinoSpace.s4),
          TinoAmount(
            month.total.formatAmount(),
            key: const ValueKey('history-month-total'),
            size: TinoAmountSize.sheet,
          ),
          const SizedBox(height: TinoSpace.s16),
          Semantics(
            label: 'Gasto nos últimos 6 meses',
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, m) in months.indexed) ...[
                  if (i > 0) const SizedBox(width: TinoSpace.s8),
                  Expanded(
                    child: _Bar(
                      month: m,
                      height: heights[i],
                      selected: i == selected,
                      onPressed: () => onSelect(i),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de um mês: até 32 de largura, raio 8, e o mês 11/600 embaixo;
/// a área de toque tem a altura toda (128).
class _Bar extends StatelessWidget {
  const _Bar({
    required this.month,
    required this.height,
    required this.selected,
    required this.onPressed,
  });
  final MonthTotal month;
  final double height;
  final bool selected;
  final VoidCallback onPressed;

  static const _area = 128.0;
  static const _maxBar = 96.0;

  /// Mês sem compra ainda mostra um fio do trilho.
  static const _minBar = 4.0;
  static const _maxWidth = 32.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final label = monthShort(month.month);
    final bar = _minBar + (_maxBar - _minBar) * height;
    return Semantics(
      selected: selected,
      child: TinoPressable(
        key: ValueKey('history-bar-${month.year}-${month.month}'),
        onPressed: onPressed,
        semanticLabel: '$label: ${month.total.format()}',
        excludeSemantics: true,
        builder: (context, pressed) => SizedBox(
          height: _area,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AnimatedContainer(
                duration: TinoMotion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: TinoCurves.easeOut,
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                height: bar,
                decoration: BoxDecoration(
                  color: selected ? c.action : c.track,
                  borderRadius: BorderRadius.circular(TinoRadius.chip),
                ),
              ),
              const SizedBox(height: TinoSpace.s8),
              Text(
                label,
                style: TinoType.rotulo
                    .withColor(selected ? c.textPrimary : c.textSecondary)
                    .weight(selected ? FontWeight.w700 : FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Linha de 64: data 15/600, apoio 13/500 e valor 15/600 tabular.
class _PurchaseRow extends StatelessWidget {
  const _PurchaseRow(this.purchase, {required this.now});
  final FinishedPurchase purchase;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final day = purchaseDay(purchase.finishedAt, now);
    final line = purchaseLine(purchase);
    final total = purchase.cart.total.format();
    return TinoPressable(
      key: ValueKey('history-purchase-${purchase.id}'),
      scale: TinoPressScale.surface,
      semanticLabel: '$day, $line, $total',
      excludeSemantics: true,
      onPressed: () => context.go('/historico/${purchase.id}'),
      builder: (context, pressed) => AnimatedContainer(
        duration: tinoSurfacePressDuration,
        curve: TinoCurves.easeOut,
        constraints: const BoxConstraints(minHeight: 64),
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
                  Text(
                    day,
                    style: TinoType.corpo
                        .withColor(c.textPrimary)
                        .weight(FontWeight.w600),
                  ),
                  Text(
                    line,
                    style: TinoType.secundario.withColor(c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: TinoSpace.s12),
            Text(total, style: TinoType.preco.withColor(c.textPrimary)),
          ],
        ),
      ),
    );
  }
}

/// Estado vazio (Historico-vazio): sem botão; quem quer comprar vai pela
/// aba Comprar.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(TinoIcons.receipt, size: 40, color: c.textSecondary),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Nenhuma compra ainda',
              textAlign: TextAlign.center,
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'As compras finalizadas aparecem aqui.',
              textAlign: TextAlign.center,
              style: TinoType.corpo.withColor(c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
