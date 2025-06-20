import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'onesignal_notification_service.dart'; // Import centralized config

class DoctorNotificationService {
  // Remove duplicate constants - use centralized config instead

  /// Sends notification from doctor to patient about report approval/rejection
  static Future<bool> notifyPatientAboutReportReview({
    required String patientId,
    required String reportId,
    required String reportType,
    required bool isApproved,
    String? doctorName,
  }) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        print('No current user found');
        return false;
      }

      print(
          'Doctor ${currentUser.uid} reviewing report for patient: $patientId');

      // Get patient data
      final patientDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get();

      if (!patientDoc.exists) {
        print('Patient document does not exist for ID: $patientId');
        return false;
      }

      final patientData = patientDoc.data();
      final patientPlayerId = patientData?['oneSignalPlayerId'];
      final patientName = patientData?['name'] ?? 'Patient';

      print('Patient OneSignal Player ID: $patientPlayerId');

      if (patientPlayerId == null || patientPlayerId.isEmpty) {
        print('Patient has no OneSignal Player ID');
        return false;
      }

      // Get doctor name if not provided
      String doctorDisplayName = doctorName ?? 'Your doctor';
      if (doctorName == null) {
        final doctorDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .get();

        if (doctorDoc.exists) {
          final doctorData = doctorDoc.data();
          doctorDisplayName = doctorData?['name'] ?? 'Your doctor';
        }
      }

      // Update report status in Firestore
      await _updateReportStatus(
          reportId, isApproved, currentUser.uid, doctorDisplayName);

      // Prepare notification content
      final String status = isApproved ? 'approved' : 'rejected';
      final String title =
          isApproved ? 'Report Approved ✓' : 'Report Needs Attention ⚠️';

      final String message = isApproved
          ? '$doctorDisplayName has reviewed and approved your ${reportType.toUpperCase()} report.'
          : '$doctorDisplayName has reviewed your ${reportType.toUpperCase()} report and recommends further consultation.';

      print('Sending notification to patient: $patientName');
      print('Notification message: $message');

      // Send notification via OneSignal using centralized config
        final response = await http.post(
        Uri.parse(OneSignalNotificationService.oneSignalApiUrl), // Use from other class
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic ${OneSignalNotificationService.restApiKey}', // Use from other class
        },
        body: jsonEncode({
          'app_id': OneSignalNotificationService.appId, // Use from other class
          'include_player_ids': [patientPlayerId],
          'contents': {'en': message},
          'headings': {'en': title},
          'data': {
            'type': 'report_review',
            'reportId': reportId,
            'reportType': reportType,
            'status': status,
            'doctorId': currentUser.uid,
            'doctorName': doctorDisplayName,
            'patientId': patientId,
          },
        }),
      );

      print('OneSignal API Response Status: ${response.statusCode}');
      print('OneSignal API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        // Enhanced error checking
        if (responseData['recipients'] != null) {
          print('Recipients count: ${responseData['recipients']}');
          if (responseData['recipients'] == 0) {
            print('No recipients received the notification');
            return false;
          }
        }

        if (responseData['invalid_player_ids'] != null &&
            responseData['invalid_player_ids'].isNotEmpty) {
          print(
              'Invalid Player IDs found: ${responseData['invalid_player_ids']}');
          return false;
        }

        if (responseData['errors'] != null &&
            responseData['errors'].isNotEmpty) {
          print('OneSignal returned errors: ${responseData['errors']}');
          return false;
        }

        print('Notification sent successfully to patient');
        return true;
      } else {
        print('OneSignal API returned error status: ${response.statusCode}');
        print('Error response: ${response.body}');
        return false;
      }
     } catch (e) {
      print('Error sending notification to patient: $e');
      return false;
    }
  }

  /// Updates the report status in Firestore
  static Future<void> _updateReportStatus(String reportId, bool isApproved,
      String doctorId, String doctorName) async {
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .doc(reportId)
          .update({
        'doctorApproved': isApproved,
        'reviewedBy': doctorId,
        'reviewedByName': doctorName,
        'reviewedAt': FieldValue.serverTimestamp(),
        'status': isApproved ? 'approved' : 'rejected',
      });

      print('Report status updated in Firestore');
    } catch (e) {
      print('Error updating report status: $e');
    }
  }

  /// Gets all reports that need doctor review
  static Future<List<Map<String, dynamic>>> getPendingReports(
      String doctorId) async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('reports')
          .where('assignedDoctor', isEqualTo: doctorId)
          .where('doctorApproved', isNull: true)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data(),
              })
          .toList();
    } catch (e) {
      print('Error getting pending reports: $e');
      return [];
    }
  }
}
