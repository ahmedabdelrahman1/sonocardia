import '../services/api_service.dart';
import '../services/firebase_service.dart';
import '../models/ai_report.dart';
import '../services/report_service.dart';
import '../models/classification_result.dart';

class ClassificationController {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  final ReportService _reportService = ReportService();
  
  /// Classifies an audio file from the given URL
  /// Returns the raw classification results as a Map
  Future<Map<String, dynamic>?> classifyAudio(String audioUrl) async {
    try {
      // Call the API service to classify the audio
      final result = await _apiService.classifyAudio(audioUrl);
      
      if (result != null) {
        // Process raw results if needed (mapping labels, etc.)
        _processClassificationResult(result);
        
        // Save to Firestore
        await _firebaseService.saveClassificationResult(audioUrl, result);
        
        // Return the raw map instead of a ClassificationResult object
        return result;
      }
      return null;
    } catch (e) {
      print('Error in classification controller: $e');
      // You could choose to rethrow the error or handle it here
      // I'm choosing to return null to match the method signature
      return null;
    }
  }
  
  /// Helper method to process/modify classification results if needed
  void _processClassificationResult(Map<String, dynamic> result) {
    // Map raw labels to human-readable format if needed
    if (result.containsKey('prediction') && result['prediction'] is Map) {
      final prediction = result['prediction'] as Map<String, dynamic>;
      
      // If 'class_label' exists but 'label' doesn't, copy it to 'label'
      if (prediction.containsKey('class_label') && !prediction.containsKey('label')) {
        prediction['label'] = prediction['class_label'];
      }
      
      // Ensure confidence is a valid number
      if (prediction.containsKey('confidence') && prediction['confidence'] is! num) {
        prediction['confidence'] = 0.0;
      }
    }
    
    // Initialize doctor approval status to false
    result['doctor_approved'] = false;
  }
  
  /// Get a human-readable label for a classification result
  String getHumanReadableLabel(Map<String, dynamic>? result) {
    if (result == null || !result.containsKey('prediction')) {
      return 'Unknown';
    }
    
    final prediction = result['prediction'] as Map<String, dynamic>?;
    if (prediction == null) return 'Unknown';
    
    final label = prediction['label'] ?? prediction['class_label'] ?? 'Unknown';
    
    // Map numerical or coded labels to human-readable ones if needed
    switch (label.toString()) {
      case '0':
      case 'class 0':
        return 'abnormal';
      case '1':
      case 'class 1':
        return 'artifact';
      case '2': 
      case 'class 2':
        return 'murmur';
      case '3':
      case 'class 3':
        return 'normal';
      default:
        return label.toString();
    }
  }
  
  /// Get the confidence level from a classification result
  double getConfidence(Map<String, dynamic>? result) {
    if (result == null || !result.containsKey('prediction')) {
      return 0.0;
    }
    
    final prediction = result['prediction'] as Map<String, dynamic>?;
    if (prediction == null) return 0.0;
    
    if (prediction.containsKey('confidence') && prediction['confidence'] is num) {
      return (prediction['confidence'] as num).toDouble();
    }
    
    return 0.0;
  }
  
  /// Update doctor approval status for classification results
  Future<bool> updateDoctorApproval(String audioUrl, bool approved) async {
    try {
      await _firebaseService.updateClassificationApproval(audioUrl, approved);
      return true;
    } catch (e) {
      print('Error updating classification approval: $e');
      return false;
    }
  }
  
  /// Get doctor approval status for classification results
  Future<bool> getDoctorApprovalStatus(String audioUrl) async {
    try {
      return await _firebaseService.getClassificationApprovalStatus(audioUrl);
    } catch (e) {
      print('Error getting classification approval status: $e');
      return false;
    }
  }
  
  Future<String?> generateClassificationReport(Map<String, dynamic> classificationResults) async {
    try {
      // Get current user
      final user = _firebaseService.currentUser;
      if (user == null) return null;
      
      // Generate report using Gemini API
      final reportText = await _apiService.generateAiReport('classification', classificationResults);
      if (reportText == null) return null;
      
      // Save report to Firebase
      final reportId = await _reportService.saveReport(
        user.uid, 
        'classification',
        reportText,
        classificationResults,
      );
      
      return reportId;
    } catch (e) {
      print('Error generating classification report: $e');
      return null;
    }
  }
}