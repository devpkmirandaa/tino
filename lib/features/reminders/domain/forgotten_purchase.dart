import '../../history/domain/history_summary.dart';
import '../../shopping/domain/cart.dart';

/// Compra esquecida (design/telas/Notif-celular.dc.html): o aviso sai 3
/// horas depois da última mudança no carrinho; cada mudança empurra o prazo.
const forgottenAfter = Duration(hours: 3);

/// "Compra aberta" / "R$ 87,40 em 12 itens. Já passou no caixa?"; nulo com o
/// carrinho vazio, quando não há o que lembrar.
({String title, String body})? forgottenPurchaseText(Cart cart) {
  if (cart.items.isEmpty) return null;
  return (
    title: 'Compra aberta',
    body:
        '${cart.total.format()} em ${itemCount(cart.items.length)}. '
        'Já passou no caixa?',
  );
}
