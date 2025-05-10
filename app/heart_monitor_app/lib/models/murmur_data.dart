import '../services/firebase_service.dart';
import '../services/storage_service.dart';
import '../services/audio_service.dart';

class MurmurData {
  final Map<String, MurmurCharacteristic> characteristics;
  final Map<String, dynamic> rawData;
  
  MurmurData({
    required this.characteristics,
    required this.rawData,
  });
  
  factory MurmurData.fromJson(Map<String, dynamic> json) {
    final characteristicsMap = <String, MurmurCharacteristic>{};
    
    if (json['murmur_characteristics'] != null) {
      final rawCharacteristics = json['murmur_characteristics'] as Map<String, dynamic>;
      
      rawCharacteristics.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          characteristicsMap[key] = MurmurCharacteristic.fromJson(key, value);
        }
      });
    }
    
    return MurmurData(
      characteristics: characteristicsMap,
      rawData: json,
    );
  }
}

class MurmurCharacteristic {
  final String name;
  final String prediction;
  final double probability;
  final String? originalFormat;
  final String? simplifiedFormat;
  
  MurmurCharacteristic({
    required this.name, 
    required this.prediction, 
    required this.probability,
    this.originalFormat,
    this.simplifiedFormat,
  });
  
  factory MurmurCharacteristic.fromJson(String name, Map<String, dynamic> json) {
    return MurmurCharacteristic(
      name: name.replaceAll('_', ' '),
      prediction: json['prediction'] ?? 'Unknown',
      probability: json['probability'] ?? 0.0,
      originalFormat: json['original_format'],
      simplifiedFormat: json['simplified_format'],
    );
  }
}