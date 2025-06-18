import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class OneSignalNotificationService {
  // OneSignal REST API endpoint
  static const String oneSignalApiUrl = 'https://onesignal.com/api/v1/notifications';
  // Your OneSignal App ID
  static const String appId = '605fc837-7d5f-44ec-8aa7-51a01d1d02e0';
  // Get this from OneSignal Dashboard > Settings > Keys & IDs > REST API Key
  static const String restApiKey = 'os_v2_app_mbp4qn35l5cozcvhkgqb2hic4daac26tznsusj535nixo2pdmiatwvqlh2znqmme5hnsur4fl4c2mcuz55ldd37yisckbwbud3rseha'; // You need to get this from OneSignal dashboard
  
  // Initialize and save player ID when user logs in
  static Future<void> initializeAndSavePlayerId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    // Get OneSignal Player ID
    final playerId = OneSignal.User.pushSubscription.id;
    
    if (playerId != null && playerId.isNotEmpty) {
      // Save to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'oneSignalPlayerId': playerId,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      print('OneSignal Player ID saved: $playerId');
    }
  }
  
  // Send notification to specific user using REST API
  static Future<void> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      // Get user's OneSignal Player ID from Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      
      final playerId = userDoc.data()?['oneSignalPlayerId'];
      
      if (playerId == null || playerId.isEmpty) {
        print('User has no OneSignal Player ID');
        return;
      }
      
      // Send notification using REST API
      final response = await http.post(
        Uri.parse(oneSignalApiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic $restApiKey',
        },
        body: jsonEncode({
          'app_id': appId,
          'include_player_ids': [playerId],
          'contents': {'en': body},
          'headings': {'en': title},
          'data': data ?? {},
        }),
      );
      
      if (response.statusCode == 200) {
        print('Notification sent successfully to player: $playerId');
      } else {
        print('Failed to send notification: ${response.body}');
      }
      
    } catch (e) {
      print('Error sending OneSignal notification: $e');
    }
  }

  Future<String?> getAssignedDoctorId(String userId) async {
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
    return userDoc.data()?['assignedDoctorId'];
  }
}

Future<void> notifyDoctorOfAnalysis(String reportType) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;

  // Get doctor ID from user profile
  final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
  final doctorId = userDoc.data()?['assignedDoctorId'];
  final userName = userDoc.data()?['name'] ?? 'A patient';

  if (doctorId != null && doctorId.isNotEmpty) {
    await OneSignalNotificationService.sendNotificationToUser(
      userId: doctorId,
      title: 'New $reportType Analysis',
      body: '$userName has analyzed a $reportType recording. Please verify its validity.',
      data: {
        'type': 'analysis_verification',
        'reportType': reportType,
        'userId': user.uid,
        'userName': userName,
      },
    );
  }
}