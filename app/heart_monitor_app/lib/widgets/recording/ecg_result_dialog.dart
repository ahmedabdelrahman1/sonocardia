import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/onesignal_notification_service.dart';

class EcgResultDialog extends StatefulWidget {
  final Map<String, dynamic> results;
  
  const EcgResultDialog({
    Key? key,
    required this.results,
  }) : super(key: key);

  @override
  State<EcgResultDialog> createState() => _EcgResultDialogState();
}

class _EcgResultDialogState extends State<EcgResultDialog> {
  bool _isNotifying = false;
  
  Color _getSeverityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      case 'LOW':
        return const Color.fromARGB(255, 237, 251, 45);
      default:
        return Colors.green;
    }
  }

  IconData _getSeverityIcon(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Icons.warning_amber_rounded;
      case 'MEDIUM':
        return Icons.warning_rounded;
      case 'LOW':
        return Icons.info_outline;
      default:
        return Icons.check_circle_outline;
    }
  }
  
  String _getSeverityDescription(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return 'Immediate medical attention recommended';
      case 'MEDIUM':
        return 'Consult with a healthcare provider soon';
      case 'LOW':
        return 'Monitor and discuss with doctor at next visit';
      default:
        return 'No concerning arrhythmias detected';
    }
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
      
      final doctorId = userData?['assignedDoctor'];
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
        
        print('Notification sent successfully');
        _showSnackBar('Doctor notified successfully');
      } else {
        print('OneSignal API returned error status: ${response.statusCode}');
        _showSnackBar('Failed to send notification (Status: ${response.statusCode})');
        return;
      }
      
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
    final summary = widget.results['summary'] as Map<String, dynamic>? ?? {};
    final arrhythmiaResults = widget.results['arrhythmia_results'] as List<dynamic>? ?? [];
    final beatPredictions = widget.results['beat_predictions'] as List<dynamic>? ?? [];
    
    // Safely get values with proper type checking
    final overallSeverity = summary['overall_severity']?.toString() ?? 'NORMAL';
    final heartRate = summary['average_heart_rate'];
    final totalBeats = summary['total_beats_analyzed'] ?? 0;
    
    // Get column information if available
    final columnsUsed = summary['columns_used'] as Map<String, dynamic>? ?? {};
    final lead1Column = columnsUsed['lead1'] ?? 'MLII';
    final lead2Column = columnsUsed['lead2'] ?? 'V5';
    
    return AlertDialog(
      title: const Text('ECG Analysis Results'),
      content: SingleChildScrollView(
        child: Column(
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
            // Summary section with prominent overall severity
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _getSeverityColor(overallSeverity).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _getSeverityColor(overallSeverity)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _getSeverityIcon(overallSeverity),
                        color: _getSeverityColor(overallSeverity),
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overall Severity: $overallSeverity',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: _getSeverityColor(overallSeverity),
                              ),
                            ),
                            Text(
                              _getSeverityDescription(overallSeverity),
                              style: TextStyle(
                                fontSize: 12,
                                color: _getSeverityColor(overallSeverity).withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Safe handling of heartRate
                  Text(
                    'Heart Rate: ${heartRate is num ? heartRate.toStringAsFixed(1) : heartRate ?? "Unknown"} BPM',
                  ),
                  Text('Total Beats Analyzed: $totalBeats'),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            const Text(
              'Arrhythmia Findings:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            
            // Arrhythmia findings list
            if (arrhythmiaResults.isEmpty)
              const Text('No arrhythmias detected.'),
            
            for (final section in arrhythmiaResults)
              if (section is Map<String, dynamic> && section['arrhythmias'] is List)
                for (final item in section['arrhythmias'] as List)
                  if (item is Map<String, dynamic>)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _getSeverityColor(item['severity']?.toString() ?? 'LOW').withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _getSeverityColor(item['severity']?.toString() ?? 'LOW').withOpacity(0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['type']?.toString() ?? 'Unknown Arrhythmia',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          // Safely handle confidence value
                          Text(
                            'Severity: ${item['severity'] ?? 'Unknown'} (Confidence: ${item['confidence'] is num ? (item['confidence'] * 100).toStringAsFixed(1) : '--'}%)',
                          ),
                          Text(
                            'Action: ${item['action'] ?? 'No action specified'}',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: _getSeverityColor(item['severity']?.toString() ?? 'LOW'),
                            ),
                          ),
                          Text(
                            'Description: ${item['description'] ?? 'No description available'}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
            
            const SizedBox(height: 16),
            const Text(
              'Beat Predictions:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (summary['beat_counts'] is Map)
                    for (final entry in (summary['beat_counts'] as Map).entries)
                      Text('${entry.key}: ${entry.value} beats'),
                ],
              ),
            ),
            
            // Technical details section
            const SizedBox(height: 16),
            const Text(
              'Technical Details:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall Severity Rating: $overallSeverity'),
                  Text('Columns Used: Lead1 = $lead1Column, Lead2 = $lead2Column'),
                  // Safely handle RR interval values
                  Text(
                    'Average RR Interval: ${summary['average_rr_interval'] is num ? summary['average_rr_interval'].toStringAsFixed(3) : summary['average_rr_interval'] ?? 'N/A'} sec'
                  ),
                  Text(
                    'RR Variability: ${summary['rr_interval_variability'] is num ? summary['rr_interval_variability'].toStringAsFixed(3) : summary['rr_interval_variability'] ?? 'N/A'}'
                  ),
                ],
              ),
            ),
          ],
        ),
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