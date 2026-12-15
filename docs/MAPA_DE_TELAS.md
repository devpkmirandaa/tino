# Tino — mapa de telas

Fonte: mapa do MVP fornecido pelo usuário em 29/10/2026. Prioridades: navegação
simples, poucos toques, funcionamento offline.

Instrução do usuário: **não executar tudo de uma vez; trabalhar por etapa.** O
mapa é o destino do MVP, não autorização para construir tudo numa tarefa.

## Navegação principal

Três abas: **Comprar (inicial) · Listas · Histórico** (design/telas/canvas.json).
Ajustes abre pela engrenagem no topo do Comprar. O antigo Início virou o Comprar.

| Área | Função |
| --- | --- |
| Comprar | Aba inicial: total, orçamento, lista em uso, escanear ou digitar preços, carrinho. |
| Listas | Criar, editar e gerenciar listas e seus produtos. |
| Histórico | Compras anteriores, valores, datas e detalhe dos itens. |
| Ajustes (fora das abas) | Tema claro/escuro, preferências, permissões, dados locais, informações do app. |

## Fluxo de compra

1. Abrir o app (já cai no Comprar).
2. Nova compra → definir orçamento (opcional).
3. Scanner → apontar a câmera para a etiqueta.
4. Produto identificado → confirmar ou corrigir, se preciso.
5. Carrinho → total atualizado em tempo real.
6. Finalizar → salvar no histórico e voltar ao Comprar com o aviso
   "Compra guardada no Histórico · Ver" (Ver abre a compra).

## Telas e estados complementares

Prefira modais ou painéis inferiores para ações auxiliares; decida por interação
(o scanner não precisa ser modal só por constar aqui). São ~22 telas/estados, não
22 páginas, e esse número não obriga a criar telas extras.

- Primeira abertura: três telas curtas, opcionais.
- Listas: criar lista, editar lista, adicionar/editar item.
- Comprar: definir orçamento, scanner, correção de leitura, carrinho, editar
  produto, confirmação de finalização.
- Histórico: detalhes da compra.
- Ajustes: aparência, permissões, gerenciamento de dados.

## Decisões estabelecidas

Sem login e sem anúncios · offline, dados no aparelho · câmera pedida só no
primeiro uso do scanner · Plus Jakarta Sans, paleta Jade, ícones Lucide ·
animações fluidas e discretas · comunidade, comparação colaborativa, mapa e
nuvem ficam para versões futuras.

Princípio central: abrir o Tino, começar uma compra e registrar um preço com o
mínimo de interações.

## Etapas

- Etapa 1 (feita): base visual e navegação das cinco áreas, sem Drift, câmera,
  OCR, cálculos nem modo escuro (tokens escuros ainda indefinidos).
- Etapa 2 (feita): apresentação e primeiro acesso. Ver `ETAPA_2_APRESENTACAO.md`.
- Etapa 3 (feita): regras de cálculo, sem interface. Ver `BRIEFING_TECNICO.md`.
- Etapa 4a (feita): carrinho manual em Comprar (adicionar por unidade ou peso,
  editar, remover, conflito de preço, orçamento).
  Painéis inferiores, sem rotas novas.
- Etapa 4b (feita): compra ativa salva em Drift; fechar o app não perde a compra.
  Após mudar tabelas, rode `dart run build_runner build`.
- Etapa 5 (feita): finalizar compra (painel de confirmação) e Histórico com
  detalhe somente leitura em `/historico/:id`. Sem apagar/editar compras.
- Etapa 6 (feita): scanner ao vivo com ML Kit (texto latino, local). OCR só
  no recorte da moldura; consenso ponderado entre quadros com memória da
  etiqueta; varejo/atacado (filtro e regra "atacado é o mais barato");
  quantidade com − e +; adicionar direto do scanner. Câmera pedida no
  primeiro uso. Release exige `android/app/proguard-rules.pro` (ML Kit).
  Validado no Moto G54; meta de latência/acerto em estudo (benchmark F0).
- Etapa 6b (feita, leitura congelada em `6b35a37`): OCR só na região do
  preço após a 1ª leitura; troca de etiqueta por mudança brusca; espera do
  2º preço em etiqueta de atacado; mínimo não lido fica vazio e editável.
  Modo laboratório (7 toques no rodapé de Ajustes) compara com o QR de
  gabarito. Última rodada: preço certo 31/31, todos os campos 30/31,
  mediana ~495 ms até travar.
- Próximas: definir com o usuário, uma por vez.