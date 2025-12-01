import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<String> createGroup(String name) async {
    DocumentReference ref = await _db.collection("groups").add({
      "name": name,
      "createdAt": FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> addMember(String groupId, String name) async {
    await _db.collection("groups").doc(groupId).collection("members").add({
      "name": name,
    });
  }

  Future<void> addExpense(
    String groupId,
    String desc,
    double amount,
    String paidBy,
    List<String> sharedBy,
  ) async {
    await _db.collection("groups").doc(groupId).collection("expenses").add({
      "description": desc,
      "amount": amount,
      "paidBy": paidBy,
      "sharedBy": sharedBy,
      "timestamp": FieldValue.serverTimestamp(),
    });
  }
}
