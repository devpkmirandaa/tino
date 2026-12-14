# Motor de leitura do Tino

Este documento descreve como o motor de leitura de etiquetas deve funcionar, com as decisões tomadas até 14/12/2026. É uma especificação, não o código: o código atual está no projeto do Tino no PC.

## Objetivo

O usuário aponta a câmera pra etiqueta da gôndola e, num gesto só, o Tino entrega preço, nome e peso. Tudo isso rápido, com precisão e sem precisar de internet pra ler o preço.

## A etiqueta real

Foi tirada de fotos de gôndola de um mercado em João Pessoa. É amarela, e a disposição é sempre a mesma em cada rede:

```
┌──────────────────────────────────────────────┐
│ BISC RECHEADO TRELOSO F LACTA  120G          │  ← nome abreviado, caixa alta, peso no fim
│ ║║║║║║║║║║║    R$          2,00              │  ← código de barras (EAN-13) | preço grande
│ 7896213005979                                │  ← números do código
└──────────────────────────────────────────────┘
```

Dificuldades observadas:

- Plástico rasgado ou com reflexo cobrindo parte do nome.
- Código de barras pequeno, que não se lê em foto borrada ou de longe.
- Separador decimal misturado: a maioria vem com vírgula (2,00), mas algumas vêm com ponto (4.50).
- Várias etiquetas no mesmo quadro, algumas cortadas nas bordas.
- Foto tremida, com o preço legível mas o resto não.

## Fluxo de leitura

### 1. Escolher a etiqueta

- Detectar os retângulos de etiqueta no quadro.
- Ficar com a que estiver **mais no centro e inteira**. Descartar as que encostam na borda.

### 2. Ler os campos (tudo no aparelho, sem internet)

Em ordem de confiança:

1. **Preço.** É o maior número da etiqueta e fica à direita do "R$".
   - Aceitar `,` e `.` como separador decimal.
   - Confirmar o valor em mais de um quadro seguido antes de aceitar.
2. **Código de barras (EAN-13).**
   - Ler as barras primeiro.
   - Se as barras falharem, ler os 13 números impressos embaixo delas.
   - Validar sempre pelo dígito verificador e descartar a leitura se não bater.
3. **Nome da etiqueta.** Ler o texto da linha de cima.
   - Extrair o peso ou volume do fim do nome com uma regra (`120G`, `1KG`, `500ML`, `2L`), pra calcular o preço por quilo ou por litro.

### 3. Código de balança (começa com 2)

Etiquetas de carne, frios e frutas pesadas no mercado trazem **preço ou peso dentro do código**. Nesses casos:

- Detectar o prefixo 2.
- Extrair o valor do próprio código, sem consultar nada.
- O formato varia de mercado pra mercado, então o motor precisa conhecer as variações mais comuns.

### 4. Descobrir o nome do produto pelo código

O EAN não traz o nome, só um número que serve de chave. A consulta segue esta ordem:

1. **Base local.** Se o código já foi lido antes, a resposta sai na hora, sem rede.
2. **Cosmos (Bluesoft).** É a melhor cobertura de produto brasileiro e devolve descrição e foto. Exige chave e tem limite de consultas.
3. **Open Food Facts.** É grátis e aberta, e dá pra baixar a base inteira. Tem pouca cobertura de marca regional.
4. **Motor próprio.** Usa o nome lido na etiqueta, quando nenhuma base conhece o produto.

Regras da consulta:

- **A leitura nunca espera a internet.** O item entra na hora com o nome da etiqueta. Quando a consulta responde, o nome é trocado pelo nome completo.
- Toda resposta fica guardada na base local.
- Quando o usuário corrige um nome, a correção alimenta a base própria do Tino.

### 5. Entregar

- Abrir a folha do item assim que tiver imagem suficiente, com esqueletos de carregamento, pra pessoa não precisar ficar segurando o celular na etiqueta.
- Se o usuário permitir, guardar um recorte reduzido da etiqueta pra treinar a Florence.

## Florence (modelo próprio, futuro)

- Ainda não foi lançada. Hoje o Tino usa o leitor padrão.
- Ela vai ler a etiqueta inteira (nome, peso e preço) com mais precisão e velocidade.
- Treino com fotos geradas no Laboratório de etiquetas e com recortes reais, enviados só com o aceite do usuário.
- Versões: Florence 1, Florence 2 e assim por diante.

## Regras de texto

- Não usar a ideia de "travar" o preço em nenhum texto do app ou do site.
- Nos textos do app, usar "pra". "Para" fica só nos documentos formais.

## Pontos em aberto pra melhorar

- Detectar a etiqueta mais rápido e com mais robustez, apesar de reflexo, plástico e borrão.
- Quantos quadros seguidos são necessários pra confirmar o preço.
- Como reconhecer o molde de etiqueta de cada rede de mercado.
- Quais formatos do código de balança (prefixo 2) suportar.
- Como contratar o Cosmos: plano, limite e custo por consulta.
- Como organizar e sincronizar a base própria construída pelos usuários.
