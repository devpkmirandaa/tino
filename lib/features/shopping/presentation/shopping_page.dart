import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../history/domain/history_summary.dart';
import '../../lists/presentation/linked_list_card.dart';
import '../../reminders/application/reminders.dart';
import '../../reminders/data/tino_notifications.dart';
import '../application/camera_access.dart';
import '../application/shopping_controller.dart';
import '../domain/budget.dart';
import '../domain/cart.dart';
import '../domain/finished_purchase.dart';
import '../domain/home_summary.dart';
import '../domain/money.dart';
import 'budget_sheet.dart';
import 'camera_sheets.dart';
import 'cart_entrance.dart';
import 'cart_item_row.dart';
import 'cart_removal.dart';
import 'finish_sheet.dart';
import 'item_detail_sheet.dart';
import 'purchase_saved.dart';
import 'scanner_page.dart';
import 'scanner_route.dart';
import 'type_price_sheet.dart';

/// Aba inicial, a Casa da planta (design/telas/Casa-*.dc.html): primeira
/// vez, sem compra, compra ativa e lista sem orçamento.
class ShoppingPage extends ConsumerWidget {
  const ShoppingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    final state = ref.watch(shoppingProvider);
    if (state.hasError && !state.hasValue) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TinoSpace.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Não deu pra abrir a compra salva.',
                style: TinoType.corpo.withColor(c.textPrimary),
              ),
              const SizedBox(height: TinoSpace.s12),
              TinoButton.outlined(
                label: 'Tentar de novo',
                onPressed: () => ref.invalidate(shoppingProvider),
              ),
            ],
          ),
        ),
      );
    }
    final loading = !state.hasValue;
    final session = state.value ?? const ShoppingSession();
    final items = session.cart.items;
    final entering = ref.watch(cartEntranceProvider).playing;
    final leaving = ref.watch(cartRemovalProvider).leaving;
    final empty = items.isEmpty && leaving.isEmpty;

    final header = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              'Comprar',
              style: TinoType.tituloTela.withColor(c.textPrimary),
            ),
          ),
        ),
        Transform.translate(
          // O ícone alinha com a margem; a área de toque passa dela.
          offset: const Offset(TinoSpace.s12, 0),
          child: TinoIconButton(
            key: const ValueKey('open-settings'),
            icon: TinoIcons.settings,
            semanticLabel: 'Ajustes',
            muted: true,
            onPressed: () => context.push('/ajustes'),
          ),
        ),
      ],
    );

    final Widget scroll;
    if (empty) {
      final history = ref.watch(historyProvider).value;
      scroll = CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TinoSpace.s16,
                TinoSpace.s8,
                TinoSpace.s16,
                TinoSpace.s12,
              ),
              child: _Width(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: TinoSpace.s24),
                    if (history == null)
                      const SizedBox.shrink()
                    else if (history.isEmpty)
                      const _FirstTimeCard()
                    else
                      _SpentCard(history),
                    const Spacer(),
                    const SizedBox(height: TinoSpace.s24),
                    _NextPurchase(session),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      scroll = CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              TinoSpace.s16,
              TinoSpace.s8,
              TinoSpace.s16,
              TinoSpace.s16,
            ),
            sliver: SliverToBoxAdapter(
              child: _Width(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: TinoSpace.s12),
                    _TotalCard(session),
                    const SizedBox(height: TinoSpace.s24),
                    const _SectionTitle('No carrinho'),
                    const SizedBox(height: TinoSpace.s8),
                    TinoCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final (i, row) in _rows(
                            items,
                            leaving,
                          ).indexed) ...[
                            if (i > 0) const Divider(indent: TinoSpace.s16),
                            switch (row) {
                              (item: final item, leaving: true) => CartRowExit(
                                key: ValueKey('cart-exit-${item.id}'),
                                onDone: () => ref
                                    .read(cartRemovalProvider.notifier)
                                    .settle(item.id),
                                child: TinoItemRow(
                                  title: cartItemName(item),
                                  titleMuted: item.unnamed,
                                  subtitle: cartItemDetail(item),
                                  price: item.total.format(),
                                ),
                              ),
                              (item: final item, leaving: false) =>
                                CartRowEntrance(
                                  key: ValueKey('cart-row-${item.id}'),
                                  play: entering.contains(item.id),
                                  builder: (highlight) => CartRowSwipe(
                                    item: item,
                                    child: TinoItemRow(
                                      key: ValueKey('cart-item-$i'),
                                      title: cartItemName(item),
                                      titleMuted: item.unnamed,
                                      subtitle: cartItemDetail(item),
                                      price: item.total.format(),
                                      highlight: highlight,
                                      onPressed: () =>
                                          showItemDetailSheet(context, item),
                                    ),
                                  ),
                                ),
                            },
                          ],
                        ],
                      ),
                    ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: TinoSpace.s8),
                      TinoButton.text(
                        key: const ValueKey('clear-cart'),
                        label: 'Limpar carrinho',
                        icon: TinoIcons.trash2,
                        muted: true,
                        onPressed: () => _confirmClear(context, ref),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: scroll),
              // Posicionado: sem tamanho próprio, não pode encolher o Stack
              // (fora dele, a área do carrinho ficava com largura zero).
              const Positioned(left: 0, top: 0, child: _NotificationActions()),
              // Avisos (item tirado, compra guardada) logo acima do rodapé.
              const Positioned(
                left: TinoSpace.s16,
                right: TinoSpace.s16,
                bottom: TinoSpace.s8,
                child: _Width(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [CartUndoToast(), PurchaseSavedToast()],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TinoSpace.s16,
            vertical: TinoSpace.s12,
          ),
          child: _Width(
            child: Row(
              children: [
                TinoRoundButton(
                  key: const ValueKey('add-product'),
                  icon: TinoIcons.keyboard,
                  semanticLabel: 'Digitar preço',
                  onPressed: loading ? null : () => showTypePriceSheet(context),
                ),
                const SizedBox(width: TinoSpace.s12),
                Expanded(child: _ScanButton(loading: loading)),
                if (items.isNotEmpty) ...[
                  const SizedBox(width: TinoSpace.s12),
                  TinoRoundButton(
                    key: const ValueKey('finish'),
                    icon: TinoIcons.check,
                    semanticLabel: 'Finalizar compra',
                    onPressed: () => showFinishSheet(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Trata o toque na notificação de compra esquecida quando a compra já
/// carregou: "Finalizar" abre a folha de finalizar (se ainda houver
/// itens); "Abrir" só traz o Comprar, o que o app já fez.
class _NotificationActions extends ConsumerStatefulWidget {
  const _NotificationActions();

  @override
  ConsumerState<_NotificationActions> createState() =>
      _NotificationActionsState();
}

class _NotificationActionsState extends ConsumerState<_NotificationActions> {
  var _handling = false;

  @override
  Widget build(BuildContext context) {
    final action = ref.watch(notificationActionProvider);
    final session = ref.watch(shoppingProvider);
    if (action != null && session.hasValue && !_handling) {
      _handling = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handling = false;
        if (!mounted) return;
        ref.read(notificationActionProvider.notifier).set(null);
        final hasItems =
            ref.read(shoppingProvider).value?.cart.items.isNotEmpty ?? false;
        final onTop = ModalRoute.of(context)?.isCurrent ?? true;
        if (action == NotificationAction.finish && hasItems && onTop) {
          showFinishSheet(context);
        }
      });
    }
    return const SizedBox.shrink();
  }
}

/// Linhas do carrinho, a mais nova no topo, com as que estão saindo (M8)
/// de volta no lugar que ocupavam até terminarem a animação.
List<({CartItem item, bool leaving})> _rows(
  List<CartItem> items,
  List<RemovedItem> leaving,
) {
  final rows = [for (final i in items.reversed) (item: i, leaving: false)];
  for (final l in leaving) {
    // Posição na ordem invertida de antes da remoção.
    final position = rows.length - l.index;
    rows.insert(position.clamp(0, rows.length), (item: l.item, leaving: true));
  }
  return rows;
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.loading});
  final bool loading;

  @override
  Widget build(BuildContext context) => TinoButton.primary(
    key: const ValueKey('scan'),
    label: 'Escanear',
    icon: TinoIcons.scanLine,
    size: TinoButtonSize.scan,
    expand: true,
    onPressed: loading ? null : () => scanPrice(context),
  );
}

/// Pergunta antes de esvaziar o carrinho: não dá para desfazer.
Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
  final count = ref.read(shoppingProvider).value?.cart.items.length ?? 0;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Limpar carrinho?'),
      content: Text(
        '${count == 1 ? 'O item sai' : 'Os $count itens saem'} do carrinho. '
        'O orçamento continua.',
      ),
      actions: [
        TinoButton.text(
          label: 'Cancelar',
          onPressed: () => Navigator.pop(context, false),
        ),
        TinoButton.primary(
          label: 'Limpar',
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  if (ok == true) ref.read(shoppingProvider.notifier).clear();
}

/// Abre o scanner e leva a leitura (ou um pedido para digitar) ao painel.
/// O scanner cresce a partir do botão tocado ([context]) (M2). Também usado
/// pelo "Escanear preço" da Lista.
Future<void> scanPrice(BuildContext context) async {
  if (context.findRenderObject() case final RenderBox box? when box.hasSize) {
    ScannerOrigin.rect = box.localToGlobal(Offset.zero) & box.size;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final access = container.read(cameraAccessProvider);
  // Câmera nunca pedida: folha 14 antes do sistema; negada: folha 15.
  switch (await access.step()) {
    case CameraStep.scan:
      break;
    case CameraStep.ask:
      if (!context.mounted) return;
      final choice = await showCameraAskSheet(context);
      if (!context.mounted) return;
      if (choice == CameraAskChoice.type) return showTypePriceSheet(context);
      if (choice != CameraAskChoice.allow) return;
      if (!await access.request()) {
        if (context.mounted) await _cameraDenied(context, access);
        return;
      }
    case CameraStep.denied:
      if (context.mounted) await _cameraDenied(context, access);
      return;
  }
  if (!context.mounted) return;
  final result = await context.push<ScanResult>('/escanear');
  if (!context.mounted) return;
  // Linhas que entraram pelo scanner fazem o M3c enquanto ele fecha.
  final entrance = container.read(cartEntranceProvider.notifier)..release();
  Timer(const Duration(seconds: 1), entrance.settle);
  switch (result) {
    case ScanRead(:final reading):
      await showTypePriceSheet(context, draft: reading);
    case ScanEdit(:final itemId):
      final items = container.read(shoppingProvider).value?.cart.items;
      final item = items?.where((i) => i.id == itemId).firstOrNull;
      if (item != null) await showItemDetailSheet(context, item);
    case ScanTypeInstead():
      await showTypePriceSheet(context);
    case ScanCameraDenied():
      await _cameraDenied(context, container.read(cameraAccessProvider));
    case null:
      break;
  }
}

/// Folha 15: digitar o preço ou abrir os ajustes do Tino no sistema.
Future<void> _cameraDenied(BuildContext context, CameraAccess access) async {
  if (!context.mounted) return;
  final choice = await showCameraDeniedSheet(context);
  switch (choice) {
    case CameraDeniedChoice.type:
      if (context.mounted) await showTypePriceSheet(context);
    case CameraDeniedChoice.settings:
      await access.openSettings();
    case null:
      break;
  }
}

class _Width extends StatelessWidget {
  const _Width({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Título de seção ("No carrinho", "Próxima compra"), recuado 4.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TinoType.tituloSecao.withColor(context.tino.textPrimary),
      ),
    ),
  );
}

/// Cartão do total (Casa-compra-ativa e Casa-lista-sem-orcamento): total,
/// orçamento com barra de 0 a 110% e frase de estado, e a lista ligada.
class _TotalCard extends ConsumerWidget {
  const _TotalCard(this.session);
  final ShoppingSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    final total = session.cart.total;
    final budget = session.budget;
    final count = session.cart.items.length;
    final listId = session.listId;
    final list = listId == null ? null : watchActiveList(ref, listId);

    final totalBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Total · ${count == 1 ? '1 item' : '$count itens'}',
          style: TinoType.secundario.withColor(c.textSecondary),
        ),
        const SizedBox(height: TinoSpace.s4),
        TinoAmount(total.formatAmount(), key: const ValueKey('cart-total')),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(TinoSpace.s12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(TinoRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TinoSpace.s4,
              TinoSpace.s4,
              TinoSpace.s4,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (budget == null)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: totalBlock),
                      const SizedBox(width: TinoSpace.s12),
                      _AddBudgetPill(onPressed: () => showBudgetSheet(context)),
                    ],
                  )
                else
                  totalBlock,
                const SizedBox(height: TinoSpace.s16),
                if (budget != null)
                  _BudgetMeter(total: total, budget: budget)
                else if (list != null)
                  _ListProgress(list),
              ],
            ),
          ),
          // Sem orçamento, a lista com resumo já aparece acima; sem resumo
          // (itens carregando ou com erro) a linha curta mantém o vínculo.
          if (budget != null || list == null) ...[
            if (budget != null) ...[
              const SizedBox(height: TinoSpace.s12),
              const Divider(indent: TinoSpace.s4, endIndent: TinoSpace.s4),
            ],
            _ListLink(listId: listId, list: list),
          ],
        ],
      ),
    );
  }
}

/// "+ Orçamento": pílula de 32 em `surface-soft`, toque de 48.
class _AddBudgetPill extends StatelessWidget {
  const _AddBudgetPill({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      key: const ValueKey('budget-chip'),
      onPressed: onPressed,
      semanticLabel: 'Definir orçamento',
      excludeSemantics: true,
      builder: (context, _) => SizedBox(
        height: TinoSize.touchTarget,
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            height: 32,
            padding: const EdgeInsets.fromLTRB(
              TinoSpace.s8,
              0,
              TinoSpace.s12,
              0,
            ),
            decoration: BoxDecoration(
              color: c.surfaceSoft,
              borderRadius: BorderRadius.circular(TinoRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  TinoIcons.plus,
                  size: TinoSize.iconCompact,
                  color: c.textPrimary,
                ),
                const SizedBox(width: TinoSpace.s4),
                Text(
                  'Orçamento',
                  style: TinoType.secundario
                      .withColor(c.textPrimary)
                      .weight(FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orçamento: valor à direita, barra de 0 a 110% com marcas de 90% e 100%
/// e a frase de estado, que abre a folha do orçamento. Perto: `warning`;
/// passou: `danger`. O estado sempre vem em texto, não só na cor.
class _BudgetMeter extends StatelessWidget {
  const _BudgetMeter({required this.total, required this.budget});
  final Money total;
  final Money budget;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final status = budgetStatus(total, budget);
    final (Color bar, Color text) = switch (status) {
      BudgetStatus.over => (c.danger, c.dangerText),
      BudgetStatus.near => (c.warning, c.warningText),
      _ => (c.action, c.textPrimary),
    };
    final line = budgetLine(total, budget);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Orçamento ${budget.format()}',
            style: TinoType.numeroApoio.withColor(c.textSecondary),
          ),
        ),
        const SizedBox(height: TinoSpace.s4),
        TinoProgressBar(
          key: const ValueKey('budget-meter'),
          value: budgetBarFraction(total, budget),
          over: status == BudgetStatus.over,
          color: bar,
          marks: const [budgetBarNearMark, budgetBarLimitMark],
          semanticLabel: 'Orçamento usado',
          semanticValue: '${budgetUsedPercent(total, budget)}% do orçamento',
        ),
        TinoPressable(
          key: const ValueKey('budget-change'),
          onPressed: () => showBudgetSheet(context),
          semanticLabel: '$line. Mudar orçamento',
          excludeSemantics: true,
          builder: (context, _) => Container(
            constraints: const BoxConstraints(minHeight: TinoSize.touchTarget),
            alignment: Alignment.centerLeft,
            child: Text(
              line,
              key: const ValueKey('budget-left'),
              style: TinoType.corpo.withColor(text).weight(FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lista sem orçamento: barra `info` de itens no carrinho e a linha da
/// lista com o que falta.
class _ListProgress extends StatelessWidget {
  const _ListProgress(this.list);
  final ActiveListSummary list;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final done = '${list.done} de ${list.total} no carrinho';
    final detail = '${list.name} · ${pendingSummary(list.total, list.pending)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TinoProgressBar(
          value: list.total == 0 ? 0 : list.done / list.total,
          color: c.info,
          haptics: false,
          semanticLabel: 'Itens da lista no carrinho',
          semanticValue: done,
        ),
        const SizedBox(height: TinoSpace.s4),
        TinoPressable(
          key: const ValueKey('linked-list'),
          onPressed: () => openActiveList(context, list.id),
          semanticLabel: '$done. $detail. Abrir lista',
          excludeSemantics: true,
          builder: (context, _) => Container(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        done,
                        style: TinoType.corpo
                            .withColor(c.textPrimary)
                            .weight(FontWeight.w600),
                      ),
                      Text(
                        detail,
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
        ),
      ],
    );
  }
}

/// Linha curta da lista no pé do cartão: "Compras de hoje · 2 de 6 no
/// carrinho", ou "Usar uma lista" quando nenhuma está ligada. O vínculo vem
/// de [listId]; [list] (o resumo) pode faltar enquanto os itens carregam.
class _ListLink extends ConsumerWidget {
  const _ListLink({required this.listId, required this.list});
  final int? listId;
  final ActiveListSummary? list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    final listId = this.listId;
    final list = this.list;
    final text = listId == null
        ? 'Usar uma lista'
        : list == null
        ? watchListName(ref, listId) ?? 'Lista em uso'
        : '${list.name} · ${list.done} de ${list.total} no carrinho';
    return TinoPressable(
      key: ValueKey(listId == null ? 'use-list' : 'linked-list'),
      onPressed: listId == null
          ? () => chooseShoppingList(context, ref)
          : () => openActiveList(context, listId),
      semanticLabel: listId == null ? text : '$text. Abrir lista',
      excludeSemantics: true,
      builder: (context, _) => Container(
        constraints: const BoxConstraints(minHeight: TinoSize.touchTarget),
        padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s4),
        child: Row(
          children: [
            Icon(
              TinoIcons.listChecks,
              size: TinoSize.iconCompact,
              color: c.textSecondary,
            ),
            const SizedBox(width: TinoSpace.s8),
            Expanded(
              child: Text(
                text,
                style: TinoType.secundario.withColor(c.textSecondary),
              ),
            ),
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

/// Primeira vez (Casa-primeira-vez): cantos do visor sobre uma etiqueta de
/// exemplo e a frase de como o Tino funciona.
class _FirstTimeCard extends StatelessWidget {
  const _FirstTimeCard();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s32,
        TinoSpace.s16,
        TinoSpace.s24,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(TinoRadius.card),
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: 216,
              height: 148,
              child: CustomPaint(
                painter: _ViewfinderPainter(c.action),
                child: Center(
                  child: Container(
                    width: 164,
                    padding: const EdgeInsets.symmetric(
                      horizontal: TinoSpace.s16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: c.canvas,
                      borderRadius: BorderRadius.circular(TinoRadius.medio),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Molho de tomate',
                          style: TinoType.secundario.withColor(c.textSecondary),
                        ),
                        const SizedBox(height: TinoSpace.s4),
                        const TinoAmount('3,00', size: TinoAmountSize.sheet),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: TinoSpace.s24),
          Text(
            'Aponte pra etiqueta e o Tino soma.',
            textAlign: TextAlign.center,
            style: TinoType.tituloSecao.withColor(c.textPrimary),
          ),
          const SizedBox(height: TinoSpace.s4),
          Text(
            'Funciona sem internet.',
            textAlign: TextAlign.center,
            style: TinoType.corpo.withColor(c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Cantos arredondados do visor (traço 4, raio 14, perna 28).
class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 2.0;
    const r = 14.0;
    const leg = 28.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final l = inset, t = inset;
    final rt = size.width - inset, b = size.height - inset;
    Path corner(Offset start, Offset arcStart, Offset arcEnd, Offset end) =>
        Path()
          ..moveTo(start.dx, start.dy)
          ..lineTo(arcStart.dx, arcStart.dy)
          ..arcToPoint(arcEnd, radius: const Radius.circular(r))
          ..lineTo(end.dx, end.dy);
    for (final p in [
      corner(
        Offset(l, t + leg),
        Offset(l, t + r),
        Offset(l + r, t),
        Offset(l + leg, t),
      ),
      corner(
        Offset(rt - leg, t),
        Offset(rt - r, t),
        Offset(rt, t + r),
        Offset(rt, t + leg),
      ),
      corner(
        Offset(rt, b - leg),
        Offset(rt, b - r),
        Offset(rt - r, b),
        Offset(rt - leg, b),
      ),
      corner(
        Offset(l + leg, b),
        Offset(l + r, b),
        Offset(l, b - r),
        Offset(l, b - leg),
      ),
    ]) {
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) => old.color != color;
}

/// Sem compra (Casa-sem-compra): gasto do mês, número de compras e quando
/// foi a última. Abre o Histórico.
class _SpentCard extends StatelessWidget {
  const _SpentCard(this.history);
  final List<FinishedPurchase> history;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final now = DateTime.now();
    final month = lastMonths(history, now, count: 1).single;
    final last = history
        .map((p) => p.finishedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final title = 'Gasto em ${monthName(month.month).toLowerCase()}';
    final detail =
        '${purchaseCount(month.count)} · ${lastPurchaseAgo(last, now)}';
    return TinoPressable(
      key: const ValueKey('month-spent'),
      onPressed: () => context.go('/historico'),
      scale: TinoPressScale.surface,
      semanticLabel:
          '$title: ${month.total.format()}. $detail. Abrir histórico',
      excludeSemantics: true,
      builder: (context, pressed) => AnimatedContainer(
        duration: tinoSurfacePressDuration,
        padding: const EdgeInsets.all(TinoSpace.s16),
        decoration: BoxDecoration(
          color: pressed ? c.surfaceSoft : c.surface,
          borderRadius: BorderRadius.circular(TinoRadius.card),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TinoType.secundario.withColor(c.textSecondary),
                  ),
                  const SizedBox(height: TinoSpace.s4),
                  TinoAmount(
                    month.total.formatAmount(),
                    size: TinoAmountSize.sheet,
                  ),
                  const SizedBox(height: TinoSpace.s4),
                  Text(
                    detail,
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

/// "Próxima compra": orçamento e lista antes de escanear. Sem valor, a linha
/// explica para que serve; com valor, mostra o que foi escolhido.
class _NextPurchase extends ConsumerWidget {
  const _NextPurchase(this.session);
  final ShoppingSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listId = session.listId;
    final list = listId == null ? null : watchActiveList(ref, listId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Próxima compra'),
        const SizedBox(height: TinoSpace.s8),
        TinoCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SetupRow(
                key: const ValueKey('next-budget'),
                icon: TinoIcons.wallet,
                title: 'Orçamento',
                hint: 'Avisa quando chegar perto do limite.',
                value: session.budget?.format(),
                valueIsMoney: true,
                onPressed: () => showBudgetSheet(context),
              ),
              const Divider(indent: 52),
              _SetupRow(
                key: const ValueKey('next-list'),
                icon: TinoIcons.listChecks,
                title: 'Lista',
                hint: 'Cada item escaneado sai dela.',
                value: listId == null
                    ? null
                    : list?.name ??
                          watchListName(ref, listId) ??
                          'Lista em uso',
                onPressed: () => chooseShoppingList(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.value,
    required this.onPressed,
    this.valueIsMoney = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? value;
  final bool valueIsMoney;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final value = this.value;
    final titleStyle = TinoType.corpo
        .withColor(c.textPrimary)
        .weight(FontWeight.w600);
    return TinoPressable(
      onPressed: onPressed,
      scale: TinoPressScale.surface,
      semanticLabel: value == null ? '$title. $hint' : '$title: $value',
      excludeSemantics: true,
      builder: (context, pressed) => AnimatedContainer(
        duration: tinoSurfacePressDuration,
        constraints: BoxConstraints(minHeight: value == null ? 64 : 56),
        padding: const EdgeInsets.symmetric(
          horizontal: TinoSpace.s16,
          vertical: TinoSpace.s12,
        ),
        color: pressed ? c.surfaceSoft : c.surface,
        child: Row(
          children: [
            Icon(icon, size: TinoSize.icon, color: c.textPrimary),
            const SizedBox(width: TinoSpace.s12),
            Expanded(
              child: value == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: titleStyle),
                        Text(
                          hint,
                          style: TinoType.secundario.withColor(c.textSecondary),
                        ),
                      ],
                    )
                  : Text(title, style: titleStyle),
            ),
            if (value != null) ...[
              const SizedBox(width: TinoSpace.s12),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: valueIsMoney
                      ? TinoType.preco.withColor(c.textPrimary)
                      : TinoType.corpo.withColor(c.textSecondary),
                ),
              ),
            ],
            const SizedBox(width: TinoSpace.s4),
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
