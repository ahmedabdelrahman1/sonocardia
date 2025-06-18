class AiReport {
  final String reportId;
  final String reportType; // "classification", "ecg", "murmur"
  final String generatedText;
  final DateTime createdAt;
  final Map<String, dynamic> sourceData;
  final dynamic fileInfo; // Can be a map or list depending on report type
  
  AiReport({
    required this.reportId,
    required this.reportType,
    required this.generatedText,
    required this.createdAt,
    required this.sourceData,
    this.fileInfo,
  });
  
  factory AiReport.fromJson(Map<String, dynamic> json) {
    return AiReport(
      reportId: json['reportId'] ?? '',
      reportType: json['reportType'] ?? '',
      generatedText: json['generatedText'] ?? '',
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : DateTime.now(),
      sourceData: json['sourceData'] ?? {},
      fileInfo: json['fileInfo'],
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'reportId': reportId,
      'reportType': reportType,
      'generatedText': generatedText,
      'createdAt': createdAt.toIso8601String(),
      'sourceData': sourceData,
      if (fileInfo != null) 'fileInfo': fileInfo,
    };
  }
}