import 'package:flutter/material.dart';

class EcgResultDialog extends StatelessWidget {
  final Map<String, dynamic> results;
  
  const EcgResultDialog({
    Key? key,
    required this.results,
  }) : super(key: key);
  
  Color _getSeverityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      case 'LOW':
        return const Color.fromARGB(255, 237, 251, 45);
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
  
  String _getSeverityDescription(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return 'Immediate medical attention recommended';
      case 'MEDIUM':
        return 'Consult with a healthcare provider soon';
      case 'LOW':
        return 'Monitor and discuss with doctor at next visit';
      default:
        return 'No concerning arrhythmias detected';
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = results['summary'] as Map<String, dynamic>? ?? {};
    final arrhythmiaResults = results['arrhythmia_results'] as List<dynamic>? ?? [];
    final beatPredictions = results['beat_predictions'] as List<dynamic>? ?? [];
    
    // Safely get values with proper type checking
    final overallSeverity = summary['overall_severity']?.toString() ?? 'NORMAL';
    final heartRate = summary['average_heart_rate'];
    final totalBeats = summary['total_beats_analyzed'] ?? 0;
    
    // Get column information if available
    final columnsUsed = summary['columns_used'] as Map<String, dynamic>? ?? {};
    final lead1Column = columnsUsed['lead1'] ?? 'MLII';
    final lead2Column = columnsUsed['lead2'] ?? 'V5';
    
    return AlertDialog(
      title: const Text('ECG Analysis Results'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Disclaimer section
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'These results are preliminary and require doctor approval for final diagnosis.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange[800],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Summary section with prominent overall severity
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _getSeverityColor(overallSeverity).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _getSeverityColor(overallSeverity)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _getSeverityIcon(overallSeverity),
                        color: _getSeverityColor(overallSeverity),
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overall Severity: $overallSeverity',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: _getSeverityColor(overallSeverity),
                              ),
                            ),
                            Text(
                              _getSeverityDescription(overallSeverity),
                              style: TextStyle(
                                fontSize: 12,
                                color: _getSeverityColor(overallSeverity).withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Safe handling of heartRate
                  Text(
                    'Heart Rate: ${heartRate is num ? heartRate.toStringAsFixed(1) : heartRate ?? "Unknown"} BPM',
                  ),
                  Text('Total Beats Analyzed: $totalBeats'),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            const Text(
              'Arrhythmia Findings:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            
            // Arrhythmia findings list
            if (arrhythmiaResults.isEmpty)
              const Text('No arrhythmias detected.'),
            
            for (final section in arrhythmiaResults)
              if (section is Map<String, dynamic> && section['arrhythmias'] is List)
                for (final item in section['arrhythmias'] as List)
                  if (item is Map<String, dynamic>)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _getSeverityColor(item['severity']?.toString() ?? 'LOW').withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _getSeverityColor(item['severity']?.toString() ?? 'LOW').withOpacity(0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['type']?.toString() ?? 'Unknown Arrhythmia',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          // Safely handle confidence value
                          Text(
                            'Severity: ${item['severity'] ?? 'Unknown'} (Confidence: ${item['confidence'] is num ? (item['confidence'] * 100).toStringAsFixed(1) : '--'}%)',
                          ),
                          Text(
                            'Action: ${item['action'] ?? 'No action specified'}',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: _getSeverityColor(item['severity']?.toString() ?? 'LOW'),
                            ),
                          ),
                          Text(
                            'Description: ${item['description'] ?? 'No description available'}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
            
            const SizedBox(height: 16),
            const Text(
              'Beat Predictions:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (summary['beat_counts'] is Map)
                    for (final entry in (summary['beat_counts'] as Map).entries)
                      Text('${entry.key}: ${entry.value} beats'),
                ],
              ),
            ),
            
            // Technical details section
            const SizedBox(height: 16),
            const Text(
              'Technical Details:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall Severity Rating: $overallSeverity'),
                  Text('Columns Used: Lead1 = $lead1Column, Lead2 = $lead2Column'),
                  // Safely handle RR interval values
                  Text(
                    'Average RR Interval: ${summary['average_rr_interval'] is num ? summary['average_rr_interval'].toStringAsFixed(3) : summary['average_rr_interval'] ?? 'N/A'} sec'
                  ),
                  Text(
                    'RR Variability: ${summary['rr_interval_variability'] is num ? summary['rr_interval_variability'].toStringAsFixed(3) : summary['rr_interval_variability'] ?? 'N/A'}'
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}