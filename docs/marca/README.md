# Tino

**Comprar bem começa antes.**

Aplicativo brasileiro gratuito, sem anúncios e open source. A câmera identifica preços no supermercado; soma automática durante a compra, listas, orçamento e cálculo de itens por peso. No futuro: mapa de mercados, colaboração e comparação de preços. Público prioritário: jovens adultos brasileiros.

> Fonte: estudos de design aprovados em 12 nov 2026 (cores, tipografia, iconografia, movimento, som, espaço e forma) e a planta corrigida das telas (14 dez 2026). Valores em `design/tokens/tokens.json` (v3); telas em `design/telas/`. Substituem o *Manual de marca provisório v0.2* (24 out 2026), que vale só para o que não foi revisto: essência, voz, símbolo e wordmark.

| Área | Situação |
| --- | --- |
| Paleta, tokens claro/escuro | definida (v3) |
| Tipografia | definida (v3) |
| Espaçamento, raios, medidas | definidos (v3) |
| Iconografia | definida (v3) |
| Motion | direção fechada; molas em `design/motion/motion.md` |
| Telas | planta corrigida em `design/telas/` |
| Símbolo (saúva) | conceito definido; desenho pendente |
| Wordmark "Tino" | desenhado (positivo e negativo) |
| Lockups, área de proteção, tamanhos mínimos | pendentes |
| Ícone do app | não existe ainda |

## Essência

Conceito: sensatez, discernimento, prudência, previsão e orientação.

Personalidade: sensata, simples, ágil, amigável, serena, transparente e colaborativa.

Linguagem: minimalista, geométrica, contemporânea, funcional, amigável, sem frieza corporativa. O app é todo plano, sem degradê.

### Voz

O Tino fala como alguém prudente do lado de quem compra: frase curta, verbo no imperativo gentil, número em destaque, nada de exclamação vendedora.

- Sim: "Aponte a câmera para a etiqueta." · "Faltam R$ 32,60 do orçamento." · "Não deu pra ler o preço. Quer digitar?"
- Não: "Uau! Economize já!!" · "Ops, algo deu errado 😅" · jargão técnico em mensagens de erro.

## Símbolo e marca

Símbolo escolhido: **formiga saúva (Atta)**, metáfora de coleta, organização, inteligência coletiva e cooperação. Deve ser original, sintético, geométrico, escalável, sem estética infantil ou caricata.

**O símbolo vetorial da saúva ainda não existe.** Não desenhar saúva provisória em telas, e não confundir a saúva com ícones funcionais da interface.

### Wordmark

O wordmark "Tino" é desenho próprio (não é texto em Plus Jakarta Sans): minúsculo, geométrico, terminais arredondados, pingo do i em círculo. Sempre usar o arquivo, nunca recompor com fonte.

- Positivo `tino-wordmark.svg`: fundos claros.
- Negativo `tino-wordmark-negativo.svg`: fundos escuros.
- Sem distorcer, contornar, aplicar sombra ou outras cores.
- Pendente: os arquivos ainda usam as tintas do v0.2 (#16221F e #F5F7F6); a paleta v3 pede `neutro-escuro` #111E19 e `neutro-claro` #F3F8F6.

Próximos entregáveis: 1. símbolo vetorial da saúva; 2. lockups símbolo + wordmark; 3. versões, área de proteção, tamanhos mínimos e monocromia; 4. ícone do app, splash e aplicações claro/escuro.

## Cor

Paleta oficial: `verde-tino` #1F6A4F, `verde-tino-claro` #9CDBBE, `indigo` #445DAD, `indigo-claro` #A1B4F8, `neutro-claro` #F3F8F6, `neutro-escuro` #111E19.

Na interface, use sempre os tokens semânticos, nunca o hex da paleta direto:

- Fundo de tela `canvas`; cartões, grupos, folhas e campos `surface`; um tom acima `surface-soft`.
- Texto `text-primary`; apoio e ícone inativo `text-secondary`.
- `action` é a única cor de ação, com `on-action` por cima e `action-pressed` ao pressionar. Fundo verde suave `action-soft` com `action-soft-text`.
- Informação: `info` (índigo) em ícone e texto curto, nunca botão; fundo `info-soft` com `info-soft-text` (lista em uso, avisos neutros).
- Atenção: `warning` só em barra e ícone; texto em `warning-text`.
- Excedido e excluir: `danger`, `danger-text`, `danger-soft`.
- `border` é divisória decorativa (abaixo de 3:1); contornos de controle usam `border-strong`. Trilha de barras `track`. Véu de folhas `scrim`, que substitui a sombra.
- Scanner sempre escuro: `scanner-canvas` e `scanner-ink`.

O escuro é quase neutro (croma 0,005 em OKLCH), quase preto com leve tom verde, nunca preto puro.

## Tipografia

**Plus Jakarta Sans** no texto e **Inter** nos números, as duas SIL OFL 1.1.

| Estilo | px / altura | Peso | Família |
| --- | --- | --- | --- |
| apresentação | 32 / 40 | 800 | Jakarta |
| título de tela | 28 / 32 | 800 | Jakarta |
| título de seção | 17 / 22 | 700 | Jakarta |
| corpo | 15 / 22 | 500 | Jakarta |
| botão | 16 / 20 | 700 | Jakarta |
| secundário | 13 / 18 | 500 | Jakarta |
| rótulo | 11 / 14 | 600 | Jakarta |
| número herói | 44 / 44 | 700 | Inter |
| número da folha | 30 / 36 | 700 | Inter |
| preço | 15 / 20 | 600 | Inter |
| número de apoio | 13 / 18 | 500 | Inter |

Números sempre com algarismos de largura fixa e preço alinhado à direita em listas. No total, "R$" a 46% do tamanho, alinhado ao topo.

## Espaçamento e geometria

Múltiplos de 4: 2, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64. Margem de tela 16, dentro de cartão 16, entre blocos 12, antes de título de seção 24, laterais da folha 20.

Raios: selo 8, item dentro de cartão 12, campo 16, cartão 24, topo da folha 28, pílula 999 (botões, botões redondos, barra de orçamento). Canto de dentro = canto de fora − margem.

Medidas: toque mínimo 48, botão principal 56, campo 52, linha de item 64, barra de orçamento 12. Bordas 1 px.

## Iconografia

**Material Symbols Rounded**, peso 400, 24 px (20 dentro de linha e de texto; 40 em estado vazio, peso 300). O ícone ativo preenche (FILL 1); o inativo é contorno (FILL 0) em `text-secondary`. A troca de cor e preenchimento leva `tempo-medio` (250 ms).

## Motion

Mola em posição e tamanho (`design/motion/motion.md`); tempos só para cor e opacidade: curto 150 ms, médio 250 ms, esqueleto 1300 ms (a única animação linear). Respeitar movimento reduzido e evitar animação contínua no scanner.

## Acessibilidade

Metas: WCAG AA; texto ≥4,5:1; controles e ícones ≥3:1; toque 48×48 dp; escala dinâmica de texto; estados que não dependam só de cor. Os pares de texto dos tokens v3 passam AA nos dois temas.

## Continuidade

Preserve tudo que está definido. Não invente símbolo, lockup, ícone do app ou componentes fora da planta. Ao propor mudança, justifique e peça aprovação antes de substituir tokens ou escolhas.
