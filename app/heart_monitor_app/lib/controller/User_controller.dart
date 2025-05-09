import 'package:cloud_firestore/cloud_firestore.dart';

class UserController {
  Future<List<Map<String, dynamic>>> fetchUsers() async {
    final snapshot = await FirebaseFirestore.instance.collection('users').get();

    return snapshot.docs.map((doc) {
      return {
        'id': doc.id, // Document ID (userId)
        ...doc.data(),
      };
    }).toList();
  }
}
