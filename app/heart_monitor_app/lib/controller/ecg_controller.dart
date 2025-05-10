import '../services/api_service.dart';
import '../services/firebase_service.dart';
import '../services/storage_service.dart';
import '../models/ecg_data.dart';

class EcgController {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  final StorageService _storageService = StorageService();
  
  Future<String?> uploadEcgFile() async {
    final user = _firebaseService.currentUser;
    if (user == null) return null;
    
    final ecgUrl = await _storageService.uploadEcgFile(user.uid);
    if (ecgUrl != null) {
      await _firebaseService.saveEcgMetadata(ecgUrl);
    }
    return ecgUrl;
  }

  Future<List<String>?> parseEcgColumnNames(String fileUrl) async {
    return await _apiService.parseEcgColumnNames(fileUrl);
  }
  
  String? findVLeadColumn(List<String> columns) {
    // Try to find any V-lead column (V1, V2, V3, V4, V5)
    for (final column in columns) {
      final cleanColumn = column.replaceAll(RegExp('[\'"]'), '');
      if (RegExp(r'^V[1-5]$', caseSensitive: false).hasMatch(cleanColumn)) {
        return column;
      }
    }
    return null;
  }
  
  Future<EcgData?> analyzeEcg(String ecgFileUrl) async {
    final result = await _apiService.analyzeEcg(ecgFileUrl);
    if (result != null) {
      // Process the raw results to get a structured model
      final ecgData = EcgData.fromJson(result);
      
      // Save to Firestore
      await _firebaseService.saveEcgResults(ecgFileUrl, result);
      
      return ecgData;
    }
    return null;
  }
}