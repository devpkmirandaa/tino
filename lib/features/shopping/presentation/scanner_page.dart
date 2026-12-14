import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/motion/tino_haptics.dart';
import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../settings/data/lab_mode.dart';
import '../../settings/data/settings_preferences.dart';
import '../application/scan_reader.dart';
import '../application/shopping_controller.dart';
import '../domain/cart.dart';
import '../domain/money.dart';
import '../domain/no_read_clock.dart';
import '../domain/scan_add.dart';
import '../domain/tag_reader.dart';
import '../../lists/application/list_shopping_link.dart';
import '../../lists/application/lists_providers.dart';
import 'cart_entrance.dart';
import 'price_conflict.dart';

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

/// Preço escolhido em etiquetas com varejo e atacado. Cada etiqueta nova
/// começa no varejo (docs/design-scanner/estados-do-scanner.md · 3b).
enum PriceMode { retail, bulk }

/// Temas da folha, que segue o sistema; câmera e topo ficam escuros.
final _sheetThemes = {for (final b in Brightness.values) b: buildTinoTheme(b)};

/// M3b: a folha troca de conteúdo 80 ms depois do travamento.
const _swapDelay = Duration(milliseconds: 80);

/// Espera depois do travamento antes de adicionar sozinho: nome, atacado e
/// mínimo podem chegar uns quadros depois do preço.
const _settle = Duration(milliseconds: 300);

/// Tela do scanner (design/telas/Scanner-*.dc.html): câmera e topo sempre
/// escuros, folha na aparência escolhida em Ajustes. A leitura
/// (câmera, OCR, votação) fica em [ScanReader]; aqui a interface e a
/// adição: item por unidade com nome lido entra sozinho ao travar.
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

  /// Varejo ou atacado da etiqueta em leitura e do item que acabou de entrar.
  var _mode = PriceMode.retail;
  var _addedMode = PriceMode.retail;
  var _scanLock = 0;

  /// Aviso na folha depois de desfazer ou de manter o item atual.
  ({String title, String detail})? _notice;
  var _notices = 0;

  // Adição automática agendada para este travamento.
  Timer? _autoTimer;
  var _autoFor = -1;

  bool get _conflictPending => _scan != null && _applied == null;

  // M2: controles do topo descem de −16 e aparecem, 140 ms depois de abrir.
  late final _topY = AnimationController.unbounded(vsync: this);
  late final _topFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _topTimer;
  var _entered = false;

  // 03c: tempo sem nenhum preço; a mensagem aparece no lugar da procura.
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
      }
    });
  }

  /// Folha em "Procurando preço…" (ou no aviso depois de desfazer/manter):
  /// só aí o 03c pode aparecer. Item adicionado ou conflito na tela, não.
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
      _mode = PriceMode.retail;
    }
    if (stable != null) _quantity = _startQuantity(_withMin(stable));
    _lockedPrice = price;
    _scheduleAuto();
  }

  /// Por unidade e com nome lido: dá para adicionar sem sair da câmera.
  bool _direct(TagReading r) => !r.perKg && r.name != null;

  /// Entra sozinho: com a chave de Ajustes ligada, por unidade, com nome, e
  /// sem faltar o mínimo do atacado quando o atacado foi escolhido.
  bool _auto(TagReading r) =>
      (ref.read(autoAddProvider).value ?? true) &&
      _direct(r) &&
      !(_mode == PriceMode.bulk && r.bulkPrice != null && r.bulkMin == null);

  void _scheduleAuto() {
    final s = _reader.stable;
    if (s == null ||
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
      if (s == null || _conflictPending || !_auto(_withMin(s))) {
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
      _mode == PriceMode.bulk ? (r.bulkMin ?? 1) : 1;

  /// Atacado escolhido vale sempre; no varejo, o atacado só entra se a
  /// quantidade atingir o mínimo da etiqueta.
  Money _priceFor(TagReading r, int quantity, PriceMode mode) =>
      mode == PriceMode.bulk && r.bulkPrice != null
      ? r.bulkPrice!
      : r.priceFor(quantity)!;

  Money _priceOf(TagReading r) => _priceFor(r, _quantity, _mode);

  TagReading _chosen(TagReading r) => TagReading(
    name: r.name,
    tagText: r.tagText,
    price: _priceOf(r),
    perKg: r.perKg,
  );

  void _setMode(PriceMode mode) {
    final found = _reader.stable;
    setState(() {
      _mode = mode;
      if (found != null) _quantity = _startQuantity(_withMin(found));
    });
    _scheduleAuto();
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
      _addedMode = _mode;
      _applied = null;
      _notice = null;
      _quantity = 1;
    });
    _apply(first: true);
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

  void _resolve(ConflictChoice choice) {
    final scan = _scan!;
    if (choice == ConflictChoice.keepCurrent) {
      // Carrinho fica como está; a leitura nova é descartada.
      final current = scan.conflict!;
      setState(() {
        _scan = null;
        _scanReading = null;
        _notice = (
          title: 'Mantido ${current.price.format()} no carrinho',
          detail: 'A leitura nova foi descartada.',
        );
        _notices++;
      });
    } else {
      _scan = scan.copyWith(choice: choice);
      _apply();
    }
    _scheduleAuto();
  }

  /// Varejo ou atacado trocado depois de adicionar: refaz com o novo preço.
  void _setAddedMode(PriceMode mode) {
    _addedMode = mode;
    final scan = _scan;
    if (scan != null) _setAddedQuantity(scan.item.quantity);
  }

  /// Contador da folha depois de adicionar: refaz a adição com outra
  /// quantidade (o preço pode mudar no atacado).
  void _setAddedQuantity(int quantity) {
    final scan = _scan;
    final reading = _scanReading;
    if (scan == null || reading == null) return;
    _scan = scan.copyWith(
      item: scan.item.copyWith(
        quantity: quantity,
        price: _priceFor(reading, quantity, _addedMode),
      ),
    );
    _apply();
  }

  /// M8: volta o carrinho para antes desta adição.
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
      _notice = (
        title: 'Item tirado do carrinho',
        detail: 'Aponte para a próxima etiqueta.',
      );
      _notices++;
    });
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

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final read = _reader.stable;
    final found = read == null ? null : _withMin(read);
    final cart = ref.watch(shoppingProvider).value?.cart;
    // Chaves de Ajustes: lidas na hora de adicionar; o watch só as carrega.
    ref.watch(autoAddProvider);
    ref.watch(vibrateOnReadProvider);
    final sheetBrightness =
        (ref.watch(appearanceProvider).value ?? Appearance.system).resolve(
          MediaQuery.platformBrightnessOf(context),
        );
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: _CameraLayer(
              camera: _reader.camera,
              locks: _locks,
              locked: found != null,
              searching: _showNoRead && found == null && _scan == null,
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
                child: _TopBar(
                  count: cart?.items.length ?? 0,
                  total: cart?.total ?? Money.zero,
                  torch: _reader.camera == null ? null : _reader.torch,
                  onTorch: _reader.toggleTorch,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            // Folha na aparência de Ajustes (design de 7/nov); o resto é escuro.
            child: Theme(
              data: _sheetThemes[sheetBrightness]!,
              child: Builder(
                builder: (context) => _sheet(context, read, found),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(BuildContext context, TagReading? read, TagReading? found) {
    final mode = _mode;
    final error = _reader.error;
    final scan = _scan;
    final applied = _applied;
    final conflict = _conflictPending ? scan!.conflict : null;
    // Lido e adicionado no mesmo travamento dividem a chave: o item fica no
    // lugar e só entra o "Adicionado ao carrinho".
    final (Key key, Widget item) = switch (found) {
      _ when error != null => (
        const ValueKey('error'),
        _Message(title: error, detail: 'Quer digitar o preço?'),
      ),
      _ when conflict != null => (
        ValueKey('conflict-$_scanLock'),
        PriceConflictBlock(
          name: conflict.name,
          current: conflict.price,
          next: scan!.item.price,
          nextLabel: 'Leitura nova',
          reveal: (i, child) =>
              _Rise(delay: TinoMotion.stagger * i, child: child),
        ),
      ),
      final f? => (
        ValueKey('lock-$_locks'),
        _ReadItem(
          name: f.name ?? 'Nome não lido.',
          detail: _detail(f, mode),
          price: f.perKg ? '${_priceOf(f).format()}/kg' : _priceOf(f).format(),
        ),
      ),
      null when scan != null && applied != null => (
        ValueKey('lock-$_scanLock'),
        _ReadItem(
          added: true,
          name: scan.item.name,
          detail: switch (scan.choice) {
            ConflictChoice.useNew => 'Preço do carrinho atualizado',
            ConflictChoice.keepCurrent => null,
            ConflictChoice.separate => 'Somado como outro item',
            null when scan.item.quantity > 1 =>
              '${applied.unitPrice.format()} cada',
            null => null,
          },
          price: (applied.unitPrice * scan.item.quantity).format(),
        ),
      ),
      // 03c: 8 s sem nenhum preço; some quando um preço aparece.
      null when _showNoRead && scan == null => (
        const ValueKey('no-read'),
        const _Message(
          title: 'Não deu pra ler o preço. Quer digitar?',
          detail: 'Chegue mais perto, segure firme ou ligue a lanterna.',
        ),
      ),
      null when _notice != null => (
        ValueKey('notice-$_notices'),
        _Message(title: _notice!.title, detail: _notice!.detail),
      ),
      null => (
        const ValueKey('search'),
        _Message(
          title: switch ((_reader.camera, _reader.provisional)) {
            (null, _) => 'Abrindo a câmera…',
            (_, final p?) => '${p.format()} · confirmando…',
            _ => 'Procurando preço…',
          },
          detail: 'Enquadre o preço e o nome do produto.',
        ),
      ),
    };

    // Varejo ou atacado só aparece quando a etiqueta tem atacado.
    Widget priceToggle(
      TagReading r,
      PriceMode selected,
      ValueChanged<PriceMode> onChanged,
    ) => _PriceModeSelector(
      retail: r.price!,
      bulk: r.bulkPrice!,
      bulkMin: r.bulkMin,
      selected: selected,
      onChanged: onChanged,
    );

    final actions = switch (found) {
      _ when error != null => Row(
        children: [
          Expanded(
            child: TinoButton.outlined(
              label: 'Digitar',
              icon: LucideIcons.keyboard,
              expand: true,
              onPressed: () => context.pop(const ScanTypeInstead()),
            ),
          ),
          const SizedBox(width: TinoSpace.s8),
          Expanded(
            child: TinoButton.primary(
              label: 'Tentar de novo',
              expand: true,
              onPressed: _reader.open,
            ),
          ),
        ],
      ),
      _ when conflict != null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TinoButton.primary(
            label: 'Atualizar para ${scan!.item.price.format()}',
            expand: true,
            onPressed: () => _resolve(ConflictChoice.useNew),
          ),
          const SizedBox(height: TinoSpace.s8),
          TinoButton.outlined(
            label: 'Manter ${conflict.price.format()}',
            expand: true,
            onPressed: () => _resolve(ConflictChoice.keepCurrent),
          ),
          TinoButton.text(
            key: const ValueKey('scan-conflict-separate'),
            label: 'Somar como outro',
            expand: true,
            onPressed: () => _resolve(ConflictChoice.separate),
          ),
        ],
      ),
      final f? => Row(
        children: [
          if (_direct(f)) ...[
            TinoQuantityStepper(
              value: _quantity,
              onChanged: (q) => setState(() => _quantity = q),
            ),
            const SizedBox(width: TinoSpace.s8),
          ],
          Expanded(
            child: TinoButton.primary(
              label: switch (f) {
                TagReading(perKg: true) => 'Informar peso',
                TagReading(name: null) => 'Dar nome',
                _ => 'Adicionar',
              },
              icon: LucideIcons.plus,
              expand: true,
              onPressed: _direct(f)
                  ? () => _add(f)
                  : () => context.pop(ScanRead(_chosen(f))),
            ),
          ),
          const SizedBox(width: TinoSpace.s8),
          _OutlinedIconButton(
            icon: LucideIcons.pencil,
            semanticLabel: 'Corrigir',
            onPressed: () => context.pop(ScanRead(_chosen(f))),
          ),
        ],
      ),
      null when scan != null && applied != null => Row(
        children: [
          TinoQuantityStepper(
            value: scan.item.quantity,
            onChanged: _setAddedQuantity,
          ),
          const SizedBox(width: TinoSpace.s8),
          Expanded(
            child: TinoButton.outlined(
              label: 'Desfazer',
              icon: LucideIcons.undo2,
              expand: true,
              onPressed: _undo,
            ),
          ),
          const SizedBox(width: TinoSpace.s8),
          _OutlinedIconButton(
            icon: LucideIcons.pencil,
            semanticLabel: 'Corrigir item',
            onPressed: () => context.pop(ScanEdit(applied.lineId)),
          ),
        ],
      ),
      null when _showNoRead && scan == null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TinoButton.primary(
            key: const ValueKey('no-read-type'),
            label: 'Digitar preço',
            icon: LucideIcons.keyboard,
            expand: true,
            onPressed: () => context.pop(const ScanTypeInstead()),
          ),
          const SizedBox(height: TinoSpace.s4),
          TinoButton.text(
            key: const ValueKey('no-read-retry'),
            label: 'Continuar tentando',
            expand: true,
            onPressed: () => setState(_restartNoRead),
          ),
        ],
      ),
      null => TinoButton.outlined(
        label: 'Digitar',
        icon: LucideIcons.keyboard,
        expand: true,
        onPressed: () => context.pop(const ScanTypeInstead()),
      ),
    };
    final addedReading = _scanReading;
    final showAdded =
        found == null && error == null && conflict == null && applied != null;

    return _SheetFrame(
      children: [
        _Swap(id: key, child: item),
        // Etiqueta dupla: entre o cabeçalho e a quantidade, um toque troca.
        if (found != null && found.bulkPrice != null && conflict == null)
          priceToggle(found, mode, _setMode)
        // Depois de adicionar, troca o preço do item que entrou.
        else if (showAdded && addedReading?.bulkPrice != null)
          priceToggle(addedReading!, _addedMode, _setAddedMode),
        // Atacado lido sem o mínimo: campo vazio para digitar.
        if (found != null &&
            conflict == null &&
            read!.bulkPrice != null &&
            read.bulkMin == null)
          _MinField(
            key: ValueKey(read.price),
            applied:
                mode == PriceMode.retail &&
                found.bulkMin != null &&
                _quantity >= found.bulkMin!,
            onChanged: (m) => setState(() {
              _manualMin = m;
              _minFor = read.price;
              if (_mode == PriceMode.bulk && m != null) _quantity = m;
              _scheduleAuto();
            }),
          ),
        actions,
        if (conflict != null)
          Text(
            'Confira se a etiqueta é mesmo desse produto.',
            textAlign: TextAlign.center,
            style: TinoType.caption.withColor(context.tino.textSecondary),
          ),
        if (showAdded)
          Text(
            'Já pode apontar para a próxima etiqueta.',
            textAlign: TextAlign.center,
            style: TinoType.caption.withColor(context.tino.textSecondary),
          ),
      ],
    );
  }

  /// Linha de apoio do item lido: por kg ou o aviso do atacado.
  String? _detail(TagReading r, PriceMode mode) {
    if (r.perKg) return 'Preço por kg';
    final min = r.bulkMin;
    return switch ((r.bulkPrice, min)) {
      (null, _) when mode == PriceMode.bulk =>
        'Atacado não encontrado nesta etiqueta.',
      (null, _) => null,
      (_, final m?) when mode == PriceMode.retail && _quantity >= m =>
        'Atacado aplicado a partir de $m un.',
      (_, final m?) => 'Atacado a partir de $m un.',
      _ => null,
    };
  }
}

/// Topo: fechar · pílula "N itens" + total (M4) · lanterna.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.count,
    required this.total,
    required this.torch,
    required this.onTorch,
  });
  final int count;
  final Money total;

  /// Nulo enquanto a câmera não abriu.
  final bool? torch;
  final VoidCallback onTorch;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TinoSpace.s16,
        TinoSpace.s8,
        TinoSpace.s16,
        0,
      ),
      child: Row(
        children: [
          _RoundButton(
            icon: LucideIcons.x,
            semanticLabel: 'Fechar scanner',
            onPressed: () => context.pop(),
          ),
          Expanded(
            child: Center(
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s16),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(TinoRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      count == 1 ? '1 item' : '$count itens',
                      style: TinoType.secundario.withColor(c.textSecondary),
                    ),
                    const SizedBox(width: TinoSpace.s8),
                    TinoMoneyCounter(
                      cents: total.cents,
                      format: (v) => Money(v).format(),
                      style: TinoType.corpo.withColor(c.textPrimary).money,
                      accent: c.action,
                    ),
                  ],
                ),
              ),
            ),
          ),
          _RoundButton(
            icon: LucideIcons.zap,
            semanticLabel: torch == true ? 'Desligar lanterna' : 'Lanterna',
            active: torch == true,
            onPressed: torch == null ? null : onTorch,
          ),
        ],
      ),
    );
  }
}

/// Botão só ícone em círculo `surface`, 48 × 48. Ativo muda só a cor.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.active = false,
  });
  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      selected: active,
      excludeSemantics: true,
      builder: (context, _) => Container(
        width: TinoSize.touchTarget,
        height: TinoSize.touchTarget,
        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
        child: Icon(
          icon,
          size: TinoSize.icon,
          color: onPressed == null
              ? c.textSecondary
              : active
              ? c.action
              : c.textPrimary,
        ),
      ),
    );
  }
}

/// Botão contornado só ícone, 48 × 48 (lápis "Corrigir").
class _OutlinedIconButton extends StatelessWidget {
  const _OutlinedIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      excludeSemantics: true,
      builder: (context, _) => Container(
        width: TinoSize.touchTarget,
        height: TinoSize.touchTarget,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TinoRadius.control),
          border: Border.all(
            color: c.borderStrong,
            width: TinoSize.borderWidth,
          ),
        ),
        child: Icon(icon, size: TinoSize.iconCompact, color: c.textPrimary),
      ),
    );
  }
}

/// Folha inferior fixa: raio superior 24, fundo `surface`, blocos a 16.
/// A altura acompanha o conteúdo com a mola `cartao`.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.children});
  final List<Widget> children;

  static const _sizeDuration = Duration(milliseconds: 600);
  static final _sizeCurve = TinoSpringCurve(TinoSprings.cartao, _sizeDuration);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TinoRadius.panel),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TinoSpace.s16,
            TinoSpace.s24,
            TinoSpace.s16,
            TinoSpace.s24,
          ),
          child: AnimatedSize(
            duration: _sizeDuration,
            curve: _sizeCurve,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: TinoSpace.s16),
                  child,
                ],
              ],
            ),
          ),
        ),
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

/// Ícone de check do "Adicionado ao carrinho": escala 0,3 → 1 com a mola
/// `confirmacao`.
class _CheckPop extends StatefulWidget {
  const _CheckPop({required this.color});
  final Color color;

  @override
  State<_CheckPop> createState() => _CheckPopState();
}

class _CheckPopState extends State<_CheckPop>
    with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 0.3);
  Timer? _timer;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (TinoMotion.reduced(context)) {
      _scale.value = 1;
      return;
    }
    _timer = Timer(_swapDelay, () {
      _scale.animateWith(TinoMotion.spring(TinoSprings.confirmacao, 0.3, 1));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _scale,
    child: Icon(LucideIcons.circleCheck, size: 16, color: widget.color),
  );
}

/// Item lido ou adicionado: nome 20/700, apoio, preço 700 tabular à direita.
class _ReadItem extends StatelessWidget {
  const _ReadItem({
    required this.name,
    required this.detail,
    required this.price,
    this.added = false,
  });
  final String name;
  final String? detail;
  final String price;
  final bool added;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (added)
          Padding(
            padding: const EdgeInsets.only(bottom: TinoSpace.s4),
            child: Row(
              children: [
                _CheckPop(color: c.action),
                const SizedBox(width: TinoSpace.s4),
                Flexible(
                  child: Text(
                    'Adicionado ao carrinho',
                    style: TinoType.caption.withColor(c.action),
                  ),
                ),
              ],
            ),
          ),
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TinoType.secao.withColor(c.textPrimary),
        ),
        if (detail != null)
          Text(detail!, style: TinoType.caption.withColor(c.textSecondary)),
      ],
    );
    return Semantics(
      liveRegion: added,
      label: added ? '$name, $price, adicionado' : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _Rise(child: info)),
          const SizedBox(width: TinoSpace.s12),
          _Rise(
            delay: TinoMotion.stagger,
            child: Text(
              price,
              style: TinoType.display.withColor(c.textPrimary).money,
            ),
          ),
        ],
      ),
    );
  }
}

/// Estado sem item: título e uma frase de apoio.
class _Message extends StatelessWidget {
  const _Message({required this.title, required this.detail});
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return _Rise(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TinoType.secao.withColor(c.textPrimary)),
          const SizedBox(height: TinoSpace.s4),
          Text(detail, style: TinoType.secundario.withColor(c.textSecondary)),
        ],
      ),
    );
  }
}

/// 3b · Varejo ou atacado: trilho `surface-soft` com 4 px de respiro, raio
/// 14 (docs/design-scanner); opção ativa cheia em `action`. Rótulo pequeno
/// em cima, preço embaixo.
class _PriceModeSelector extends StatelessWidget {
  const _PriceModeSelector({
    required this.retail,
    required this.bulk,
    required this.bulkMin,
    required this.selected,
    required this.onChanged,
  });
  final Money retail;
  final Money bulk;
  final int? bulkMin;
  final PriceMode selected;
  final ValueChanged<PriceMode> onChanged;

  static const _gap = TinoSpace.s4;
  static const _radius = 14.0;
  static const _height = TinoSize.inputHeight;
  static const _fade = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    Widget option(PriceMode mode, String label, Money price) {
      final active = mode == selected;
      return Expanded(
        child: TinoPressable(
          onPressed: active ? () {} : () => onChanged(mode),
          selected: active,
          semanticLabel: '$label, ${price.format()}',
          excludeSemantics: true,
          builder: (context, _) => AnimatedContainer(
            duration: _fade,
            curve: TinoCurves.easeOut,
            height: _height,
            decoration: BoxDecoration(
              color: active ? c.action : c.action.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(_radius - _gap),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TinoType.caption
                      .withColor(active ? c.onAction : c.textSecondary)
                      .weight(FontWeight.w600),
                ),
                Text(
                  price.format(),
                  maxLines: 1,
                  style: TinoType.corpo
                      .withColor(active ? c.onAction : c.textPrimary)
                      .money,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Tipo de preço',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(_gap),
        decoration: BoxDecoration(
          color: c.surfaceSoft,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: Row(
          children: [
            option(PriceMode.retail, 'Varejo', retail),
            const SizedBox(width: _gap),
            option(
              PriceMode.bulk,
              bulkMin == null ? 'Atacado' : 'Atacado · $bulkMin+ un',
              bulk,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Atacado a partir de [__] un." com o número vazio até o usuário digitar.
class _MinField extends StatelessWidget {
  const _MinField({super.key, required this.applied, required this.onChanged});
  final bool applied;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = TinoType.label.withColor(context.tino.textPrimary);
    return Row(
      children: [
        Flexible(
          child: Text(
            applied ? 'Atacado aplicado a partir de' : 'Atacado a partir de',
            style: style,
          ),
        ),
        const SizedBox(width: TinoSpace.s8),
        SizedBox(
          width: 64,
          child: TextField(
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 3,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(counterText: '', hintText: '–'),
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
    required this.locked,
    required this.searching,
  });
  final CameraController? camera;
  final int locks;
  final bool locked;

  /// 03c: pílula "Procurando o preço" abaixo do visor, no lugar do selo.
  final bool searching;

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
            child: _Viewfinder(rect: visor, locks: locks, locked: locked),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: visor.bottom + TinoSpace.s24,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  opacity: searching ? 1 : 0,
                  duration: TinoMotion.reducedFade,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: TinoSpace.s12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.tino.surface,
                      borderRadius: BorderRadius.circular(TinoRadius.pill),
                    ),
                    child: Text(
                      'Procurando o preço',
                      style: TinoType.secundario.withColor(
                        context.tino.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Recuo dos cantos ao travar, na horizontal; na vertical, × 0,55.
const _lockInset = 26.0;

/// Impulso de escala do visor ao travar (1 → ~1,06 → 1).
const _lockImpulse = 1.6;

/// Visor: quatro cantos `action` do escuro (jade-claro), traço 4, raio 16.
/// Sem animação contínua. Entra com escala 1,15 → 1 (M2) e, a cada novo
/// travamento, faz o M3a.
class _Viewfinder extends StatefulWidget {
  const _Viewfinder({
    required this.rect,
    required this.locks,
    required this.locked,
  });
  final Rect rect;
  final int locks;
  final bool locked;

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
  late final _seal = AnimationController.unbounded(vsync: this, value: 1);
  late final _sealFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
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
    if (widget.locked) _sealFade.value = 1;
    if (_reduced) return;
    _scale.animateWith(TinoMotion.spring(TinoSprings.cartao, 1.15, 1));
  }

  @override
  void didUpdateWidget(_Viewfinder old) {
    super.didUpdateWidget(old);
    if (widget.locks != old.locks) _lock();
    if (widget.locked && !old.locked) {
      _sealFade.forward();
    } else if (!widget.locked && old.locked) {
      _sealFade.reverse();
    }
  }

  /// M3a: cantos fecham na etiqueta, visor pula, cantos piscam em branco e o
  /// selo entra. Depois de 600 ms os cantos voltam ao tamanho do visor.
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
    _seal.animateWith(TinoMotion.spring(TinoSprings.confirmacao, 0.7, 1));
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
    _seal.dispose();
    _sealFade.dispose();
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
              animation: Listenable.merge([_scale, _inset, _flash]),
              builder: (context, _) => Transform.scale(
                scale: _scale.value,
                child: CustomPaint(
                  size: rect.size,
                  painter: _CornersPainter(
                    inset: _inset.value,
                    color: Color.lerp(
                      c.action,
                      c.textPrimary,
                      TinoCurves.easeOut.transform(_flash.value),
                    )!,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: rect.bottom + TinoSpace.s24,
          child: Center(
            child: FadeTransition(
              opacity: _sealFade,
              child: ScaleTransition(
                scale: _seal,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TinoSpace.s12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(TinoRadius.pill),
                  ),
                  child: Text(
                    'Preço travado',
                    style: TinoType.secundario.withColor(c.textPrimary),
                  ),
                ),
              ),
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
