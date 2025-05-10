import '../services/api_service.dart';
import '../services/firebase_service.dart';
import '../models/murmur_data.dart';

class MurmurController {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  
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
      await _firebaseService.saveMurmurResults(nonNullablePaths, result);
      return result;
    }
    return null;
  }
  
  // Add a model class for MurmurData later if needed
}