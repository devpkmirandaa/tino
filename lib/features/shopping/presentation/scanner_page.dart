import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/tino_haptics.dart';
import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../settings/data/lab_mode.dart';
import '../../settings/data/settings_preferences.dart';
import '../application/scan_reader.dart';
import '../application/shopping_controller.dart';
import '../domain/budget.dart';
import '../domain/bulk_price.dart';
import '../domain/cart.dart';
import '../domain/money.dart';
import '../domain/no_read_clock.dart';
import '../domain/scan_add.dart';
import '../domain/tag_reader.dart';
import '../../lists/application/list_shopping_link.dart';
import '../../lists/application/lists_providers.dart';
import 'cart_entrance.dart';
import 'item_detail_sheet.dart';

/// Resultado do scanner: leitura para completar, pedido para digitar ou
/// item do carrinho para corrigir.
sealed class ScanResult {
  const ScanResult();
}

/// Leitura que precisa de peso, nome ou correção antes de entrar.
final class ScanRead extends ScanResult {
  const ScanRead(this.reading);
  final TagReading reading;
}

final class ScanTypeInstead extends ScanResult {
  const ScanTypeInstead();
}

/// Item que entrou pelo scanner e o usuário quer corrigir.
final class ScanEdit extends ScanResult {
  const ScanEdit(this.itemId);
  final String itemId;
}

/// O sistema negou a câmera: o Comprar mostra a folha 15.
final class ScanCameraDenied extends ScanResult {
  const ScanCameraDenied();
}

/// O que a folha mostra; [none] é o scanner mirando, sem folha (2a).
enum _Sheet { none, reading, found, added, conflict, noRead, error }

/// Temas da folha, que segue o sistema; câmera e topo ficam escuros.
final _sheetThemes = {for (final b in Brightness.values) b: buildTinoTheme(b)};

/// M3b: a folha troca de conteúdo 80 ms depois do travamento.
const _swapDelay = Duration(milliseconds: 80);

/// Espera depois do travamento antes de adicionar sozinho: nome, atacado e
/// mínimo podem chegar uns quadros depois do preço.
const _settle = Duration(milliseconds: 300);

/// Altura da folha mudando de conteúdo (mola `cartao`).
const _sizeDuration = Duration(milliseconds: 600);
final _sizeCurve = TinoSpringCurve(TinoSprings.cartao, _sizeDuration);

/// Tela do scanner (design/telas/Scanner-mirando, -lendo, -lido, -confirmar
/// e os momentos lanterna, outro preço, atacado e não leu): câmera, pílula do carrinho e botões sempre escuros; folha na
/// aparência escolhida em Ajustes. A leitura (câmera, OCR, votação) fica em
/// [ScanReader]; aqui a interface e a adição: item por unidade com nome lido
/// entra sozinho ao travar, se a chave de Ajustes estiver ligada.
class ScannerPage extends ConsumerStatefulWidget {
  const ScannerPage({super.key});

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage>
    with TickerProviderStateMixin {
  late final ScanReader _reader;
  var _quantity = 1;

  /// Travamentos de preço novos; cada um dispara o M3a no visor.
  var _locks = 0;
  Money? _lockedPrice;

  // Última adição: aplicada ([_applied]) ou esperando a escolha do conflito.
  final _guard = RepeatGuard();
  ScanAdd? _scan;
  TagReading? _scanReading;
  ScanAddResult? _applied;

  /// Varejo ou atacado tocado na mão, na etiqueta em leitura e no item que
  /// acabou de entrar. Nulo: segue a quantidade ([priceModeFor]).
  PriceMode? _manual;
  PriceMode? _addedManual;
  var _scanLock = 0;

  // Adição automática agendada para este travamento.
  Timer? _autoTimer;
  var _autoFor = -1;

  /// Folha de editar aberta por cima: nada entra sozinho por trás dela.
  var _editing = false;

  bool get _conflictPending => _scan != null && _applied == null;

  // M2: pílula do topo desce de −16 e aparece, 140 ms depois de abrir.
  late final _topY = AnimationController.unbounded(vsync: this);
  late final _topFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _topTimer;
  var _entered = false;

  // 03c: tempo sem nenhum preço; a mensagem aparece numa folha.
  final _noRead = NoReadClock();
  Timer? _noReadTick;
  var _showNoRead = false;
  var _hadCamera = false;
  var _leaving = false;

  @override
  void initState() {
    super.initState();
    _reader = ScanReader(
      labMode: ref.read(labModeProvider.future),
      onChanged: _onReading,
    )..addListener(_rebuild);
    _noReadTick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_showNoRead && _searching && _noRead.isDue(DateTime.now())) {
        setState(() => _showNoRead = true);
        // Não leu: vibração leve duas vezes (o padrão de aviso).
        if (ref.read(vibrateOnReadProvider).value ?? true) {
          TinoHaptics.warning();
        }
      }
    });
  }

  /// Mirando, sem item na folha: só aí o 03c pode aparecer.
  bool get _searching =>
      _reader.camera != null &&
      _reader.error == null &&
      _reader.stable == null &&
      _scan == null;

  /// Volta a contar os 8 s sem leitura e tira o 03c.
  void _restartNoRead() {
    _noRead.restart(DateTime.now());
    _showNoRead = false;
  }

  /// Fechar ou arrastar a folha "não leu" pra baixo: volta a mirar.
  void _keepAiming() => setState(_restartNoRead);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _entered = true;
    if (TinoMotion.reduced(context)) {
      _topFade.value = 1;
      return;
    }
    _topY.value = -16;
    _topTimer = Timer(const Duration(milliseconds: 140), () {
      _topFade.forward();
      _topY.animateWith(TinoMotion.spring(TinoSprings.cartao, -16, 0));
    });
  }

  void _rebuild() {
    if (_reader.cameraDenied) {
      if (_leaving) return;
      _leaving = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop(const ScanCameraDenied());
      });
      return;
    }
    final camera = _reader.camera != null;
    if (camera && !_hadCamera) _restartNoRead();
    if (!camera) _noRead.stop();
    _hadCamera = camera;
    // Qualquer preço na tela, mesmo provisório, conta como leitura.
    if (_reader.provisional != null || _reader.stable != null) {
      _restartNoRead();
    }
    setState(() {});
  }

  /// Leitura confirmada mudou; o rebuild vem logo depois, pelo ouvinte.
  void _onReading(TagReading? stable) {
    // Mínimo digitado vale só para a etiqueta em que foi digitado.
    if (stable?.price != _minFor) {
      _manualMin = null;
      _minFor = stable?.price;
    }
    final price = stable?.price;
    // Sem háptico aqui: a vibração desfoca a câmera e o giroscópio a conta
    // como movimento. Só vibra quando o item entra no carrinho.
    if (price != null && price != _lockedPrice) {
      _locks++;
      _manual = null;
    }
    if (stable != null) _quantity = _startQuantity(_withMin(stable));
    _lockedPrice = price;
    _scheduleAuto();
  }

  /// Por unidade e com nome lido: dá para adicionar sem sair da câmera.
  bool _direct(TagReading r) => !r.perKg && r.name != null;

  /// Entra sozinho: com a chave de Ajustes ligada, por unidade, com nome, e
  /// sem faltar o mínimo do atacado quando o atacado foi tocado.
  bool _auto(TagReading r) =>
      (ref.read(autoAddProvider).value ?? true) &&
      _direct(r) &&
      !(_manual == PriceMode.bulk && r.bulkPrice != null && r.bulkMin == null);

  void _scheduleAuto() {
    final s = _reader.stable;
    if (s == null ||
        _editing ||
        _conflictPending ||
        _autoFor == _locks ||
        !_auto(_withMin(s))) {
      return;
    }
    _autoFor = _locks;
    _autoTimer?.cancel();
    _autoTimer = Timer(_settle, () {
      final s = _reader.stable;
      if (!mounted) return;
      if (s == null || _editing || _conflictPending || !_auto(_withMin(s))) {
        // Tenta de novo se o nome ou o mínimo chegarem depois.
        _autoFor = -1;
        return;
      }
      _add(_withMin(s));
    });
  }

  /// Mínimo do atacado não lido e digitado no cartão; nunca preenchido
  /// sozinho.
  int? _manualMin;
  Money? _minFor;

  TagReading _withMin(TagReading r) => r.bulkMin != null || _manualMin == null
      ? r
      : TagReading(
          name: r.name,
          tagText: r.tagText,
          price: r.price,
          perKg: r.perKg,
          bulkPrice: r.bulkPrice,
          bulkMin: _manualMin,
        );

  int _startQuantity(TagReading r) =>
      _manual == PriceMode.bulk ? (r.bulkMin ?? 1) : 1;

  /// Varejo ou atacado para [quantity]: segue o mínimo da etiqueta, a não
  /// ser que a pessoa tenha tocado no outro preço.
  PriceMode _modeFor(TagReading r, int quantity, PriceMode? manual) =>
      r.bulkPrice == null
      ? PriceMode.retail
      : priceModeFor(quantity: quantity, bulkMin: r.bulkMin, manual: manual);

  Money _priceFor(TagReading r, int quantity, PriceMode? manual) =>
      _modeFor(r, quantity, manual) == PriceMode.bulk ? r.bulkPrice! : r.price!;

  Money _priceOf(TagReading r) => _priceFor(r, _quantity, _manual);

  TagReading _chosen(TagReading r) => TagReading(
    name: r.name,
    tagText: r.tagText,
    price: _priceOf(r),
    perKg: r.perKg,
  );

  /// Toque no outro preço. Atacado abaixo do mínimo sobe a quantidade até
  /// ele.
  void _setMode(PriceMode mode) {
    final found = _reader.stable;
    setState(() {
      _manual = mode;
      final min = found == null ? null : _withMin(found).bulkMin;
      if (mode == PriceMode.bulk && min != null && _quantity < min) {
        _quantity = min;
      }
    });
    _scheduleAuto();
  }

  /// Contador antes de adicionar: com o mínimo conhecido, a quantidade volta
  /// a decidir o preço.
  void _setQuantity(int quantity) {
    final found = _reader.stable;
    setState(() {
      _quantity = quantity;
      if (found != null && _withMin(found).bulkMin != null) _manual = null;
    });
  }

  /// Leva a leitura ao carrinho (sozinho ou pelo botão). Mesmo produto com
  /// outro preço fica na folha esperando a escolha.
  void _add(TagReading r) {
    final controller = ref.read(shoppingProvider.notifier);
    final cart = ref.read(shoppingProvider).value?.cart;
    if (cart == null) return;
    _autoTimer?.cancel();
    final item = UnitItem(
      id: controller.newId(),
      name: r.name!,
      price: _priceOf(r),
      quantity: _quantity,
      tagText: r.tagText,
    );
    final now = DateTime.now();
    _reader.accept();
    _lockedPrice = null;
    // Mesma etiqueta lida de novo logo em seguida: não duplica.
    if (_guard.blocks(item, now)) return setState(() {});
    _guard.record(item, now);
    _restartNoRead();
    setState(() {
      _scan = ScanAdd(before: cart, item: item);
      _scanReading = r;
      _scanLock = _locks;
      _addedManual = _manual;
      _applied = null;
      _quantity = 1;
    });
    _apply(first: true);
  }

  /// "Ler de novo" (2c+): descarta a leitura e volta a mirar; a mesma
  /// etiqueta pode travar outra vez.
  void _retry() {
    _autoTimer?.cancel();
    _lockedPrice = null;
    // A leitura recomeça do zero: mínimo digitado, atacado e quantidade
    // não passam para o próximo travamento.
    _manualMin = null;
    _minFor = null;
    _manual = null;
    _quantity = 1;
    _restartNoRead();
    _reader.retry();
  }

  /// Aplica [_scan] ao carrinho; com conflito sem escolha, só mostra o aviso.
  void _apply({bool first = false}) {
    final result = _scan?.apply();
    if (result == null) return setState(() {});
    ref.read(shoppingProvider.notifier).setCart(result.cart);
    final entrance = ref.read(cartEntranceProvider.notifier);
    final old = _applied?.lineId;
    if (old != null && old != result.lineId) entrance.unmark(old);
    // Só linha nova entra no Comprar com M3c; soma em linha existente não.
    if (result.lineId == _scan!.item.id) entrance.mark(result.lineId);
    final vibrate = ref.read(vibrateOnReadProvider).value ?? true;
    if (vibrate && (first || _applied == null)) TinoHaptics.success();
    setState(() => _applied = result);
  }

  /// Outro preço (Scanner-momento-outro-preco): tocar escolhe e fecha.
  /// Trocar o preço atualiza a linha e volta a mirar; adicionar mais um
  /// entra como item novo, com Desfazer. Cancelar descarta a leitura.
  void _resolve(ConflictChoice choice) {
    final scan = _scan!;
    if (choice != ConflictChoice.keepCurrent) {
      _scan = _withChoice(scan, choice);
      _apply();
    }
    if (choice != ConflictChoice.separate) {
      setState(() {
        _scan = null;
        _scanReading = null;
        _applied = null;
      });
    }
    _scheduleAuto();
  }

  /// Escolha do conflito aplicada à adição. Trocar o preço mantém a
  /// quantidade do carrinho, então o preço vale para ela: atacado só se ela
  /// atingir o mínimo (o toque na mão era para a quantidade lida).
  ScanAdd _withChoice(ScanAdd scan, ConflictChoice choice) {
    final reading = _scanReading;
    final existing = scan.conflict;
    if (choice != ConflictChoice.replacePrice ||
        reading == null ||
        existing == null) {
      return scan.copyWith(choice: choice);
    }
    final price = _priceFor(reading, existing.quantity, null);
    // Para a quantidade do carrinho, o preço não muda: nada a trocar (e
    // aplicar com o mesmo preço somaria a quantidade lida).
    if (price == existing.price) {
      return scan.copyWith(choice: ConflictChoice.keepCurrent);
    }
    return scan.copyWith(
      item: scan.item.copyWith(price: price),
      choice: choice,
    );
  }

  /// Varejo ou atacado tocado depois de adicionar: refaz com o novo preço.
  /// Atacado abaixo do mínimo sobe a quantidade até ele.
  void _setAddedMode(PriceMode mode) {
    final scan = _scan;
    final min = _scanReading?.bulkMin;
    if (scan == null) return;
    _addedManual = mode;
    final q = scan.item.quantity;
    _reprice(mode == PriceMode.bulk && min != null && q < min ? min : q);
  }

  /// Contador da folha depois de adicionar: refaz a adição com outra
  /// quantidade; com o mínimo conhecido, ela volta a decidir o preço.
  void _setAddedQuantity(int quantity) {
    if (_scanReading?.bulkMin != null) _addedManual = null;
    _reprice(quantity);
  }

  void _reprice(int quantity) {
    final scan = _scan;
    final reading = _scanReading;
    if (scan == null || reading == null) return;
    _scan = scan.copyWith(
      item: scan.item.copyWith(
        quantity: quantity,
        price: _priceFor(reading, quantity, _addedManual),
      ),
    );
    _apply();
  }

  /// M8: volta o carrinho para antes desta adição e volta a mirar.
  void _undo() {
    final scan = _scan;
    if (scan == null) return;
    ref.read(shoppingProvider.notifier).setCart(scan.before);
    final line = _applied?.lineId;
    if (line != null) {
      ref.read(cartEntranceProvider.notifier).unmark(line);
      // Linha nova que riscou um item da lista sozinha: desmarca.
      final check = ref.read(autoChecksProvider.notifier).take(line);
      if (check != null) {
        ref
            .read(listsActionsProvider)
            .setDone(check.listId, check.itemId, false);
      }
    }
    _guard.clear();
    _restartNoRead();
    if (ref.read(vibrateOnReadProvider).value ?? true) TinoHaptics.light();
    setState(() {
      _scan = null;
      _scanReading = null;
      _applied = null;
    });
    _scheduleAuto();
  }

  CartItem? _cartItem(String id) => ref
      .read(shoppingProvider)
      .value
      ?.cart
      .items
      .where((i) => i.id == id)
      .firstOrNull;

  /// Lápis do item que entrou (2d): a folha de editar abre sobre o scanner.
  /// A lixeira dela desfaz a adição; corrigido o item, o scanner volta a
  /// mirar.
  Future<void> _editAdded(BuildContext sheetContext) async {
    final line = _applied?.lineId;
    final item = line == null ? null : _cartItem(line);
    if (line == null || item == null) return;
    _autoTimer?.cancel();
    setState(() => _editing = true);
    await showItemDetailSheet(
      sheetContext,
      item,
      onRemove: () {
        if (mounted) _undo();
      },
    );
    if (!mounted) return;
    setState(() {
      _editing = false;
      if (_scan != null && _cartItem(line) != item) {
        _scan = null;
        _scanReading = null;
        _applied = null;
      }
    });
    _restartNoRead();
    _autoFor = -1;
    _scheduleAuto();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _noReadTick?.cancel();
    _topTimer?.cancel();
    _topY.dispose();
    _topFade.dispose();
    _reader
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  /// Estado da folha. Leitura que vai entrar sozinha mostra "lendo" até
  /// entrar, para a folha não piscar o "Adicionar".
  _Sheet _kind(TagReading? found) {
    final scan = _scan;
    if (_reader.error != null) return _Sheet.error;
    if (_conflictPending && scan!.conflict != null) return _Sheet.conflict;
    if (found != null) {
      return !_editing && _auto(found) ? _Sheet.reading : _Sheet.found;
    }
    if (scan != null && _applied != null) return _Sheet.added;
    if (_showNoRead && scan == null) return _Sheet.noRead;
    if (_reader.provisional != null && scan == null) return _Sheet.reading;
    return _Sheet.none;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final read = _reader.stable;
    final found = read == null ? null : _withMin(read);
    final session = ref.watch(shoppingProvider).value;
    final cart = session?.cart;
    // Chaves de Ajustes: lidas na hora de adicionar; o watch só as carrega.
    ref.watch(autoAddProvider);
    ref.watch(vibrateOnReadProvider);
    final sheetBrightness =
        (ref.watch(appearanceProvider).value ?? Appearance.system).resolve(
          MediaQuery.platformBrightnessOf(context),
        );
    final kind = _kind(found);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: _CameraLayer(
              camera: _reader.camera,
              locks: _locks,
              active: kind != _Sheet.none && kind != _Sheet.noRead,
              reading: kind == _Sheet.reading,
              aiming: kind == _Sheet.none && _reader.camera != null,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: AnimatedBuilder(
                animation: Listenable.merge([_topY, _topFade]),
                builder: (context, child) => Opacity(
                  opacity: TinoCurves.easeOut.transform(_topFade.value),
                  child: Transform.translate(
                    offset: Offset(0, _topY.value),
                    child: child,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: TinoSpace.s12),
                  child: Center(
                    child: _CartPill(
                      count: cart?.items.length ?? 0,
                      total: cart?.total ?? Money.zero,
                      budget: session?.budget,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedSize(
              duration: _sizeDuration,
              curve: _sizeCurve,
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Não leu: a folha traz Digitar e a lanterna; a barra sai.
                  if (kind != _Sheet.noRead)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TinoSpace.s16,
                      ),
                      child: _Controls(
                        torch: _reader.camera == null ? null : _reader.torch,
                        onTorch: _reader.toggleTorch,
                      ),
                    ),
                  if (kind == _Sheet.none)
                    SizedBox(height: TinoSpace.s40 + bottomInset)
                  else ...[
                    if (kind != _Sheet.noRead)
                      const SizedBox(height: TinoSpace.s12),
                    // Folha na aparência de Ajustes; o resto é escuro.
                    Theme(
                      data: _sheetThemes[sheetBrightness]!,
                      child: Builder(
                        builder: (context) =>
                            _sheet(context, kind, read, found),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(
    BuildContext context,
    _Sheet kind,
    TagReading? read,
    TagReading? found,
  ) {
    final scan = _scan;
    final applied = _applied;
    final (Key key, List<Widget> blocks) = switch (kind) {
      _Sheet.none ||
      _Sheet.reading => (const ValueKey('reading'), const [_Skeleton()]),
      _Sheet.error => (
        const ValueKey('error'),
        [
          _Message(title: _reader.error!, detail: 'Quer digitar o preço?'),
          Row(
            children: [
              Expanded(
                child: TinoButton.outlined(
                  label: 'Digitar',
                  icon: TinoIcons.keyboard,
                  tall: true,
                  expand: true,
                  onPressed: () => context.pop(const ScanTypeInstead()),
                ),
              ),
              const SizedBox(width: TinoSpace.s12),
              Expanded(
                child: TinoButton.primary(
                  label: 'Tentar de novo',
                  expand: true,
                  onPressed: _reader.open,
                ),
              ),
            ],
          ),
        ],
      ),
      _Sheet.conflict => (
        ValueKey('conflict-$_scanLock'),
        _conflictBlocks(context, scan!),
      ),
      _Sheet.found => (
        ValueKey('lock-$_locks'),
        _foundBlocks(context, read!, found!),
      ),
      _Sheet.added => (
        ValueKey('added-$_scanLock'),
        _addedBlocks(context, scan!, applied!),
      ),
      // Não leu (03c): 8 s sem nenhum preço; some quando um preço aparece.
      _Sheet.noRead => (
        const ValueKey('no-read'),
        [
          _Message(
            title: 'Não deu pra ler. Quer digitar?',
            detail: 'Tente mais perto ou com a lanterna.',
            onClose: _keepAiming,
          ),
          Row(
            children: [
              TinoRoundButton(
                icon: TinoIcons.zap,
                semanticLabel: _reader.torch ? 'Desligar lanterna' : 'Lanterna',
                active: _reader.torch,
                onPressed: _reader.camera == null ? null : _reader.toggleTorch,
              ),
              const SizedBox(width: TinoSpace.s12),
              Expanded(
                child: TinoButton.primary(
                  key: const ValueKey('no-read-type'),
                  label: 'Digitar',
                  icon: TinoIcons.keyboard,
                  size: TinoButtonSize.scan,
                  expand: true,
                  onPressed: () => context.pop(const ScanTypeInstead()),
                ),
              ),
            ],
          ),
        ],
      ),
    };
    return _SheetFrame(
      onDismiss: kind == _Sheet.noRead ? _keepAiming : null,
      child: _Swap(
        id: key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, block) in blocks.indexed) ...[
              if (i > 0) const SizedBox(height: TinoSpace.s16),
              _Rise(delay: TinoMotion.stagger * i, child: block),
            ],
          ],
        ),
      ),
    );
  }

  /// Varejo e atacado lado a lado, só quando a etiqueta tem atacado.
  Widget _priceCards(
    TagReading r,
    int quantity,
    PriceMode? manual,
    ValueChanged<PriceMode> onChanged,
  ) {
    final mode = _modeFor(r, quantity, manual);
    return _PriceCards(
      retail: r.price!,
      bulk: r.bulkPrice!,
      bulkMin: r.bulkMin,
      selected: mode,
      savings: mode == PriceMode.bulk
          ? bulkSavings(r.price!, r.bulkPrice!, quantity)
          : null,
      onChanged: onChanged,
    );
  }

  /// 2c+ · Leitura travada que ainda não entrou: adição direta desligada,
  /// por quilo ou sem nome.
  List<Widget> _foundBlocks(
    BuildContext context,
    TagReading read,
    TagReading f,
  ) {
    final direct = _direct(f);
    final price = _priceOf(f);
    return [
      _ItemHeader(
        name: f.name,
        detail: f.perKg
            ? 'Preço por kg'
            : _quantity > 1
            ? '$_quantity × ${price.format()}'
            : null,
        editLabel: 'Corrigir leitura',
        onEdit: () => context.pop(ScanRead(_chosen(f))),
      ),
      TinoAmount(
        (price * (direct ? _quantity : 1)).formatAmount(),
        size: TinoAmountSize.sheet,
      ),
      if (f.bulkPrice != null) _priceCards(f, _quantity, _manual, _setMode),
      // Atacado lido sem o mínimo: campo vazio para digitar.
      if (read.bulkPrice != null && read.bulkMin == null)
        _MinField(
          key: ValueKey(read.price),
          onChanged: (m) => setState(() {
            _manualMin = m;
            _minFor = read.price;
            if (_manual == PriceMode.bulk && m != null && _quantity < m) {
              _quantity = m;
            }
            _scheduleAuto();
          }),
        ),
      Row(
        children: [
          if (direct) ...[
            TinoQuantityStepper(value: _quantity, onChanged: _setQuantity),
            const SizedBox(width: TinoSpace.s12),
          ],
          Expanded(
            child: TinoButton.outlined(
              key: const ValueKey('scan-retry'),
              label: 'Ler de novo',
              icon: TinoIcons.refresh,
              tall: true,
              expand: true,
              onPressed: _retry,
            ),
          ),
        ],
      ),
      TinoButton.primary(
        key: const ValueKey('scan-add'),
        label: switch (f) {
          TagReading(perKg: true) => 'Informar peso',
          TagReading(name: null) => 'Dar nome',
          _ => 'Adicionar ${(price * _quantity).format()}',
        },
        expand: true,
        onPressed: direct
            ? () => _add(f)
            : () => context.pop(ScanRead(_chosen(f))),
      ),
    ];
  }

  /// 2c · Item que acabou de entrar: contador e Desfazer.
  List<Widget> _addedBlocks(
    BuildContext context,
    ScanAdd scan,
    ScanAddResult applied,
  ) {
    final reading = _scanReading;
    final total = applied.unitPrice * scan.item.quantity;
    return [
      Semantics(
        liveRegion: true,
        label: '${scan.item.name}, ${total.format()}, adicionado',
        child: _ItemHeader(
          name: scan.item.name,
          detail: switch (scan.choice) {
            ConflictChoice.useNew ||
            ConflictChoice.replacePrice => 'Preço do carrinho atualizado',
            ConflictChoice.keepCurrent => null,
            ConflictChoice.separate => 'Somado como outro item',
            null when scan.item.quantity > 1 =>
              '${scan.item.quantity} × ${applied.unitPrice.format()}',
            null => null,
          },
          editLabel: 'Editar item',
          onEdit: () => _editAdded(context),
        ),
      ),
      TinoAmount(total.formatAmount(), size: TinoAmountSize.sheet),
      // Depois de adicionar, troca o preço do item que entrou.
      if (reading?.bulkPrice != null)
        _priceCards(reading!, scan.item.quantity, _addedManual, _setAddedMode),
      Row(
        children: [
          TinoQuantityStepper(
            value: scan.item.quantity,
            onChanged: _setAddedQuantity,
          ),
          const SizedBox(width: TinoSpace.s12),
          Expanded(
            child: TinoButton.outlined(
              key: const ValueKey('scan-undo'),
              label: 'Desfazer',
              icon: TinoIcons.undo2,
              tall: true,
              expand: true,
              onPressed: _undo,
            ),
          ),
        ],
      ),
    ];
  }

  /// Outro preço (Scanner-momento-outro-preco): o item já está no carrinho
  /// com outro preço. Cada opção mostra como fica o total da compra.
  List<Widget> _conflictBlocks(BuildContext context, ScanAdd scan) {
    final conflict = scan.conflict!;
    String totalWith(ConflictChoice choice) {
      final total = _withChoice(scan, choice).apply()?.cart.total;
      return total == null ? '' : 'Total fica ${total.format()}';
    }

    // Preço que a troca aplica (o da quantidade do carrinho) e o que a
    // adição aplica (o da quantidade lida). Nulo: trocar não muda nada.
    final replace = _withChoice(scan, ConflictChoice.replacePrice);
    final replaced = replace.choice == ConflictChoice.replacePrice
        ? replace.item.price
        : null;
    final added = scan.item.price;
    final quantity = scan.item.quantity;
    // Os dois iguais (o caso comum): os textos da planta. Diferentes
    // (atacado só para a quantidade lida): cada opção diz o próprio preço.
    final same = replaced == null || replaced == added;
    return [
      _Message(
        title: '${conflict.name} já está no carrinho',
        detail:
            'Antes ${conflict.price.format()}, '
            'agora ${(replaced ?? added).format()}.',
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (replaced != null) ...[
            _ChoiceRow(
              key: const ValueKey('scan-conflict-new'),
              icon: TinoIcons.sync,
              title: same
                  ? 'Trocar pelo novo preço'
                  : 'Trocar para ${replaced.format()}',
              detail: totalWith(ConflictChoice.replacePrice),
              onPressed: () => _resolve(ConflictChoice.replacePrice),
            ),
            const SizedBox(height: TinoSpace.s8),
          ],
          _ChoiceRow(
            key: const ValueKey('scan-conflict-separate'),
            icon: TinoIcons.plus,
            title: switch ((same, quantity)) {
              (true, 1) => 'Adicionar mais um',
              (true, _) => 'Adicionar mais $quantity',
              (false, 1) => 'Adicionar mais um por ${added.format()}',
              (false, _) =>
                'Adicionar mais $quantity por ${added.format()} cada',
            },
            detail: totalWith(ConflictChoice.separate),
            onPressed: () => _resolve(ConflictChoice.separate),
          ),
        ],
      ),
      TinoButton.text(
        key: const ValueKey('scan-conflict-cancel'),
        label: 'Cancelar',
        muted: true,
        expand: true,
        onPressed: () => _resolve(ConflictChoice.keepCurrent),
      ),
    ];
  }
}

/// Opção em linha de 64: ícone `text-secondary`, título 15/600 e apoio,
/// fundo `surface-soft`, raio 16.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.onPressed,
  });
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      onPressed: onPressed,
      scale: TinoPressScale.surface,
      semanticLabel: '$title. $detail',
      excludeSemantics: true,
      builder: (context, pressed) => AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        constraints: const BoxConstraints(minHeight: TinoSize.itemRow),
        padding: const EdgeInsets.symmetric(
          horizontal: TinoSpace.s16,
          vertical: TinoSpace.s12,
        ),
        decoration: BoxDecoration(
          color: pressed ? c.border : c.surfaceSoft,
          borderRadius: BorderRadius.circular(TinoRadius.control),
        ),
        child: Row(
          children: [
            Icon(icon, size: TinoSize.icon, color: c.textSecondary),
            const SizedBox(width: TinoSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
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
          ],
        ),
      ),
    );
  }
}

/// Pílula do carrinho no topo: "N itens", total (M4) e o que falta do
/// orçamento em `action`. Fundo `canvas` escuro.
class _CartPill extends StatelessWidget {
  const _CartPill({
    required this.count,
    required this.total,
    required this.budget,
  });
  final int count;
  final Money total;
  final Money? budget;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final note = scannerBudgetNote(total, budget);
    final over = budget != null && total > budget!;
    final items = count == 1 ? '1 item' : '$count itens';
    return Semantics(
      label: [items, 'total ${total.format()}', ?note].join(', '),
      excludeSemantics: true,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s16),
        decoration: BoxDecoration(
          color: c.canvas,
          borderRadius: BorderRadius.circular(TinoRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(items, style: TinoType.secundario.withColor(c.textSecondary)),
            const SizedBox(width: TinoSpace.s8),
            TinoMoneyCounter(
              cents: total.cents,
              format: (v) => Money(v).format(),
              style: TinoType.preco.withColor(c.textPrimary),
              accent: c.action,
            ),
            if (note != null) ...[
              const SizedBox(width: TinoSpace.s8),
              Container(width: 1, height: 16, color: c.border),
              const SizedBox(width: TinoSpace.s8),
              Text(
                note,
                style: TinoType.secundario.withColor(
                  over ? c.textPrimary : c.action,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fechar · Digitar · Lanterna, em 56, sobre a câmera.
class _Controls extends StatelessWidget {
  const _Controls({required this.torch, required this.onTorch});

  /// Nulo enquanto a câmera não abriu.
  final bool? torch;
  final VoidCallback onTorch;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      TinoRoundButton(
        icon: TinoIcons.x,
        semanticLabel: 'Fechar scanner',
        onPressed: () => context.pop(),
      ),
      TinoButton.outlined(
        key: const ValueKey('scan-type'),
        label: 'Digitar',
        icon: TinoIcons.keyboard,
        tall: true,
        onPressed: () => context.pop(const ScanTypeInstead()),
      ),
      TinoRoundButton(
        icon: TinoIcons.zap,
        semanticLabel: torch == true ? 'Desligar lanterna' : 'Lanterna',
        active: torch == true,
        onPressed: torch == null ? null : onTorch,
      ),
    ],
  );
}

/// Folha do scanner: raio 28, alça 36 × 5, respiro 8/20/32 e blocos a 16. A
/// altura acompanha o conteúdo com a mola `cartao`. Com [onDismiss], a
/// folha segue o dedo pra baixo e, solta longe ou rápido, chama [onDismiss];
/// senão volta ao lugar.
class _SheetFrame extends StatefulWidget {
  const _SheetFrame({required this.child, this.onDismiss});
  final Widget child;
  final VoidCallback? onDismiss;

  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame>
    with SingleTickerProviderStateMixin {
  late final _drag = AnimationController.unbounded(vsync: this);

  /// Distância (px) ou velocidade (px/s) que fecham ao soltar.
  static const _dismissDistance = 80.0;
  static const _dismissVelocity = 800.0;

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _end(double velocity) {
    if (_drag.value > _dismissDistance || velocity > _dismissVelocity) {
      _drag.value = 0;
      widget.onDismiss?.call();
      return;
    }
    _drag.animateWith(
      TinoMotion.spring(TinoSprings.folha, _drag.value, 0, velocity),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sheet = _frame(context);
    if (widget.onDismiss == null) return sheet;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (d) =>
          _drag.value = math.max(0, _drag.value + d.delta.dy),
      onVerticalDragEnd: (d) => _end(d.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => _end(0),
      child: AnimatedBuilder(
        animation: _drag,
        child: sheet,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, _drag.value), child: child),
      ),
    );
  }

  Widget _frame(BuildContext context) {
    final child = widget.child;
    final c = context.tino;
    final inset = MediaQuery.paddingOf(context).bottom;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TinoRadius.panel),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        TinoSpace.s20,
        TinoSpace.s8,
        TinoSpace.s20,
        math.max(TinoSpace.s32, inset + TinoSpace.s16),
      ),
      child: AnimatedSize(
        duration: _sizeDuration,
        curve: _sizeCurve,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(TinoRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: TinoSpace.s16),
            child,
          ],
        ),
      ),
    );
  }
}

/// Nome 17/700, apoio 13 e o lápis à direita, que abre a correção.
class _ItemHeader extends StatelessWidget {
  const _ItemHeader({
    required this.name,
    required this.detail,
    required this.editLabel,
    required this.onEdit,
  });
  final String? name;
  final String? detail;
  final String editLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final named = name != null && name!.isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                named ? name! : 'Nome não lido',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TinoType.tituloSecao.withColor(
                  named ? c.textPrimary : c.textSecondary,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: TinoSpace.s4),
                Text(
                  detail!,
                  style: TinoType.secundario.withColor(c.textSecondary),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: TinoSpace.s12),
        // O alvo de 48 avança sobre o respiro, como na planta.
        Transform.translate(
          offset: const Offset(TinoSpace.s12, -TinoSpace.s8),
          child: TinoIconButton(
            icon: TinoIcons.pencil,
            semanticLabel: editLabel,
            muted: true,
            onPressed: onEdit,
          ),
        ),
      ],
    );
  }
}

/// 2b · Folha esperando a leitura: os blocos do item lido em
/// `surface-soft`, sem animação contínua.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    Widget block(double? width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.surfaceSoft,
        borderRadius: BorderRadius.circular(
          height >= TinoSize.buttonHeight ? TinoRadius.pill : TinoRadius.chip,
        ),
      ),
    );
    return Semantics(
      label: 'Lendo o preço',
      liveRegion: true,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          block(180, 20),
          const SizedBox(height: TinoSpace.s8),
          block(110, 14),
          const SizedBox(height: TinoSpace.s16),
          block(128, 36),
          const SizedBox(height: TinoSpace.s16),
          Row(
            children: [
              block(144, TinoSize.buttonHeight),
              const SizedBox(width: TinoSpace.s12),
              Expanded(child: block(null, TinoSize.buttonHeight)),
            ],
          ),
        ],
      ),
    );
  }
}

/// M3b · troca de conteúdo da folha. O anterior sai subindo (y 0 → −24) e
/// some em 180 ms; o novo entra pelos blocos [_Rise] dele. A troca acontece
/// quando [id] muda.
class _Swap extends StatelessWidget {
  const _Swap({required this.id, required this.child});
  final Key id;
  final Widget child;

  static const _out = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final reduced = TinoMotion.reduced(context);
    return AnimatedSwitcher(
      duration: _out,
      reverseDuration: reduced ? TinoMotion.reducedFade : _out,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          for (final p in previous)
            Positioned(left: 0, right: 0, top: 0, child: p),
          ?current,
        ],
      ),
      transitionBuilder: (child, animation) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          // Quem entra aparece pelos próprios blocos; aqui só a saída.
          if (animation.status != AnimationStatus.reverse) return child!;
          final t = TinoCurves.easeOut.transform(1 - animation.value);
          return IgnorePointer(
            child: Opacity(
              opacity: 1 - t,
              child: Transform.translate(
                offset: Offset(0, reduced ? 0 : -24 * t),
                child: child,
              ),
            ),
          );
        },
      ),
      child: KeyedSubtree(key: id, child: child),
    );
  }
}

/// Entrada de um bloco no M3b: y 32 → 0 com a mola `confirmacao` e
/// opacidade 0 → 1 em 200 ms, depois de [_swapDelay] + [delay]. Movimento
/// reduzido: só opacidade, 150 ms.
class _Rise extends StatefulWidget {
  const _Rise({required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with TickerProviderStateMixin {
  late final _y = AnimationController.unbounded(vsync: this, value: 32);
  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _timer;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduced = TinoMotion.reduced(context);
    if (reduced) {
      _y.value = 0;
      _fade.duration = TinoMotion.reducedFade;
    }
    _timer = Timer(_swapDelay + widget.delay, () {
      _fade.forward();
      if (!reduced) {
        _y.animateWith(TinoMotion.spring(TinoSprings.confirmacao, 32, 0));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _y.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_y, _fade]),
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: TinoCurves.easeOut.transform(_fade.value),
      child: Transform.translate(offset: Offset(0, _y.value), child: child),
    ),
  );
}

/// Título 17/700 e uma frase de apoio; com [onClose], o X à direita.
class _Message extends StatelessWidget {
  const _Message({required this.title, required this.detail, this.onClose});
  final String title;
  final String detail;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TinoType.tituloSecao.withColor(c.textPrimary),
          ),
        ),
        const SizedBox(height: TinoSpace.s4),
        Text(detail, style: TinoType.secundario.withColor(c.textSecondary)),
      ],
    );
    final close = onClose;
    if (close == null) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: text),
        const SizedBox(width: TinoSpace.s12),
        // O alvo de 48 avança sobre o respiro, como na planta.
        Transform.translate(
          offset: const Offset(TinoSpace.s12, -TinoSpace.s8),
          child: TinoIconButton(
            icon: TinoIcons.x,
            semanticLabel: 'Fechar',
            muted: true,
            onPressed: close,
          ),
        ),
      ],
    );
  }
}

/// Varejo e atacado lado a lado (Scanner-momento-atacado): cartões de 76,
/// raio 16, rótulo 11, preço 17/700 e a condição. O que vale fica em
/// `action-soft` com o check; tocar no outro troca. Embaixo, quanto o
/// atacado economiza.
class _PriceCards extends StatelessWidget {
  const _PriceCards({
    required this.retail,
    required this.bulk,
    required this.bulkMin,
    required this.selected,
    required this.savings,
    required this.onChanged,
  });
  final Money retail;
  final Money bulk;
  final int? bulkMin;
  final PriceMode selected;
  final Money? savings;
  final ValueChanged<PriceMode> onChanged;

  static const _fade = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final min = bulkMin;
    Widget card(PriceMode mode, String label, Money price, String condition) {
      final active = mode == selected;
      final ink = active ? c.actionSoftText : c.textPrimary;
      return Expanded(
        child: TinoPressable(
          onPressed: active ? () {} : () => onChanged(mode),
          selected: active,
          semanticLabel: '$label, ${price.format()}, $condition',
          excludeSemantics: true,
          builder: (context, _) => AnimatedContainer(
            duration: _fade,
            curve: TinoCurves.easeOut,
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(
              horizontal: TinoSpace.s16,
              vertical: TinoSpace.s12,
            ),
            decoration: BoxDecoration(
              color: active ? c.actionSoft : c.surfaceSoft,
              borderRadius: BorderRadius.circular(TinoRadius.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: TinoSize.iconCompact,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TinoType.rotulo.withColor(ink),
                        ),
                      ),
                      if (active)
                        Icon(
                          TinoIcons.circleCheck,
                          size: TinoSize.iconCompact,
                          fill: 1,
                          color: ink,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: TinoSpace.s2),
                Text(
                  price.format(),
                  maxLines: 1,
                  style: TinoType.tituloSecao.withColor(ink).money,
                ),
                const SizedBox(height: TinoSpace.s2),
                Text(
                  condition,
                  style: TinoType.secundario.withColor(
                    active ? ink : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final saved = savings;
    return Semantics(
      label: 'Preço',
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              card(
                PriceMode.retail,
                'Varejo',
                retail,
                min == null ? 'por unidade' : 'até ${min - 1} un',
              ),
              const SizedBox(width: TinoSpace.s8),
              card(
                PriceMode.bulk,
                'Atacado',
                bulk,
                min == null ? 'mínimo não lido' : '$min un ou mais',
              ),
            ],
          ),
          if (saved != null) ...[
            const SizedBox(height: TinoSpace.s8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s4),
              child: Text(
                '${saved.format()} a menos que no varejo.',
                style: TinoType.secundario.withColor(c.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Atacado a partir de [__] un." com o número vazio até o usuário digitar:
/// a etiqueta tem atacado, mas o mínimo não foi lido.
class _MinField extends StatelessWidget {
  const _MinField({super.key, required this.onChanged});
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = TinoType.corpo.withColor(context.tino.textPrimary);
    return Row(
      children: [
        Flexible(child: Text('Atacado a partir de', style: style)),
        const SizedBox(width: TinoSpace.s8),
        SizedBox(
          width: 72,
          child: TinoInput(
            hint: '–',
            money: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            onChanged: (v) {
              final n = int.tryParse(v);
              onChanged(n == null || n < 1 ? null : n);
            },
          ),
        ),
        const SizedBox(width: TinoSpace.s8),
        Text('un.', style: style),
      ],
    );
  }
}

/// Câmera em largura total, alinhada ao topo, e o visor desenhado em cima,
/// nas mesmas coordenadas da imagem: o visor é exatamente a [scanGuide] que
/// vai para o OCR.
class _CameraLayer extends StatelessWidget {
  const _CameraLayer({
    required this.camera,
    required this.locks,
    required this.active,
    required this.reading,
    required this.aiming,
  });
  final CameraController? camera;
  final int locks;

  /// 2a: mirando, sem folha: "Aponte pra etiqueta." abaixo do visor.
  final bool aiming;

  /// Lendo ou com item na folha: visor em `action`; mirando, em branco.
  final bool active;

  /// 2b: pílula "Lendo" acima do visor.
  final bool reading;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = camera;
      final ready = c != null && c.value.isInitialized;
      // Proporção da imagem em pé; antes de abrir, a do ResolutionPreset.high.
      final aspect = ready ? 1 / c.value.aspectRatio : 9 / 16;
      final width = box.maxWidth;
      final height = width / aspect;
      final visor = Rect.fromLTRB(
        scanGuide.left * width,
        scanGuide.top * height,
        scanGuide.right * width,
        scanGuide.bottom * height,
      );
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (ready)
            Positioned(
              left: 0,
              top: 0,
              width: width,
              height: height,
              child: CameraPreview(c),
            ),
          Positioned.fill(
            child: _Viewfinder(rect: visor, locks: locks, active: active),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: box.maxHeight - visor.top + TinoSpace.s16,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  opacity: reading ? 1 : 0,
                  duration: TinoMotion.reducedFade,
                  child: const _ReadingPill(),
                ),
              ),
            ),
          ),
          // 2a: a dica fica 24 abaixo do visor enquanto mira.
          Positioned(
            left: TinoSpace.s16,
            right: TinoSpace.s16,
            top: visor.bottom + TinoSpace.s24,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: aiming ? 1 : 0,
                duration: TinoMotion.reducedFade,
                child: Text(
                  'Aponte pra etiqueta.',
                  textAlign: TextAlign.center,
                  style: TinoType.corpo
                      .withColor(context.tino.textPrimary)
                      .weight(FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// "Lendo" em pílula de 32, fundo `canvas`, com o indicador girando.
class _ReadingPill extends StatelessWidget {
  const _ReadingPill();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Container(
      height: TinoSpace.s32,
      padding: const EdgeInsets.only(left: TinoSpace.s8, right: TinoSpace.s12),
      decoration: BoxDecoration(
        color: c.canvas,
        borderRadius: BorderRadius.circular(TinoRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Spin(
            child: Icon(
              TinoIcons.progress,
              size: TinoSize.iconCompact,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(width: TinoSpace.s4),
          Text(
            'Lendo',
            style: TinoType.secundario
                .withColor(c.textPrimary)
                .weight(FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Giro contínuo do indicador de leitura (1 volta/s); parado com movimento
/// reduzido.
class _Spin extends StatefulWidget {
  const _Spin({required this.child});
  final Widget child;

  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TinoMotion.reduced(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _turn, child: widget.child);
}

/// Recuo dos cantos ao travar, na horizontal; na vertical, × 0,55.
const _lockInset = 26.0;

/// Impulso de escala do visor ao travar (1 → ~1,06 → 1).
const _lockImpulse = 1.6;

/// Visor: quatro cantos de traço 4 e raio 16. Mirando, em branco
/// (`text-primary` do escuro); lendo ou com item, em `action` (jade-claro).
/// Sem animação contínua. Entra com escala 1,15 → 1 (M2) e, a cada novo
/// travamento, faz o M3a.
class _Viewfinder extends StatefulWidget {
  const _Viewfinder({
    required this.rect,
    required this.locks,
    required this.active,
  });
  final Rect rect;
  final int locks;
  final bool active;

  @override
  State<_Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<_Viewfinder>
    with TickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 1);
  late final _inset = AnimationController.unbounded(vsync: this);
  late final _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final _tone = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: widget.active ? 1 : 0,
  );
  final _timers = <Timer>[];
  var _entered = false;
  var _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = TinoMotion.reduced(context);
    if (_entered) return;
    _entered = true;
    if (_reduced) return;
    _scale.animateWith(TinoMotion.spring(TinoSprings.cartao, 1.15, 1));
  }

  @override
  void didUpdateWidget(_Viewfinder old) {
    super.didUpdateWidget(old);
    if (widget.locks != old.locks) _lock();
    if (widget.active != old.active) {
      widget.active ? _tone.forward() : _tone.reverse();
    }
  }

  /// M3a: cantos fecham na etiqueta, visor pula e os cantos piscam em
  /// branco. Depois de 600 ms os cantos voltam ao tamanho do visor.
  void _lock() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _flash.value = 1;
    _timers.add(
      Timer(const Duration(milliseconds: 250), () => _flash.reverse()),
    );
    if (_reduced) return;
    _scale.animateWith(
      TinoMotion.spring(
        TinoSprings.confirmacao,
        _scale.value,
        1,
        _scale.velocity + _lockImpulse,
      ),
    );
    _inset.animateWith(
      TinoMotion.spring(
        TinoSprings.confirmacao,
        _inset.value,
        _lockInset,
        _inset.velocity,
      ),
    );
    _timers.add(
      Timer(const Duration(milliseconds: 600), () {
        _inset.animateWith(
          TinoMotion.spring(
            TinoSprings.cartao,
            _inset.value,
            0,
            _inset.velocity,
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _scale.dispose();
    _inset.dispose();
    _flash.dispose();
    _tone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final rect = widget.rect;
    return Stack(
      children: [
        Positioned.fromRect(
          rect: rect,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_scale, _inset, _flash, _tone]),
              builder: (context, _) {
                final tone = Color.lerp(
                  c.textPrimary,
                  c.action,
                  TinoCurves.easeOut.transform(_tone.value),
                )!;
                return Transform.scale(
                  scale: _scale.value,
                  child: CustomPaint(
                    size: rect.size,
                    painter: _CornersPainter(
                      inset: _inset.value,
                      color: Color.lerp(
                        tone,
                        c.textPrimary,
                        TinoCurves.easeOut.transform(_flash.value),
                      )!,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Cantos do visor: braço de 32 (16 reto + raio 16), traço 4, ponta redonda.
class _CornersPainter extends CustomPainter {
  const _CornersPainter({required this.inset, required this.color});
  final double inset;
  final Color color;

  static const _stroke = 4.0;
  static const _radius = 16.0;
  static const _arm = 32.0;

  @override
  void paint(Canvas canvas, Size size) {
    final dx = inset;
    final dy = inset * 0.55;
    final r = Rect.fromLTRB(
      dx + _stroke / 2,
      dy + _stroke / 2,
      size.width - dx - _stroke / 2,
      size.height - dy - _stroke / 2,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    const arc = Radius.circular(_radius);
    final path = Path()
      // Superior esquerdo.
      ..moveTo(r.left, r.top + _arm)
      ..lineTo(r.left, r.top + _radius)
      ..arcToPoint(Offset(r.left + _radius, r.top), radius: arc)
      ..lineTo(r.left + _arm, r.top)
      // Superior direito.
      ..moveTo(r.right - _arm, r.top)
      ..lineTo(r.right - _radius, r.top)
      ..arcToPoint(Offset(r.right, r.top + _radius), radius: arc)
      ..lineTo(r.right, r.top + _arm)
      // Inferior direito.
      ..moveTo(r.right, r.bottom - _arm)
      ..lineTo(r.right, r.bottom - _radius)
      ..arcToPoint(Offset(r.right - _radius, r.bottom), radius: arc)
      ..lineTo(r.right - _arm, r.bottom)
      // Inferior esquerdo.
      ..moveTo(r.left + _arm, r.bottom)
      ..lineTo(r.left + _radius, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - _radius), radius: arc)
      ..lineTo(r.left, r.bottom - _arm);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornersPainter old) =>
      old.inset != inset || old.color != color;
}
