import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/splitwise_engine.dart';
import 'group_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _createGroupDialog() {
    final nameController = TextEditingController();
    final membersController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Create Group"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Group Name"),
              ),
              TextField(
                controller: membersController,
                decoration: const InputDecoration(
                  labelText: "Members (comma separated)",
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                String groupName = nameController.text.trim();
                String membersText = membersController.text.trim();
                if (groupName.isEmpty || membersText.isEmpty) return;

                // Save Group to Firestore
                DocumentReference groupRef = await FirebaseFirestore.instance
                    .collection("groups")
                    .add({
                      "name": groupName,
                      "createdAt": FieldValue.serverTimestamp(),
                    });

                final memberNames = membersText.split(',');
                for (var name in memberNames) {
                  await groupRef.collection("members").add({
                    "name": name.trim(),
                  });
                }

                Navigator.pop(context);
              },
              child: const Text("Create"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Room Hisab")),
      floatingActionButton: FloatingActionButton(
        onPressed: _createGroupDialog,
        child: const Icon(Icons.group_add),
      ),

      // Load groups from Firebase instead of memory
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("groups")
            .orderBy("createdAt", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final groups = snapshot.data!.docs;

          if (groups.isEmpty) {
            return const Center(
              child: Text(
                "No Groups Yet\nTap + to create one",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18),
              ),
            );
          }

          return ListView.builder(
            itemCount: groups.length,
            itemBuilder: (context, index) {
              final groupDoc = groups[index];

              return ListTile(
                title: Text(groupDoc["name"]),
                subtitle: const Text("Tap to view details"),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GroupDetailsScreen(
                        group: Group(groupDoc["name"]), // temporary mapping
                        groupId: groupDoc.id, // needed for future operations
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
