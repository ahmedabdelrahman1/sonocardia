import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/ai_report.dart';

class ReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Uuid _uuid = Uuid();
  
  // Add this method to the ReportService class:
Future<void> updateReportApproval(String userId, String reportId, bool approved, String comments) async {
  try {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('reports')
        .doc(reportId)
        .update({
      'sourceData.doctor_approved': approved,
      'sourceData.doctor_comments': comments,
    });
  } catch (e) {
    print('Error updating report approval: $e');
    rethrow;
  }
}
  // Save a new AI report to Firestore
  Future<String> saveReport(String userId, String reportType, String reportText, Map<String, dynamic> sourceData) async {
    try {
      final reportId = _uuid.v4();
      // Extract file info based on report type
      dynamic fileInfo;
      if (reportType == 'classification') {
        // Try to get from raw_result or top-level
        final raw = sourceData['raw_result'] ?? sourceData;
        final url = raw['recording_url'] ?? raw['recordingUrl'] ?? raw['audioUrl'] ?? '';
        final fileName = url.isNotEmpty ? url.split('/').last : '';
        final fileType = fileName.contains('.') ? fileName.split('.').last : '';
        fileInfo = {
          'url': url,
          'fileName': fileName,
          'fileType': fileType,
        };
      } else if (reportType == 'ecg') {
        final results = sourceData['results'] ?? sourceData;
        final url = results['ecg_file'] ?? results['ecgFile'] ?? '';
        final fileName = url.isNotEmpty ? url.split('/').last : '';
        final fileType = fileName.contains('.') ? fileName.split('.').last : 'csv';
        fileInfo = {
          'url': url,
          'fileName': fileName,
          'fileType': fileType,
        };
      } else if (reportType == 'murmur') {
        final results = sourceData['results'] ?? sourceData;
        final valveRecordings = results['valve_recordings'] ?? {};
        // Map of valve to file info
        fileInfo = {};
        valveRecordings.forEach((valve, url) {
          final fileName = url != null && url.isNotEmpty ? url.split('/').last : '';
          final fileType = fileName.contains('.') ? fileName.split('.').last : '';
          fileInfo[valve] = {
            'url': url,
            'fileName': fileName,
            'fileType': fileType,
          };
        });
      }
      final report = AiReport(
        reportId: reportId,
        reportType: reportType,
        generatedText: reportText,
        createdAt: DateTime.now(),
        sourceData: sourceData,
        fileInfo: fileInfo,
      );
      
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('reports')
          .doc(reportId)
          .set(report.toJson());
      
      return reportId;
    } catch (e) {
      print('Error saving report: $e');
      rethrow;
    }
  }
  
  // Get all reports for a user
  Future<List<AiReport>> getUserReports(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('reports')
          .orderBy('createdAt', descending: true)
          .get();
      
      return snapshot.docs
          .map((doc) => AiReport.fromJson(doc.data()))
           .where((report) => report.fileInfo != null) // Filter out null fileInfo
        .toList();
    } catch (e) {
      print('Error getting user reports: $e');
      return [];
    }
  }
  
  // Get a specific report
  Future<AiReport?> getReport(String userId, String reportId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('reports')
          .doc(reportId)
          .get();
      
      if (doc.exists) {
        return AiReport.fromJson(doc.data()!);
      }
      return null;
    } catch (e) {
      print('Error getting report: $e');
      return null;
    }
  }
}