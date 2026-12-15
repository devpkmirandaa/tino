import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../application/lists_providers.dart';
import '../domain/category_suggester.dart';
import '../domain/frequent_items.dart';
import '../domain/shopping_list.dart';
import 'list_removal.dart';
import 'lists_sheets.dart';
import 'organize_sheet.dart';

/// Lista aberta (design/telas/Lista.dc.html, Lista-adicionando, Lista-vazia
/// e Lista-momento-excluido): progresso, "Faltam N" e as categorias num
/// bloco só; os já pegos recolhidos no fim. A caixa marca; tocar no resto
/// da linha edita; deslizar pro lado exclui, com Desfazer. Campo e
/// sugestões fixos embaixo.
class ListDetailPage extends ConsumerStatefulWidget {
  const ListDetailPage({super.key, required this.id});
  final int id;

  @override
  ConsumerState<ListDetailPage> createState() => _ListDetailPageState();
}

class _ListDetailPageState extends ConsumerState<ListDetailPage> {
  final _add = TextEditingController();
  final _addFocus = FocusNode();

  /// Ordem manual arrastada, até o banco devolver a mesma ordem.
  List<ListItem>? _dragged;

  /// "No carrinho" aberto (recolhido por padrão).
  bool _cartOpen = false;

  int get _id => widget.id;

  @override
  void dispose() {
    _add.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  /// Categoria sugerida pelo nome e quantidade 1.
  Future<void> _addNamed(String name) => ref
      .read(listsActionsProvider)
      .addItem(
        _id,
        name: name,
        category: suggestCategory(
          name,
          learned: ref.read(learnedCategoriesProvider).value ?? const {},
        ),
      );

  /// Tecla de confirmar ou botão "Adicionar": adiciona, limpa o campo e o
  /// teclado continua aberto para o próximo item.
  Future<void> _addFromField() async {
    final name = _add.text.trim();
    _keepKeyboard();
    if (name.isEmpty) return;
    _add.clear();
    await _addNamed(name);
    _keepKeyboard();
  }

  /// O campo não perde o foco na tecla de confirmar (onEditingComplete),
  /// mas há teclados que se fecham sozinhos nela (Moto G54): o campo pede o
  /// foco de volta e reabre o teclado.
  void _keepKeyboard() {
    if (!mounted) return;
    if (!_addFocus.hasFocus) _addFocus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  /// Sugestão: adiciona e limpa o que estava digitado.
  Future<void> _addFrequent(String name) async {
    _add.clear();
    await _addNamed(name);
  }

  /// [to] já descontado o item retirado (`onReorderItem`).
  Future<void> _reorder(List<ListItem> items, int from, int to) async {
    final next = [...items];
    next.insert(to, next.removeAt(from));
    setState(() => _dragged = next);
    await ref.read(listsActionsProvider).reorderItems(_id, [
      for (final i in next) i.id,
    ]);
    await ref.read(listItemsProvider(_id).future);
    if (mounted) setState(() => _dragged = null);
  }

  void _remove(ListItem item) =>
      ref.read(listRemovalProvider.notifier).remove(_id, item);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final list = ref.watch(listProvider(_id));
    // O item que acabou de sair some na hora, antes de o banco responder:
    // o deslize não pode deixar a linha na tela.
    final removed = ref.watch(listRemovalProvider);
    final items = <ListItem>[
      for (final i in ref.watch(listItemsProvider(_id)).value ?? const [])
        if (removed == null || removed.item.id != i.id) i,
    ];
    // Carrega as categorias aprendidas antes de adicionar pelo campo.
    ref.watch(learnedCategoriesProvider);
    final linked = ref.watch(shoppingProvider).value?.listId == _id;
    final past = ref.watch(pastPurchasesProvider).value ?? const [];
    final info = list.value;
    if (info == null) {
      return Center(
        child: list.isLoading
            ? const SizedBox.shrink()
            : Text(
                'Lista não encontrada.',
                style: TinoType.corpo.withColor(c.textPrimary),
              ),
      );
    }
    final (:pending, :done) = splitDone(items);
    final manual = info.order == ListOrder.manual;
    final sections = arrangeList(
      pending,
      info.order,
      categoryOrder: info.categoryOrder,
    );
    final inCart = [
      for (final s in arrangeList(
        done,
        info.order,
        categoryOrder: info.categoryOrder,
      ))
        ...s.items,
    ];
    final manualItems = _dragged ?? sections.firstOrNull?.items ?? const [];
    const gutter = EdgeInsets.symmetric(horizontal: TinoSpace.s16);
    final cart = inCart.isEmpty
        ? null
        : _CartFold(
            listId: _id,
            items: inCart,
            open: _cartOpen,
            onToggle: () => setState(() => _cartOpen = !_cartOpen),
            onRemove: _remove,
          );

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  TinoSpace.s16,
                  TinoSpace.s8,
                  TinoSpace.s16,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: _Header(
                    info: info,
                    onMore: () =>
                        showListOptionsSheet(context, ref, list: info),
                  ),
                ),
              ),
              if (items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyList(),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    TinoSpace.s16,
                    TinoSpace.s16,
                    TinoSpace.s16,
                    TinoSpace.s12,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Progress(
                          done: done.length,
                          total: items.length,
                          linked: linked,
                        ),
                        const SizedBox(height: TinoSpace.s12),
                        _Toolbar(
                          missing: pending.length,
                          order: info.order,
                          onOrganize: () => showOrganizeSheet(
                            context,
                            list: info,
                            items: items,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (pending.isEmpty)
                  SliverPadding(
                    padding: gutter,
                    sliver: SliverToBoxAdapter(
                      child: _Block(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(TinoSpace.s16),
                            child: Text(
                              'Tudo no carrinho.',
                              style: TinoType.corpo.withColor(c.textSecondary),
                            ),
                          ),
                          if (cart != null) ...[_divider(c, 0), cart],
                        ],
                      ),
                    ),
                  )
                else if (manual) ...[
                  SliverPadding(
                    padding: gutter,
                    sliver: SliverReorderableList(
                      itemCount: manualItems.length,
                      onReorderItem: (from, to) =>
                          _reorder(manualItems, from, to),
                      itemBuilder: (context, i) {
                        final item = manualItems[i];
                        return _ManualRow(
                          key: ValueKey('list-item-${item.id}'),
                          index: i,
                          first: i == 0,
                          last: i == manualItems.length - 1 && cart == null,
                          divider: i > 0,
                          child: _SwipeToRemove(
                            item: item,
                            onRemove: _remove,
                            child: _ItemRow(
                              listId: _id,
                              item: item,
                              handle: ReorderableDragStartListener(
                                index: i,
                                child: _Grip(name: item.name),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (cart != null)
                    SliverPadding(
                      padding: gutter,
                      sliver: SliverToBoxAdapter(
                        child: _Block(
                          top: false,
                          children: [_divider(c, 0), cart],
                        ),
                      ),
                    ),
                ] else
                  SliverPadding(
                    padding: gutter,
                    sliver: SliverToBoxAdapter(
                      child: _Block(
                        children: [
                          for (final (s, section) in sections.indexed) ...[
                            if (section.category case final category?)
                              _SectionLabel(category.label, first: s == 0),
                            for (final (i, item) in section.items.indexed) ...[
                              if (i > 0) _divider(c, _ItemRow.textInset),
                              _SwipeToRemove(
                                item: item,
                                onRemove: _remove,
                                child: _ItemRow(
                                  key: ValueKey('list-item-${item.id}'),
                                  listId: _id,
                                  item: item,
                                ),
                              ),
                            ],
                          ],
                          if (cart != null) ...[_divider(c, 0), cart],
                        ],
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: TinoSpace.s16),
                ),
              ],
            ],
          ),
        ),
        ListUndoToast(listId: _id),
        // Só o painel acompanha o que é digitado.
        ValueListenableBuilder(
          valueListenable: _add,
          builder: (context, value, _) {
            final typed = value.text.trim();
            final typing = typed.isNotEmpty;
            return _BottomPanel(
              field: TinoInput(
                key: const ValueKey('add-list-item'),
                hint: 'Adicionar item',
                height: 56,
                leading: typing ? null : TinoIcons.plus,
                controller: _add,
                focusNode: _addFocus,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onEditingComplete: _addFromField,
                trailing: _AddPill(visible: typing, onPressed: _addFromField),
              ),
              category: typing
                  ? suggestCategory(
                      typed,
                      learned:
                          ref.read(learnedCategoriesProvider).value ?? const {},
                    )
                  : null,
              frequent: frequentItems(past, items, query: typed),
              onFrequent: _addFrequent,
            );
          },
        ),
      ],
    );
  }
}

Widget _divider(TinoColorScheme c, double indent) =>
    Divider(height: 1, thickness: 1, indent: indent, color: c.border);

/// Cabeçalho: voltar, nome 28/800 e mais opções.
class _Header extends StatelessWidget {
  const _Header({required this.info, required this.onMore});
  final ShoppingListInfo info;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Row(
      children: [
        Transform.translate(
          offset: const Offset(-TinoSpace.s12, 0),
          child: TinoIconButton(
            key: const ValueKey('list-back'),
            icon: TinoIcons.chevronLeft,
            semanticLabel: 'Voltar às listas',
            onPressed: () => context.go('/listas'),
          ),
        ),
        Expanded(
          child: Transform.translate(
            offset: const Offset(-TinoSpace.s8, 0),
            child: Semantics(
              header: true,
              child: Text(
                info.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TinoType.tituloTela.withColor(c.textPrimary),
              ),
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(TinoSpace.s12, 0),
          child: TinoIconButton(
            key: const ValueKey('list-more'),
            icon: TinoIcons.ellipsisVertical,
            semanticLabel: 'Mais opções da lista',
            muted: true,
            onPressed: onMore,
          ),
        ),
      ],
    );
  }
}

/// Lista nova (Lista-vazia): uma frase só; o campo já está à mão embaixo.
class _EmptyList extends StatelessWidget {
  const _EmptyList();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(TinoIcons.listChecks, size: 40, color: c.textSecondary),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Lista vazia',
              textAlign: TextAlign.center,
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Os itens se organizam por categoria sozinhos.',
              textAlign: TextAlign.center,
              style: TinoType.corpo.withColor(c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// "2 de 6 no carrinho" com a barra de 12. Em uso na compra: cartão
/// `info-soft` com "Em uso"; fora dela, cartão `surface`.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.done,
    required this.total,
    required this.linked,
  });
  final int done;
  final int total;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final ink = linked ? c.infoSoftText : c.textPrimary;
    return Container(
      padding: const EdgeInsets.all(TinoSpace.s16),
      decoration: BoxDecoration(
        color: linked ? c.infoSoft : c.surface,
        borderRadius: BorderRadius.circular(TinoRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  '$done de $total no carrinho',
                  style: TinoType.corpo
                      .withColor(ink)
                      .weight(FontWeight.w700)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
              if (linked)
                Text(
                  'Em uso',
                  key: const ValueKey('list-linked'),
                  style: TinoType.rotulo.withColor(ink),
                ),
            ],
          ),
          const SizedBox(height: TinoSpace.s8),
          TinoProgressBar(
            value: total == 0 ? 0 : done / total,
            haptics: false,
            color: linked ? c.info : null,
            trackColor: linked ? c.surface : null,
            semanticLabel: 'Itens no carrinho',
          ),
        ],
      ),
    );
  }
}

/// "Faltam N" 17/700 à esquerda; a ordem ("Por categoria") à direita, que
/// abre Organizar lista.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.missing,
    required this.order,
    required this.onOrganize,
  });
  final int missing;
  final ListOrder order;
  final VoidCallback onOrganize;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: TinoSpace.s4),
            child: Text(
              'Faltam $missing',
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(TinoSpace.s4, 0),
          child: TinoPressable(
            key: const ValueKey('list-organize'),
            onPressed: onOrganize,
            semanticLabel: 'Ordem: ${order.label.toLowerCase()}. Mudar',
            excludeSemantics: true,
            builder: (context, pressed) => Container(
              height: TinoSize.touchTarget,
              padding: const EdgeInsets.only(
                left: TinoSpace.s12,
                right: TinoSpace.s4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    order.label,
                    style: TinoType.secundario
                        .withColor(c.textSecondary)
                        .weight(FontWeight.w600),
                  ),
                  const SizedBox(width: TinoSpace.s4),
                  Icon(
                    TinoIcons.chevronDown,
                    size: TinoSize.iconCompact,
                    color: c.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bloco `surface` de raio 24. [top] falso: só os cantos de baixo (segue
/// as linhas da ordem manual).
class _Block extends StatelessWidget {
  const _Block({required this.children, this.top = true});
  final List<Widget> children;
  final bool top;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(TinoRadius.card);
    final radius = BorderRadius.vertical(top: top ? r : Radius.zero, bottom: r);
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: context.tino.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// Rótulo da categoria 11/600, 16 acima na primeira e 20 nas outras.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.first});
  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      TinoSpace.s16,
      first ? TinoSpace.s16 : TinoSpace.s20,
      TinoSpace.s16,
      TinoSpace.s4,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TinoType.rotulo.withColor(context.tino.textSecondary),
      ),
    ),
  );
}

/// Linha na ordem manual: o bloco é montado linha a linha (a primeira e a
/// última arredondadas) para cada uma poder ser arrastada.
class _ManualRow extends StatelessWidget {
  const _ManualRow({
    super.key,
    required this.index,
    required this.first,
    required this.last,
    required this.divider,
    required this.child,
  });
  final int index;
  final bool first;
  final bool last;
  final bool divider;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    const r = Radius.circular(TinoRadius.card);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: first ? r : Radius.zero,
        bottom: last ? r : Radius.zero,
      ),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          children: [if (divider) _divider(c, _ItemRow.textInset), child],
        ),
      ),
    );
  }
}

/// Alça de arrastar (drag_indicator), toque 48.
class _Grip extends StatelessWidget {
  const _Grip({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mover $name',
    button: true,
    child: SizedBox.square(
      dimension: TinoSize.touchTarget,
      child: Icon(
        TinoIcons.gripVertical,
        size: TinoSize.icon,
        color: context.tino.textSecondary,
      ),
    ),
  );
}

/// Deslizar pra esquerda exclui (Lista-momento-excluido): por trás aparece
/// `danger-soft` com a lixeira; o aviso oferece desfazer.
class _SwipeToRemove extends StatelessWidget {
  const _SwipeToRemove({
    required this.item,
    required this.onRemove,
    required this.child,
  });
  final ListItem item;
  final ValueChanged<ListItem> onRemove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Dismissible(
      key: ValueKey('list-swipe-${item.id}'),
      direction: DismissDirection.endToStart,
      // A linha some da lista assim que o deslize termina.
      resizeDuration: null,
      background: const SizedBox.shrink(),
      secondaryBackground: ColoredBox(
        color: c.dangerSoft,
        child: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: 96,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  TinoIcons.trash2,
                  size: TinoSize.icon,
                  color: c.dangerText,
                ),
                const SizedBox(height: TinoSpace.s2),
                Text('Excluir', style: TinoType.rotulo.withColor(c.dangerText)),
              ],
            ),
          ),
        ),
      ),
      onDismissed: (_) => onRemove(item),
      child: child,
    );
  }
}

/// Linha de 64: caixa numa faixa de toque de 56 à esquerda, na altura toda
/// da linha; o resto da linha edita o
/// item (nome 15/500, apoio 13/500). Marcar mostra o check (M12) e só
/// então o item muda de seção.
class _ItemRow extends ConsumerStatefulWidget {
  const _ItemRow({
    super.key,
    required this.listId,
    required this.item,
    this.handle,
  });
  final int listId;
  final ListItem item;
  final Widget? handle;

  /// Onde o texto começa (fim da faixa do check): divisórias entre itens.
  static const textInset = 56.0;

  static const _minHeight = 64.0;

  @override
  ConsumerState<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends ConsumerState<_ItemRow> {
  /// Estado mostrado enquanto o check anima, antes de gravar.
  bool? _shown;

  static const _beforeMove = Duration(milliseconds: 300);

  Future<void> _toggle() async {
    if (_shown != null) return;
    final next = !widget.item.done;
    setState(() => _shown = next);
    if (!TinoMotion.reduced(context)) await Future<void>.delayed(_beforeMove);
    await ref
        .read(listsActionsProvider)
        .setDone(widget.listId, widget.item.id, next);
    if (mounted) setState(() => _shown = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final item = widget.item;
    final done = _shown ?? item.done;
    final detail = itemDetail(item);
    return ColoredBox(
      color: c.surface,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Faixa de toque do check: toda a altura da linha e da borda até
            // onde o texto começa; a caixa fica no mesmo lugar.
            Semantics(
              checked: done,
              label: '${item.name} no carrinho',
              child: GestureDetector(
                key: ValueKey('list-check-${item.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: SizedBox(
                  width: _ItemRow.textInset,
                  child: Center(child: _Check(done: done)),
                ),
              ),
            ),
            Expanded(
              child: TinoPressable(
                key: ValueKey('list-edit-${item.id}'),
                scale: TinoPressScale.surface,
                semanticLabel: detail == null
                    ? 'Editar ${item.name}'
                    : 'Editar ${item.name}, $detail',
                excludeSemantics: true,
                onPressed: () => showListItemSheet(
                  context,
                  listId: widget.listId,
                  item: item,
                ),
                builder: (context, pressed) => ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: _ItemRow._minHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      0,
                      TinoSpace.s12,
                      widget.handle == null ? TinoSpace.s16 : 0,
                      TinoSpace.s12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 150),
                          style: TinoType.corpo.withColor(
                            done ? c.textSecondary : c.textPrimary,
                          ),
                          child: Text(item.name),
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            style: TinoType.secundario.withColor(
                              c.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ?widget.handle,
          ],
        ),
      ),
    );
  }
}

/// Caixa 24: vazia em `text-secondary`; marcada preenchida em `action`,
/// entrando com escala 0,5 → 1 (`confirmacao`).
class _Check extends StatefulWidget {
  const _Check({required this.done});
  final bool done;

  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(_Check old) {
    super.didUpdateWidget(old);
    if (widget.done == old.done) return;
    if (!widget.done || TinoMotion.reduced(context)) {
      _scale.value = 1;
    } else {
      _scale.animateWith(TinoMotion.spring(TinoSprings.confirmacao, 0.5, 1));
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final done = widget.done;
    return AnimatedBuilder(
      animation: _scale,
      builder: (context, child) =>
          Transform.scale(scale: _scale.value, child: child),
      child: Icon(
        done ? TinoIcons.boxOn : TinoIcons.boxOff,
        fill: done ? 1 : 0,
        size: TinoSize.icon,
        color: done ? c.action : c.textSecondary,
      ),
    );
  }
}

/// "No carrinho · N" no fim do bloco (min. 56), recolhido por padrão; aberto,
/// mostra os já pegos.
class _CartFold extends StatelessWidget {
  const _CartFold({
    required this.listId,
    required this.items,
    required this.open,
    required this.onToggle,
    required this.onRemove,
  });
  final int listId;
  final List<ListItem> items;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<ListItem> onRemove;

  static const _minHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: open,
          child: TinoPressable(
            key: const ValueKey('list-cart-toggle'),
            scale: TinoPressScale.surface,
            semanticLabel: 'No carrinho, ${items.length}',
            excludeSemantics: true,
            onPressed: onToggle,
            builder: (context, pressed) => Container(
              constraints: const BoxConstraints(minHeight: _minHeight),
              padding: const EdgeInsets.only(
                left: TinoSpace.s16,
                right: TinoSpace.s12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No carrinho · ${items.length}',
                      style: TinoType.corpo
                          .withColor(c.textSecondary)
                          .weight(FontWeight.w600),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: TinoMotion.reduced(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: Icon(
                      TinoIcons.chevronDown,
                      size: TinoSize.iconCompact,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          for (final item in items) ...[
            _divider(c, _ItemRow.textInset),
            _SwipeToRemove(
              item: item,
              onRemove: onRemove,
              child: _ItemRow(
                key: ValueKey('list-item-${item.id}'),
                listId: listId,
                item: item,
              ),
            ),
          ],
      ],
    );
  }
}

/// Painel fixo (Lista): fundo `surface`, raio superior 28; campo de 56 e
/// sugestões. Enquanto digita: "Vai pra Mercearia" e nomes parecidos.
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.field,
    required this.category,
    required this.frequent,
    required this.onFrequent,
  });
  final Widget field;

  /// Categoria sugerida enquanto há texto ("Vai pra Mercearia").
  final ItemCategory? category;
  final List<String> frequent;
  final ValueChanged<String> onFrequent;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final inset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s16,
        TinoSpace.s16,
        inset > 0 ? inset + TinoSpace.s16 : TinoSpace.s32,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TinoRadius.panel),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          if (category case final category?) ...[
            const SizedBox(height: TinoSpace.s8),
            Padding(
              padding: const EdgeInsets.only(left: TinoSpace.s4),
              child: Text(
                'Vai pra ${category.label}',
                key: const ValueKey('list-add-category'),
                style: TinoType.secundario.withColor(c.textSecondary),
              ),
            ),
          ],
          if (frequent.isNotEmpty) ...[
            const SizedBox(height: TinoSpace.s12),
            Semantics(
              label: 'Sugestões',
              container: true,
              child: SingleChildScrollView(
                key: const ValueKey('list-frequent'),
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final (i, name) in frequent.indexed) ...[
                      if (i > 0) const SizedBox(width: TinoSpace.s8),
                      _FrequentChip(
                        name: name,
                        onPressed: () => onFrequent(name),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Adicionar" dentro do campo (Lista-adicionando): pílula de 40 (toque 48)
/// em `action`, 15/700 `on-action`. Entra e sai com opacidade (150 ms) e
/// escala 0,8 → 1 na mola `selecao`; sem texto, some.
class _AddPill extends StatefulWidget {
  const _AddPill({required this.visible, required this.onPressed});
  final bool visible;
  final VoidCallback onPressed;

  @override
  State<_AddPill> createState() => _AddPillState();
}

class _AddPillState extends State<_AddPill> with TickerProviderStateMixin {
  static const _hidden = 0.8;

  late final _scale = AnimationController.unbounded(
    vsync: this,
    value: widget.visible ? 1 : _hidden,
  );
  late final _fade = AnimationController(
    vsync: this,
    duration: TinoMotion.reducedFade,
    value: widget.visible ? 1 : 0,
  );

  @override
  void didUpdateWidget(_AddPill old) {
    super.didUpdateWidget(old);
    if (widget.visible == old.visible) return;
    final to = widget.visible ? 1.0 : _hidden;
    if (widget.visible) {
      _fade.forward();
    } else {
      _fade.reverse();
    }
    if (TinoMotion.reduced(context)) {
      _scale.value = to;
    } else {
      _scale.animateWith(
        TinoMotion.spring(
          TinoSprings.selecao,
          _scale.value,
          to,
          _scale.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final pill = TinoPressable(
      key: const ValueKey('add-list-item-button'),
      onPressed: widget.visible ? widget.onPressed : null,
      semanticLabel: 'Adicionar',
      excludeSemantics: true,
      builder: (context, pressed) => Padding(
        padding: const EdgeInsets.fromLTRB(
          TinoSpace.s8,
          TinoSpace.s4,
          TinoSpace.s8,
          TinoSpace.s4,
        ),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s16),
          decoration: BoxDecoration(
            color: pressed ? c.actionPressed : c.action,
            borderRadius: BorderRadius.circular(TinoRadius.pill),
          ),
          // Largura do texto: sem isto a pílula ocupava o campo inteiro.
          child: Center(
            widthFactor: 1,
            child: Text(
              'Adicionar',
              style: TinoType.corpo
                  .withColor(c.onAction)
                  .weight(FontWeight.w700),
            ),
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_scale, _fade]),
      child: pill,
      builder: (context, child) {
        if (_fade.value == 0) return const SizedBox.shrink();
        return Opacity(
          opacity: TinoCurves.easeOut.transform(_fade.value),
          child: Transform.scale(scale: _scale.value, child: child),
        );
      },
    );
  }
}

/// Sugestão: pílula de 40 (toque 48) `surface-soft`, + 18 e nome 13/600.
class _FrequentChip extends StatelessWidget {
  const _FrequentChip({required this.name, required this.onPressed});
  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      key: ValueKey('frequent-$name'),
      onPressed: onPressed,
      semanticLabel: 'Adicionar $name',
      excludeSemantics: true,
      builder: (context, pressed) => Padding(
        padding: const EdgeInsets.symmetric(vertical: TinoSpace.s4),
        child: Container(
          height: 40,
          padding: const EdgeInsets.only(
            left: TinoSpace.s12,
            right: TinoSpace.s16,
          ),
          decoration: BoxDecoration(
            color: pressed ? c.border : c.surfaceSoft,
            borderRadius: BorderRadius.circular(TinoRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(TinoIcons.plus, size: 18, color: c.textPrimary),
              const SizedBox(width: TinoSpace.s4),
              Text(
                name,
                style: TinoType.secundario
                    .withColor(c.textPrimary)
                    .weight(FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
