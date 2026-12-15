import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tino_theme.dart';

/// Campo da planta v3 (Scanner-editar): rótulo 11/600 `text-secondary`
/// acima, campo de 52 com raio 16, fundo `surface-soft` e sem borda; no
/// foco, borda `border-strong` de 2.
class TinoInput extends StatelessWidget {
  const TinoInput({
    super.key,
    this.label,
    this.trailing,
    this.highlight,
    this.textCapitalization = TextCapitalization.none,
    this.controller,
    this.hint,
    this.prefix,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.autofocus = false,
    this.money = false,
    this.valueStyle,
    this.height = TinoSize.inputHeight,
    this.focusNode,
    this.leading,
  });

  /// Ícone 24 `text-secondary` à esquerda (o + de "Adicionar item").
  final IconData? leading;

  /// Altura do campo: 52 no padrão, 56 no preço da folha Digitar preço.
  final double height;
  final FocusNode? focusNode;

  /// Estilo do valor digitado no lugar do 17/700 (ex.: valor grande do
  /// orçamento).
  final TinoTypeStyle? valueStyle;

  /// Rótulo acima (11/600). Sem rótulo, a dica ([hint]) faz o papel dele,
  /// também para o leitor de tela (ex.: "Adicionar item" da Lista).
  final String? label;

  /// Botão dentro do campo, à direita (ex.: "Adicionar" da Lista).
  final Widget? trailing;

  /// Borda fixa no lugar da do foco: verdadeiro, `action` de 2; falso, sem
  /// borda mesmo focado. Nulo: segue o foco ("Adicionar item" só destaca
  /// quando há texto).
  final bool? highlight;
  final TextCapitalization textCapitalization;
  final TextEditingController? controller;
  final String? hint;

  /// Texto curto à esquerda, como "R$".
  final String? prefix;

  /// Texto curto à direita, como "kg" ou "/kg".
  final String? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Tecla de confirmar sem tirar o foco: o teclado continua aberto (ex.:
  /// "Adicionar item", um item atrás do outro).
  final VoidCallback? onEditingComplete;
  final bool autofocus;

  /// Valor em dinheiro: 700 e numerais tabulares.
  final bool money;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(TinoRadius.control),
      borderSide: BorderSide(color: color, width: width),
    );
    final type = valueStyle ?? TinoType.tituloSecao;
    final text = type.withColor(c.textPrimary);
    // Sem borda em repouso; a transparente de 2 evita o texto pular no foco.
    final none = border(c.surfaceSoft.withValues(alpha: 0), 2);
    final affix = type.withColor(c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label case final label?) ...[
          // A planta separa rótulo e campo por 6, fora da escala: 8.
          Text(label, style: TinoType.rotulo.withColor(c.textSecondary)),
          const SizedBox(height: TinoSpace.s8),
        ],
        TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          textCapitalization: textCapitalization,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          cursorColor: c.action,
          style: money ? text.money : text,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.surfaceSoft,
            hintText: hint,
            hintStyle: affix,
            prefixText: prefix == null ? null : '$prefix ',
            // O "R$" fica em 17/600 mesmo com valor grande (Folha-orcamento).
            prefixStyle: TinoType.tituloSecao.withColor(c.textSecondary).money,
            suffixText: suffix,
            suffixStyle: TinoType.corpo.withColor(c.textSecondary),
            prefixIcon: leading == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(
                      left: TinoSpace.s16,
                      right: TinoSpace.s8,
                    ),
                    child: Icon(
                      leading,
                      size: TinoSize.icon,
                      color: c.textSecondary,
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(),
            suffixIcon: trailing,
            // Largura livre: o botão some sem deixar espaço reservado.
            suffixIconConstraints: const BoxConstraints(
              minHeight: TinoSize.touchTarget,
            ),
            constraints: BoxConstraints(minHeight: height),
            // Centraliza a linha do texto na altura. A planta recua 14 dos
            // lados, fora da escala: 16.
            contentPadding: EdgeInsets.fromLTRB(
              leading == null ? TinoSpace.s16 : 0,
              (height - type.lineHeight) / 2,
              TinoSpace.s16,
              (height - type.lineHeight) / 2,
            ),
            border: none,
            enabledBorder: highlight == true ? border(c.action, 2) : none,
            focusedBorder: switch (highlight) {
              true => border(c.action, 2),
              false => none,
              null => border(c.borderStrong, 2),
            },
          ),
        ),
      ],
    );
  }
}
