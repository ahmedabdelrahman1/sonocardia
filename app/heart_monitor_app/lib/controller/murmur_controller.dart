import '../services/api_service.dart';
import '../services/firebase_service.dart';
import '../models/murmur_data.dart';
import '../models/ai_report.dart';
import '../services/report_service.dart';

class MurmurController {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  final ReportService _reportService = ReportService();
  
  Future<Map<String, dynamic>?> analyzeMurmurCharacteristics(Map<String, String> valveAudioPaths) async {
    // Check if all valve recordings are uploaded
    final missingValves = valveAudioPaths.entries
        .where((entry) => entry.value == null)
        .map((entry) => entry.key)
        .toList();
        
    if (missingValves.isNotEmpty) {
      throw Exception('Missing valve recordings: ${missingValves.join(", ")}');
    }
    
    // Convert to non-nullable map for API service
    final nonNullablePaths = Map<String, String>.fromEntries(
      valveAudioPaths.entries.where((e) => e.value != null).map((e) => MapEntry(e.key, e.value!))
    );
    
    final result = await _apiService.analyzeMurmur(nonNullablePaths);
    if (result != null) {
      // Save to Firestore
         // Initialize doctor approval status to false
      result['doctor_approved'] = false;
      
      await _firebaseService.saveMurmurResults(nonNullablePaths, result);
      return result;
    }
    return null;
  }
   
  /// Update doctor approval status for murmur results
  Future<bool> updateDoctorApproval(Map<String, String> valveAudioPaths, bool approved) async {
    try {
      await _firebaseService.updateMurmurApproval(valveAudioPaths, approved);
      return true;
    } catch (e) {
      print('Error updating murmur approval: $e');
      return false;
    }
  }
  
  /// Get doctor approval status for murmur results
  Future<bool> getDoctorApprovalStatus(Map<String, String> valveAudioPaths) async {
    try {
      return await _firebaseService.getMurmurApprovalStatus(valveAudioPaths);
    } catch (e) {
      print('Error getting murmur approval status: $e');
      return false;
    }
  }
   Future<String?> generateMurmurReport(Map<String, dynamic> murmurResults) async {
    try {
      // Get current user
      final user = _firebaseService.currentUser;
      if (user == null) return null;
      
      // Generate report using Gemini API
      final reportText = await _apiService.generateAiReport('murmur', murmurResults);
      if (reportText == null) return null;
      
      // Save report to Firebase
      final reportId = await _reportService.saveReport(
        user.uid, 
        'murmur',
        reportText,
        murmurResults,
      );
      
      return reportId;
    } catch (e) {
      print('Error generating murmur report: $e');
      return null;
    }
  }
  // Add a model class for MurmurData later if needed
}