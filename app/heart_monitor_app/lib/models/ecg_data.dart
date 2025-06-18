class EcgData {
  final String overallSeverity;
  final double heartRate;
  final int totalBeats;
  final List<ArrhythmiaFinding> arrhythmias;
  final Map<String, dynamic> rawData;
  final bool doctorApproved;
  
  EcgData({
    required this.overallSeverity,
    required this.heartRate,
    required this.totalBeats,
    required this.arrhythmias,
    required this.rawData,
    this.doctorApproved = false,
  });
  
  factory EcgData.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] ?? {};
    final arrhythmiaResults = json['arrhythmia_results'] ?? [];
    
    List<ArrhythmiaFinding> findings = [];
    for (final section in arrhythmiaResults) {
      if (section is Map<String, dynamic> && section['arrhythmias'] is List) {
        for (final item in section['arrhythmias']) {
          if (item is Map<String, dynamic>) {
            findings.add(ArrhythmiaFinding.fromJson(item));
          }
        }
      }
    }
    
    return EcgData(
      overallSeverity: summary['overall_severity'] ?? 'NORMAL',
      heartRate: summary['average_heart_rate'] ?? 0.0,
      totalBeats: summary['total_beats_analyzed'] ?? 0,
      arrhythmias: findings,
      rawData: json,
      doctorApproved: json['doctor_approved'] ?? false,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'summary': {
        'overall_severity': overallSeverity,
        'average_heart_rate': heartRate,
        'total_beats_analyzed': totalBeats,
      },
      'arrhythmia_results': arrhythmias.map((a) => a.toJson()).toList(),
      'doctor_approved': doctorApproved,
      ...rawData,
    };
  }
}

class ArrhythmiaFinding {
  final String type;
  final String severity;
  final double confidence;
  final String action;
  final String description;
  
  ArrhythmiaFinding({
    required this.type,
    required this.severity,
    required this.confidence,
    required this.action,
    required this.description,
  });
  
  factory ArrhythmiaFinding.fromJson(Map<String, dynamic> json) {
    return ArrhythmiaFinding(
      type: json['type'] ?? 'Unknown',
      severity: json['severity'] ?? 'LOW',
      confidence: json['confidence'] ?? 0.0,
      action: json['action'] ?? 'No action specified',
      description: json['description'] ?? 'No description available',
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'severity': severity,
      'confidence': confidence,
      'action': action,
      'description': description,
    };
  }
}