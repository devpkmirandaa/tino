import 'money.dart';

enum BudgetStatus { none, within, near, over }

/// Percentual do orçamento a partir do qual a compra fica "perto do limite".
const nearBudgetPercent = 90;

/// Situação do [total] frente ao [budget] (nulo = sem orçamento).
/// Atingir exatamente o orçamento é "perto", não "estourado".
BudgetStatus budgetStatus(Money total, Money? budget) {
  if (budget == null) return BudgetStatus.none;
  if (budget.cents <= 0) throw ArgumentError("Orçamento deve ser positivo");
  if (total > budget) return BudgetStatus.over;
  if (total.cents * 100 >= budget.cents * nearBudgetPercent) {
    return BudgetStatus.near;
  }
  return BudgetStatus.within;
}

/// Percentual do orçamento já usado, arredondado para baixo (nunca mostra
/// mais do que foi gasto): 137,40 de 150,00 → 91.
int budgetUsedPercent(Money total, Money budget) {
  if (budget.cents <= 0) throw ArgumentError("Orçamento deve ser positivo");
  return total.cents * 100 ~/ budget.cents;
}

/// A barra do orçamento vai até 110%: o que passou do limite ainda aparece.
const budgetBarMaxPercent = 110;

/// Marcas fixas da barra: 90% (perto) e 100% (limite), em fração da largura.
const budgetBarNearMark = nearBudgetPercent / budgetBarMaxPercent;
const budgetBarLimitMark = 100 / budgetBarMaxPercent;

/// Largura preenchida da barra, de 0 a 1, na escala de 0 a 110%.
double budgetBarFraction(Money total, Money budget) {
  if (budget.cents <= 0) throw ArgumentError("Orçamento deve ser positivo");
  final f = total.cents * 100 / (budget.cents * budgetBarMaxPercent);
  return f.clamp(0.0, 1.0);
}

/// Frase sob a barra: "Faltam R$ X do orçamento", "R$ X pra chegar no
/// limite" (a partir de 90%), "Você chegou no limite" (exato) ou "R$ X acima
/// do orçamento".
String budgetLine(Money total, Money budget) {
  final left = budget - total;
  return switch (budgetStatus(total, budget)) {
    BudgetStatus.over => '${(total - budget).format()} acima do orçamento',
    BudgetStatus.near when left.cents == 0 => 'Você chegou no limite',
    BudgetStatus.near => '${left.format()} pra chegar no limite',
    _ => 'Faltam ${left.format()} do orçamento',
  };
}

/// Linha do orçamento no Finalizar (Folha-finalizar): "R$ X abaixo do
/// orçamento", "Bem no orçamento" (exato) ou "R$ X acima do orçamento".
/// Nulo sem orçamento.
({String text, bool over})? finishBudgetLine(Money total, Money? budget) {
  if (budget == null) return null;
  final left = budget - total;
  if (left.cents > 0) {
    return (text: '${left.format()} abaixo do orçamento', over: false);
  }
  if (left.cents == 0) return (text: 'Bem no orçamento', over: false);
  return (text: '${(total - budget).format()} acima do orçamento', over: true);
}

/// Nota curta do orçamento na pílula do scanner (Scanner-mirando):
/// "faltam R$ X", "no limite" (exato) ou "passou R$ X". Nulo sem orçamento.
String? scannerBudgetNote(Money total, Money? budget) {
  if (budget == null) return null;
  final left = budget - total;
  if (left.cents < 0) return 'passou ${(total - budget).format()}';
  if (left.cents == 0) return 'no limite';
  return 'faltam ${left.format()}';
}

/// A compra acabou de passar de 90% do orçamento por gasto: o total subiu,
/// com o mesmo orçamento, de "dentro" para "perto". Mudar o orçamento não
/// conta, e pular direto para "passou" fica com o aviso de 100%.
bool reachedNearBudget({
  required Money before,
  required Money after,
  required Money? budgetBefore,
  required Money? budgetAfter,
}) =>
    budgetAfter != null &&
    budgetBefore == budgetAfter &&
    budgetStatus(before, budgetAfter) == BudgetStatus.within &&
    budgetStatus(after, budgetAfter) == BudgetStatus.near;
