import 'package:flutter/painting.dart';

/// Família do texto (Plus Jakarta Sans variável, registrada no pubspec).
const tinoFontFamily = 'PlusJakartaSans';

/// Família dos números (Inter variável, registrada no pubspec).
const tinoNumberFamily = 'Inter';

/// Escala tipográfica dos tokens v3 (design/tokens/tokens.json). Sem cor: o
/// tema aplica `text-primary` ou `text-secondary`.
abstract final class TinoType {
  // Títulos (Plus Jakarta Sans).
  static const apresentacao = TinoTypeStyle(32, 40, FontWeight.w800, -0.02);
  static const tituloTela = TinoTypeStyle(28, 32, FontWeight.w800, -0.02);
  static const tituloSecao = TinoTypeStyle(17, 22, FontWeight.w700, -0.01);

  // Texto (Plus Jakarta Sans).
  static const corpo = TinoTypeStyle(15, 22, FontWeight.w500);
  static const botao = TinoTypeStyle(16, 20, FontWeight.w700);

  /// Botão secundário de 48 da planta (15/20/700). Fora da lista do JSON,
  /// mas é o que as telas usam.
  static const botaoSecundario = TinoTypeStyle(15, 20, FontWeight.w700);
  static const secundario = TinoTypeStyle(13, 18, FontWeight.w500);
  static const rotulo = TinoTypeStyle(11, 14, FontWeight.w600, 0.02);

  // Números (Inter, algarismos de largura fixa).
  static const numeroHeroi = TinoTypeStyle(
    44,
    44,
    FontWeight.w700,
    -0.025,
    tinoNumberFamily,
  );
  static const numeroFolha = TinoTypeStyle(
    30,
    36,
    FontWeight.w700,
    -0.02,
    tinoNumberFamily,
  );
  static const preco = TinoTypeStyle(
    15,
    20,
    FontWeight.w600,
    0,
    tinoNumberFamily,
  );
  static const numeroApoio = TinoTypeStyle(
    13,
    18,
    FontWeight.w500,
    0,
    tinoNumberFamily,
  );

  // Nomes da escala antiga (manual v0.2), apontando para o estilo v3 mais
  // próximo. Saem à medida que cada tela for refeita pela planta nova.
  static const display = apresentacao;
  static const tela = tituloTela;
  static const secao = tituloSecao;
  static const subtitulo = tituloSecao;
  static const corpoForte = botao;
  static const label = botao;
  static const caption = secundario;
  static const total = numeroHeroi;

  static const all = {
    'apresentacao': apresentacao,
    'titulo-tela': tituloTela,
    'titulo-secao': tituloSecao,
    'corpo': corpo,
    'botao': botao,
    'secundario': secundario,
    'rotulo': rotulo,
    'numero-heroi': numeroHeroi,
    'numero-folha': numeroFolha,
    'preco': preco,
    'numero-apoio': numeroApoio,
  };
}

class TinoTypeStyle {
  const TinoTypeStyle(
    this.fontSize,
    this.lineHeight,
    this.fontWeight, [
    this.letterSpacingEm = 0,
    this.fontFamily = tinoFontFamily,
  ]);

  final double fontSize;
  final double lineHeight;
  final FontWeight fontWeight;

  /// Espaçamento entre letras em em (o JSON usa em; o Flutter, px).
  final double letterSpacingEm;
  final String fontFamily;

  TextStyle withColor(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: fontSize,
    height: lineHeight / fontSize,
    fontWeight: fontWeight,
    fontVariations: tinoWeightAxis(fontWeight),
    letterSpacing: letterSpacingEm == 0 ? null : letterSpacingEm * fontSize,
    fontFeatures: fontFamily == tinoNumberFamily
        ? const [FontFeature.tabularFigures()]
        : null,
    color: color,
  );
}

/// As fontes são variáveis: o eixo `wght` precisa acompanhar `fontWeight`,
/// senão o Android pode desenhar todos os pesos iguais.
List<FontVariation> tinoWeightAxis(FontWeight weight) => [
  FontVariation.weight(weight.value.toDouble()),
];

extension TinoWeight on TextStyle {
  /// Troca o peso mantendo o eixo `wght` em sincronia. Use no lugar de
  /// `copyWith(fontWeight: ...)`.
  TextStyle weight(FontWeight weight) =>
      copyWith(fontWeight: weight, fontVariations: tinoWeightAxis(weight));

  /// Aplica o eixo `wght` do peso que o estilo já tem.
  TextStyle get withWeightAxis {
    final w = fontWeight;
    return w == null ? this : weight(w);
  }
}

extension TinoMoney on TextStyle {
  /// Dinheiro: Inter, peso 700 e algarismos de largura fixa.
  TextStyle get money => weight(FontWeight.w700).copyWith(
    fontFamily: tinoNumberFamily,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
