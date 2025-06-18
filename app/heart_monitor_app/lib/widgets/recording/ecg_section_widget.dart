import 'package:flutter/material.dart';

class EcgSectionWidget extends StatelessWidget {
  final Map<String, String?> ecgFilePaths;
  final Map<String, dynamic>? ecgAnalysisResults;
  final bool isLoading;
  final bool isAnalyzing;
  final Function() onUpload;
  final Function() onAnalyze;
  final Function(Map<String, dynamic>) onViewResults;
  
  const EcgSectionWidget({
    Key? key,
    required this.ecgFilePaths,
    this.ecgAnalysisResults,
    required this.isLoading,
    required this.isAnalyzing,
    required this.onUpload,
    required this.onAnalyze,
    required this.onViewResults,
  }) : super(key: key);

  Color _getSeverityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      case 'LOW':
        return Colors.yellow.shade700;
      default:
        return Colors.green;
    }
  }

  IconData _getSeverityIcon(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Icons.warning_amber_rounded;
      case 'MEDIUM':
        return Icons.warning_rounded;
      case 'LOW':
        return Icons.info_outline;
      default:
        return Icons.check_circle_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        border: Border.all(color: Colors.blue),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.monitor_heart_outlined, color: Colors.blue),
              SizedBox(width: 8),
              Text(
                'ECG Analysis',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Upload ECG lead files (CSV format) to analyze heart rhythm and detect arrhythmias.',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          
          // ECG lead upload buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: isLoading ? null : onUpload,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ecgFilePaths['lead1'] != null ? Colors.green : Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // const Icon(Icons.upload_file, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        ecgFilePaths['lead1'] != null ? 'ECG' : ' ECG ',
                        style: const TextStyle(fontSize: 16, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Analyze ECG button
          ElevatedButton(
            onPressed: ecgFilePaths.values.every((path) => path != null) && !isAnalyzing 
                      ? onAnalyze
                      : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                isAnalyzing 
                    ? const SizedBox(
                        width: 20, 
                        height: 20, 
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                      )
                    : const Icon(Icons.monitor_heart, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  isAnalyzing ? 'Analyzing...' : 'Analyze ECG',
                  style: const TextStyle(fontSize: 16, color: Colors.white),
                ),
              ],
            ),
          ),
          
          // Display ECG analysis results if available
          if (ecgAnalysisResults != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']).withOpacity(0.1),
                border: Border.all(color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity'])),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Disclaimer section
                  Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.orange.withOpacity(0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Colors.orange,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Preliminary results - pending doctor approval',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange[800],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Icon(
                        _getSeverityIcon(ecgAnalysisResults!['summary']['overall_severity']),
                        color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'ECG Analysis Results',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Heart Rate: ${ecgAnalysisResults!['summary']['average_heart_rate'].toStringAsFixed(1)} BPM',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  
                  if (ecgAnalysisResults!['arrhythmia_results'].isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Arrhythmias Detected: ${ecgAnalysisResults!['arrhythmia_results'].length}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Severity: ${ecgAnalysisResults!['summary']['overall_severity']}',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                      ),
                    ),
                  ] else
                    const Text(
                      'No arrhythmias detected',
                      style: TextStyle(color: Colors.green),
                    ),
                  
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => onViewResults(ecgAnalysisResults!),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    child: const Text('View Detailed Results'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}