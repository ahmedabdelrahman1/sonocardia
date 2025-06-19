import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/onesignal_notification_service.dart';

class ClassificationResultDialog extends StatefulWidget {
  final Map<String, dynamic> results;
  
  const ClassificationResultDialog({
    Key? key,
    required this.results,
  }) : super(key: key);

  @override
  State<ClassificationResultDialog> createState() => _ClassificationResultDialogState();
}

class _ClassificationResultDialogState extends State<ClassificationResultDialog> {
  bool _isNotifying = false;

  String _mapLabel(dynamic rawLabel) {
    const List<String> classLabels = [
      'abnormal',
      'artifact',
      'murmur',
      'normal',
    ];
    
    int? idx;
    if (rawLabel is int) {
      idx = rawLabel;
    } else if (rawLabel is String) {
      // pull digits out of e.g. "class 1" or "1"
      final m = RegExp(r'\d+').firstMatch(rawLabel);
      if (m != null) idx = int.tryParse(m.group(0)!);
    }
    if (idx != null) {
      // handle both 0-based and 1-based indices
      if (idx >= 0 && idx < classLabels.length) {
        return classLabels[idx];
      }
      if (idx > 0 && idx <= classLabels.length) {
        return classLabels[idx - 1];
      }
    }
    // fallback to whatever was returned
    return rawLabel.toString();
  }

  Future<void> _notifyDoctor() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('No current user found');
      _showSnackBar('Error: No user logged in');
      return;
    }

    setState(() {
      _isNotifying = true;
    });

    try {
      print('Current user ID: ${user.uid}');
      
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      print('User document exists: ${userDoc.exists}');
      
      if (!userDoc.exists) {
        print('User document does not exist');
        _showSnackBar('Error: User profile not found');
        return;
      }
      
      final userData = userDoc.data();
      print('User data: $userData');
      
      final doctorId = userDoc.data()?['assignedDoctor'];
      final userName = userData?['name'] ?? 'A patient';
      
      print('Doctor ID: $doctorId');
      print('User name: $userName');
      
      if (doctorId == null || doctorId.isEmpty) {
        print('No assigned doctor ID found');
        _showSnackBar('No assigned doctor found');
        return;
      }

      // Check if doctor exists
      final doctorDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(doctorId)
          .get();
      
      print('Doctor document exists: ${doctorDoc.exists}');
      
      if (!doctorDoc.exists) {
        print('Doctor document does not exist for ID: $doctorId');
        _showSnackBar('Error: Assigned doctor not found');
        return;
      }
      
      final doctorData = doctorDoc.data();
      print('Doctor data: $doctorData');
      
      final doctorPlayerId = doctorData?['oneSignalPlayerId'];
      print('Doctor OneSignal Player ID: $doctorPlayerId');
      
      if (doctorPlayerId == null || doctorPlayerId.isEmpty) {
        print('Doctor has no OneSignal Player ID');
        _showSnackBar('Doctor cannot receive notifications');
        return;
      }

      print('Attempting to send notification to doctor ID: $doctorId');
      print('Using OneSignal Player ID: $doctorPlayerId');

      // Send notification directly using the player ID we already have
      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic ${OneSignalNotificationService.restApiKey}',
        },
        body: jsonEncode({
          'app_id': OneSignalNotificationService.appId,
          'include_player_ids': [doctorPlayerId],
          'contents': {'en': '$userName has analyzed an ECG recording. Please verify its validity.'},
          'headings': {'en': 'New ECG Analysis'},
          'data': {
            'type': 'analysis_verification',
            'reportType': 'ecg',
            'userId': user.uid,
            'userName': userName,
          },
        }),
      );

      print('OneSignal API Response Status: ${response.statusCode}');
      print('OneSignal API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print('OneSignal Response Data: $responseData');
        
        if (responseData['errors'] != null && responseData['errors'].isNotEmpty) {
          print('OneSignal returned errors: ${responseData['errors']}');
          _showSnackBar('Notification failed: ${responseData['errors']}');
          return;
        }
      } else {
        print('OneSignal API returned error status: ${response.statusCode}');
        _showSnackBar('Failed to send notification (Status: ${response.statusCode})');
        return;
      }
      
      print('Notification sent successfully');
      _showSnackBar('Doctor notified successfully');
      
    } catch (e) {
      print('Error sending notification: $e');
      _showSnackBar('Error: Failed to notify doctor');
    } finally {
      if (mounted) {
        setState(() {
          _isNotifying = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final raw = widget.results['prediction']['label'] ?? widget.results['prediction']['class_label'];
    final text = _mapLabel(raw);
    
    return AlertDialog(
      title: const Text('Heart Sound Classification Results'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Disclaimer section
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  color: Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'These results are preliminary and require doctor approval for final diagnosis.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange[800],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Predicted Class: $text',
               style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Confidence: ${(widget.results['prediction']['confidence'] * 100).toStringAsFixed(2)}%'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isNotifying ? null : () async {
            await _notifyDoctor();
            if (mounted) {
              Navigator.of(context).pop();
            }
          },
          child: _isNotifying 
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Close'),
        ),
      ],
    );
  }
}