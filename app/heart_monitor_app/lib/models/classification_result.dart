class ClassificationResult {
  final String label;
  final double confidence;
  final Map<String, dynamic> rawData;
  
  ClassificationResult({
    required this.label, 
    required this.confidence,
    required this.rawData,
  });
  
  factory ClassificationResult.fromJson(Map<String, dynamic> json) {
    String label = json['prediction']['label'] ?? 
                  json['prediction']['class_label'] ?? 
                  'unknown';
    
    return ClassificationResult(
      label: label,
      confidence: json['prediction']['confidence'] ?? 0.0,
      rawData: json,
    );
  }
}