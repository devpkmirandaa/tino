import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../application/shopping_controller.dart';
import '../domain/cart.dart';
import 'cart_item_row.dart';
import 'purchase_saved.dart';

/// Item tirado do carrinho e a posição que ele ocupava, para desfazer.
typedef RemovedItem = ({CartItem item, int index});

/// M8 no Comprar: [leaving] são as linhas que ainda fazem a saída;
/// [undo] é o último item tirado, com o aviso "X saiu do carrinho".
typedef CartRemovalState = ({List<RemovedItem> leaving, RemovedItem? undo});

final cartRemovalProvider = NotifierProvider<CartRemoval, CartRemovalState>(
  CartRemoval.new,
);

class CartRemoval extends Notifier<CartRemovalState> {
  /// Quanto tempo o aviso fica na tela.
  static const undoWindow = Duration(seconds: 4);

  Timer? _timer;

  @override
  CartRemovalState build() {
    ref.onDispose(() => _timer?.cancel());
    return (leaving: const [], undo: null);
  }

  /// Tira o item do carrinho na hora (o total já muda) e abre o desfazer.
  /// [animate] falso: a linha já saiu da tela por conta própria (deslizar
  /// pra tirar), então não refaz a saída.
  void remove(String id, {bool animate = true}) {
    final items = ref.read(shoppingProvider).value?.cart.items ?? const [];
    final index = items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    final removed = (item: items[index], index: index);
    ref.read(shoppingProvider.notifier).remove(id);
    // Um aviso por vez: o de compra guardada sai.
    ref.read(purchaseSavedProvider.notifier).dismiss();
    state = (
      leaving: animate ? [...state.leaving, removed] : state.leaving,
      undo: removed,
    );
    _timer?.cancel();
    _timer = Timer(undoWindow, dismiss);
  }

  /// Põe o item de volta onde estava.
  void undo() {
    final removed = state.undo;
    if (removed == null) return;
    _timer?.cancel();
    final notifier = ref.read(shoppingProvider.notifier);
    final cart = ref.read(shoppingProvider).value?.cart ?? const Cart();
    notifier.setCart(cart.restore(removed.item, removed.index));
    state = (
      leaving: [
        for (final l in state.leaving)
          if (l.item.id != removed.item.id) l,
      ],
      undo: null,
    );
  }

  void dismiss() {
    _timer?.cancel();
    state = (leaving: state.leaving, undo: null);
  }

  /// A linha terminou a saída.
  void settle(String id) => state = (
    leaving: [
      for (final l in state.leaving)
        if (l.item.id != id) l,
    ],
    undo: state.undo,
  );
}

/// M8 · linha saindo: x 0 → −80 e opacidade → 0, depois a altura fecha com
/// `cartao`. Movimento reduzido: só opacidade, 150 ms.
class CartRowExit extends StatefulWidget {
  const CartRowExit({super.key, required this.onDone, required this.child});
  final VoidCallback onDone;
  final Widget child;

  @override
  State<CartRowExit> createState() => _CartRowExitState();
}

class _CartRowExitState extends State<CartRowExit>
    with TickerProviderStateMixin {
  late final _slide = AnimationController.unbounded(vsync: this);
  late final _height = AnimationController.unbounded(vsync: this, value: 1);
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run();
  }

  Future<void> _run() async {
    if (TinoMotion.reduced(context)) {
      await _slide.animateTo(1, duration: TinoMotion.reducedFade);
      _height.value = 0;
    } else {
      await _slide.animateWith(TinoMotion.spring(TinoSprings.cartao, 0, 1));
      await _height.animateWith(TinoMotion.spring(TinoSprings.cartao, 1, 0));
    }
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _slide.dispose();
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = TinoMotion.reduced(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_slide, _height]),
            child: widget.child,
            builder: (context, child) {
              final p = _slide.value.clamp(0.0, 1.0);
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: _height.value.clamp(0.0, 1.0),
                  child: Opacity(
                    opacity: 1 - p,
                    child: Transform.translate(
                      offset: Offset(reduced ? 0 : -80 * _slide.value, 0),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Deslizar pra esquerda tira o item (Casa-momento-tirado): por trás aparece
/// `danger-soft` com a lixeira e "Tirar" em `danger-text` numa faixa de 96.
/// Passar de 40% da largura tira; o aviso oferece desfazer.
class CartRowSwipe extends ConsumerWidget {
  const CartRowSwipe({super.key, required this.item, required this.child});
  final CartItem item;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    return Dismissible(
      key: ValueKey('swipe-${item.id}'),
      direction: DismissDirection.endToStart,
      // Sem a animação de fechar a altura: o item sai do carrinho assim que
      // o deslize termina, para o total e o Finalizar não verem um item
      // que já sumiu da tela.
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
                Text('Tirar', style: TinoType.rotulo.withColor(c.dangerText)),
              ],
            ),
          ),
        ),
      ),
      onDismissed: (_) => ref
          .read(cartRemovalProvider.notifier)
          .remove(item.id, animate: false),
      child: child,
    );
  }
}

/// Aviso "Frango saiu do carrinho · Desfazer" (M8), por 4 s.
class CartUndoToast extends ConsumerWidget {
  const CartUndoToast({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final undo = ref.watch(cartRemovalProvider.select((s) => s.undo));
    final name = undo == null || undo.item.unnamed
        ? 'Item'
        : cartItemName(undo.item);
    final message = '$name saiu do carrinho';
    return TinoToastPresenter(
      announcement: undo == null ? null : '$message.',
      toast: undo == null
          ? null
          : TinoToast(
              key: ValueKey('cart-undo-toast-${undo.item.id}'),
              message: message,
              actionLabel: 'Desfazer',
              actionIcon: TinoIcons.undo2,
              actionKey: const ValueKey('cart-undo'),
              onAction: ref.read(cartRemovalProvider.notifier).undo,
            ),
    );
  }
}
