import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/ai_report.dart';

class ReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Uuid _uuid = Uuid();
  
  // Save a new AI report to Firestore
  Future<String> saveReport(String userId, String reportType, String reportText, Map<String, dynamic> sourceData) async {
    try {
      final reportId = _uuid.v4();
      final report = AiReport(
        reportId: reportId,
        reportType: reportType,
        generatedText: reportText,
        createdAt: DateTime.now(),
        sourceData: sourceData,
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