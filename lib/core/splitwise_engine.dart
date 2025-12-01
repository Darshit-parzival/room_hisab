import 'dart:math';

class Member {
  String id;
  String name;

  Member(this.id, this.name);

  @override
  String toString() => name;

  @override
  bool operator ==(Object other) => other is Member && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class Expense {
  String description;
  double amount;
  Member paidBy;
  List<Member> sharedBy;

  Expense(this.description, this.amount, this.paidBy, this.sharedBy);
}

class Balance {
  Member member;
  double amount;
  Balance(this.member, this.amount);
}

class Settlement {
  Member from;
  Member to;
  double amount;

  Settlement(this.from, this.to, this.amount);

  @override
  String toString() =>
      "${from.name} pays ${to.name}: ₹${amount.toStringAsFixed(2)}";
}

class Group {
  String name;
  List<Member> members = [];
  List<Expense> expenses = [];

  // Store partial settlements without deleting original expenses
  Map<Member, double> settledAdjustments = {};

  Group(this.name);

  // Fix: Local add should support id
  void addMember(String id, String name) {
    members.add(Member(id, name));
  }

  void renameGroup(String newName) {
    name = newName;
  }

  void addExpense(
    String desc,
    double amount,
    Member paidBy,
    List<Member> sharedBy,
  ) {
    expenses.add(Expense(desc, amount, paidBy, sharedBy));
  }

  Map<Member, double> calculateBalances() {
    Map<Member, double> balances = {for (var m in members) m: 0.0};

    for (var expense in expenses) {
      double share = expense.amount / expense.sharedBy.length;

      balances[expense.paidBy] = balances[expense.paidBy]! + expense.amount;

      for (var m in expense.sharedBy) {
        balances[m] = balances[m]! - share;
      }
    }

    settledAdjustments.forEach((member, adj) {
      balances[member] = (balances[member] ?? 0) + adj;
    });

    return balances;
  }

  List<Settlement> simplifyDebts() {
    final rawBalances = calculateBalances();

    List<Balance> creditors = [];
    List<Balance> debtors = [];

    rawBalances.forEach((member, amount) {
      if (amount > 0) {
        creditors.add(Balance(member, amount));
      } else if (amount < 0) {
        debtors.add(Balance(member, amount));
      }
    });

    List<Settlement> settlements = [];
    int i = 0, j = 0;

    while (i < creditors.length && j < debtors.length) {
      var credit = creditors[i];
      var debt = debtors[j];

      double amount = min(credit.amount, -debt.amount);

      settlements.add(Settlement(debt.member, credit.member, amount));

      credit.amount -= amount;
      debt.amount += amount;

      if (credit.amount == 0) i++;
      if (debt.amount == 0) j++;
    }

    return settlements;
  }

  void settlePayment(Settlement s) {
    settledAdjustments[s.from] = (settledAdjustments[s.from] ?? 0) + s.amount;
    settledAdjustments[s.to] = (settledAdjustments[s.to] ?? 0) - s.amount;
  }
}
