class ClassificationResult {
  final String label;
  final double confidence;
  final Map<String, dynamic> rawData;
  final bool doctorApproved;
  
  ClassificationResult({
    required this.label, 
    required this.confidence,
    required this.rawData,
    this.doctorApproved = false,
  });
  
  factory ClassificationResult.fromJson(Map<String, dynamic> json) {
    String label = json['prediction']['label'] ?? 
                  json['prediction']['class_label'] ?? 
                  'unknown';
    
    return ClassificationResult(
      label: label,
      confidence: json['prediction']['confidence'] ?? 0.0,
      rawData: json,
      doctorApproved: json['doctor_approved'] ?? false,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'prediction': {
        'label': label,
        'confidence': confidence,
      },
      'doctor_approved': false,
      'approved_at': null,
      ...rawData,
    };
  }
}