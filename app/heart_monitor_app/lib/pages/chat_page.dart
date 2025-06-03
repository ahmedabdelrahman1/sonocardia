import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';

class ChatPage extends StatelessWidget {
  final String chatId;
  final String recipientName;
  final String recipientId;

  const ChatPage({
    super.key,
    required this.chatId,
    required this.recipientName,
    required this.recipientId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(recipientName),
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(recipientId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Text(
                    'Loading...',
                    style: TextStyle(fontSize: 12),
                  );
                }

                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return const Text(
                    'Offline',
                    style: TextStyle(fontSize: 12),
                  );
                }

                final userData = snapshot.data!.data() as Map<String, dynamic>;
                final isOnline = userData['isOnline'] ?? false;
                final lastSeen =
                    userData['lastSeen']?.toDate() ?? DateTime.now();

                return Text(
                  isOnline
                      ? 'Online'
                      : 'Last seen ${_formatLastSeen(lastSeen)}',
                  style: const TextStyle(fontSize: 12),
                );
              },
            ),
          ],
        ),
        backgroundColor: Colors.blueAccent,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .doc(chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No messages yet.'));
                }

                final messages = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final text = message['text'] ?? '';
                    final senderId = message['senderId'] ?? '';
                    final timestamp =
                        message['timestamp']?.toDate() ?? DateTime.now();
                    final isDoctor =
                        senderId == FirebaseAuth.instance.currentUser!.uid;
                    final isRead = message['isRead'] ??
                        false; // Handle missing isRead field

                    return Container(
                      margin: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 8,
                      ),
                      child: Align(
                        alignment: isDoctor
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: isDoctor
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDoctor
                                    ? Colors.blueAccent
                                    : Colors.grey[300],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                text,
                                style: TextStyle(
                                  color:
                                      isDoctor ? Colors.white : Colors.black87,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formatTimestamp(timestamp),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                if (isDoctor && isRead)
                                  const Icon(
                                    Icons.done_all,
                                    size: 12,
                                    color: Colors.blue,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          _buildMessageInput(context),
        ],
      ),
    );
  }

  Widget _buildMessageInput(BuildContext context) {
    final TextEditingController messageController = TextEditingController();

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: messageController,
              decoration: InputDecoration(
                hintText: 'Type a message...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: Colors.blueAccent,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: () async {
                if (messageController.text.isNotEmpty) {
                  final message = messageController.text;
                  final currentUserId = FirebaseAuth.instance.currentUser!.uid;
                  
                  // Add message to Firestore
                  await FirebaseFirestore.instance
                      .collection('chats')
                      .doc(chatId)
                      .collection('messages')
                      .add({
                    'text': message,
                    'senderId': currentUserId,
                    'timestamp': FieldValue.serverTimestamp(),
                    'isRead': false,
                  });
                  
                  // Get current user details for notification
                  String currentUserName = 'User';
                  
                  try {
                    // First try to get from users collection
                    final userDoc = await FirebaseFirestore.instance
                        .collection('users')
                        .doc(currentUserId)
                        .get();
                    
                    if (userDoc.exists) {
                      currentUserName = userDoc.data()?['name'] ?? 
                                      userDoc.data()?['username'] ?? 
                                      'User';
                    } else {
                      // If not in users, check doctors collection
                      final doctorDoc = await FirebaseFirestore.instance
                          .collection('doctors')
                          .doc(currentUserId)
                          .get();
                      
                      if (doctorDoc.exists) {
                        currentUserName = doctorDoc.data()?['name'] ?? 
                                        doctorDoc.data()?['username'] ?? 
                                        'Doctor';
                        // Prefix with Dr. if it's a doctor
                        if (!currentUserName.startsWith('Dr.')) {
                          currentUserName = 'Dr. $currentUserName';
                        }
                      }
                    }
                  } catch (e) {
                    print('Error getting user details: $e');
                  }
                  
                  // Send notification to recipient
                  final firebaseService = FirebaseService();
                  await firebaseService.sendChatNotification(
                    recipientId: recipientId,
                    senderName: currentUserName,
                    message: message,
                    chatId: chatId,
                  );
                  
                  // Update last message in chat document for chat list
                  await FirebaseFirestore.instance
                      .collection('chats')
                      .doc(chatId)
                      .update({
                    'lastMessage': message,
                    'lastMessageTime': FieldValue.serverTimestamp(),
                    'lastMessageSenderId': currentUserId,
                  });
                  
                  messageController.clear();
                }
              },
                          ),
          ),
        ],
      ),
    );
  }

  // Format the timestamp for display
  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  // Format the last seen timestamp
  String _formatLastSeen(DateTime lastSeen) {
    final now = DateTime.now();
    final difference = now.difference(lastSeen);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}
