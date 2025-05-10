import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  Future<void> play(String audioPath, {bool isWeb = false}) async {
    if (isWeb) {
      await _audioPlayer.play(UrlSource(audioPath));
    } else {
      await _audioPlayer.play(DeviceFileSource(audioPath));
    }
  }
  
  Future<void> pause() async {
    await _audioPlayer.pause();
  }
  
  Future<void> stop() async {
    await _audioPlayer.stop();
  }
  
  Future<void> seek(Duration position) async {
    await _audioPlayer.seek(position);
  }
  
  AudioPlayer get player => _audioPlayer;
}