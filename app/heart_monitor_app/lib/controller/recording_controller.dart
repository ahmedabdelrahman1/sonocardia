import '../services/firebase_service.dart';
import '../services/storage_service.dart';
import '../services/audio_service.dart';

class RecordingController {
  final FirebaseService _firebaseService = FirebaseService();
  final StorageService _storageService = StorageService();
  final AudioService _audioService = AudioService();
  
  Future<void> startRecording() async {
    await _firebaseService.startRecording();
  }
  
  Future<void> stopRecording() async {
    await _firebaseService.stopRecording();
  }
  
  Future<String?> uploadAudio() async {
    final user = _firebaseService.currentUser;
    if (user == null) return null;
    
    final audioUrl = await _storageService.uploadAudio(user.uid);
    if (audioUrl != null) {
      await _firebaseService.saveAudioMetadata(audioUrl);
    }
    return audioUrl;
  }
  
  Future<String?> uploadValveAudio(String valve) async {
    final user = _firebaseService.currentUser;
    if (user == null) return null;
    
    final audioUrl = await _storageService.uploadValveAudio(user.uid, valve);
    if (audioUrl != null) {
      await _firebaseService.saveValveAudioMetadata(audioUrl, valve);
    }
    return audioUrl;
  }
  
  // Audio player controls
  Future<void> playAudio(String audioPath, {bool isWeb = false}) async {
    await _audioService.play(audioPath, isWeb: isWeb);
  }
  
  Future<void> pauseAudio() async {
    await _audioService.pause();
  }
  
  AudioService get audioService => _audioService;
}