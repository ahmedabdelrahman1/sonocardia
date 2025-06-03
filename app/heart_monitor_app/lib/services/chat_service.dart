import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Create or get existing chat
  Future<String> getOrCreateChat(String userId1, String userId2) async {
    // Create a consistent chat ID
    final chatId = userId1.compareTo(userId2) < 0 
        ? '${userId1}_$userId2' 
        : '${userId2}_$userId1';
    
    final chatDoc = await _firestore.collection('chats').doc(chatId).get();
    
    if (!chatDoc.exists) {
      await _firestore.collection('chats').doc(chatId).set({
        'participants': [userId1, userId2],
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
      });
    }
    
    return chatId;
  }
  
  // Mark messages as read
  Future<void> markMessagesAsRead(String chatId, String userId) async {
    final batch = _firestore.batch();
    
    final unreadMessages = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .where('senderId', isNotEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();
    
    for (final doc in unreadMessages.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    
    await batch.commit();
  }
  
  // Get unread message count
  Future<int> getUnreadCount(String userId) async {
    int totalUnread = 0;
    
    // Get all chats where user is a participant
    final chats = await _firestore
        .collection('chats')
        .where('participants', arrayContains: userId)
        .get();
    
    for (final chat in chats.docs) {
      final unreadMessages = await _firestore
          .collection('chats')
          .doc(chat.id)
          .collection('messages')
          .where('senderId', isNotEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();
      
      totalUnread += unreadMessages.docs.length;
    }
    
    return totalUnread;
  }
}