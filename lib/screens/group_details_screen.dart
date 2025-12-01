import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/splitwise_engine.dart';

class GroupDetailsScreen extends StatefulWidget {
  final Group group;
  final String groupId;

  const GroupDetailsScreen({
    super.key,
    required this.group,
    required this.groupId,
  });

  @override
  State<GroupDetailsScreen> createState() => _GroupDetailsScreenState();
}

class _GroupDetailsScreenState extends State<GroupDetailsScreen> {
  // Convert Firestore -> Group Model
  void _syncGroupData(
    QuerySnapshot membersSnapshot,
    QuerySnapshot expensesSnapshot,
  ) {
    // Store proper Member(id, name)
    widget.group.members = membersSnapshot.docs.map((m) {
      return Member(m.id, m['name']);
    }).toList();

    widget.group.expenses = expensesSnapshot.docs.map((e) {
      String desc = e['description'];
      double amount = e['amount'];
      String paidByName = e['paidBy'];
      List<dynamic> sharedByNames = e['sharedBy'];

      // Find Member by name
      Member paidBy = widget.group.members.firstWhere(
        (m) => m.name == paidByName,
        orElse: () => Member("unknown", paidByName),
      );

      // Match shared users by name
      List<Member> sharedMembers = widget.group.members
          .where((m) => sharedByNames.contains(m.name))
          .toList();

      return Expense(desc, amount, paidBy, sharedMembers);
    }).toList();
  }

  // Add Expense
  void _openAddExpenseDialog() {
    final descController = TextEditingController();
    final amountController = TextEditingController();
    Member? paidBy;
    List<Member> sharedList = [];

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text("Add Expense"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: "Description"),
              ),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Amount"),
              ),
              const SizedBox(height: 10),
              DropdownButton<Member>(
                hint: const Text("Paid by"),
                value: paidBy,
                items: widget.group.members
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.name)))
                    .toList(),
                onChanged: (value) {
                  setStateDialog(() => paidBy = value);
                },
              ),
              const SizedBox(height: 10),
              const Text("Shared by"),
              Column(
                children: widget.group.members.map((m) {
                  return CheckboxListTile(
                    value: sharedList.contains(m),
                    title: Text(m.name),
                    onChanged: (checked) {
                      setStateDialog(() {
                        checked! ? sharedList.add(m) : sharedList.remove(m);
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              child: const Text("Add"),
              onPressed: () async {
                if (descController.text.trim().isEmpty ||
                    amountController.text.trim().isEmpty ||
                    paidBy == null ||
                    sharedList.isEmpty)
                  return;

                await FirebaseFirestore.instance
                    .collection("groups")
                    .doc(widget.groupId)
                    .collection("expenses")
                    .add({
                      "description": descController.text.trim(),
                      "amount": double.parse(amountController.text),
                      "paidBy": paidBy!.name,
                      "sharedBy": sharedList.map((m) => m.name).toList(),
                      "createdAt": FieldValue.serverTimestamp(),
                    });

                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  // Delete Expense
  void _deleteExpense(String id) {
    FirebaseFirestore.instance
        .collection("groups")
        .doc(widget.groupId)
        .collection("expenses")
        .doc(id)
        .delete();
  }

  // Add Member
  void _addMemberDialog() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Add Member"),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: "Name"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            child: const Text("Add"),
            onPressed: () async {
              if (controller.text.trim().isEmpty) return;
              await FirebaseFirestore.instance
                  .collection("groups")
                  .doc(widget.groupId)
                  .collection("members")
                  .add({"name": controller.text.trim()});
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final membersStream = FirebaseFirestore.instance
        .collection("groups")
        .doc(widget.groupId)
        .collection("members")
        .snapshots();

    final expensesStream = FirebaseFirestore.instance
        .collection("groups")
        .doc(widget.groupId)
        .collection("expenses")
        .orderBy("createdAt", descending: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: _addMemberDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: _openAddExpenseDialog,
      ),
      body: StreamBuilder(
        stream: membersStream,
        builder: (context, memberSnapshot) {
          if (!memberSnapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          return StreamBuilder(
            stream: expensesStream,
            builder: (context, expenseSnapshot) {
              if (!expenseSnapshot.hasData)
                return const Center(child: CircularProgressIndicator());

              _syncGroupData(memberSnapshot.data!, expenseSnapshot.data!);
              final settlements = widget.group.simplifyDebts();

              return ListView(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      "Expenses",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),

                  ...expenseSnapshot.data!.docs.map((doc) {
                    // Find expense object from synced data
                    Expense exp = widget.group.expenses.firstWhere(
                      (e) =>
                          e.description == doc['description'] &&
                          e.amount == doc['amount'],
                    );

                    final sharedNames = exp.sharedBy
                        .map((m) => m.name)
                        .join(", ");

                    return ListTile(
                      title: Text(exp.description),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("₹${exp.amount.toStringAsFixed(2)}"),
                          Text("Paid by: ${exp.paidBy.name}"),
                          Text("Shared by: $sharedNames"),
                        ],
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deleteExpense(doc.id),
                      ),
                    );
                  }),

                  const Divider(height: 24),

                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      "Settlements",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),

                  settlements.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: Center(child: Text("No settlements yet")),
                        )
                      : Column(
                          children: settlements
                              .map((s) => ListTile(title: Text(s.toString())))
                              .toList(),
                        ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
