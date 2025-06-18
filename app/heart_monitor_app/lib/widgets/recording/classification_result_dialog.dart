import 'package:flutter/material.dart';

class ClassificationResultDialog extends StatelessWidget {
  final Map<String, dynamic> results;
  
  const ClassificationResultDialog({
    Key? key,
    required this.results,
  }) : super(key: key);

  String _mapLabel(dynamic rawLabel) {
    const List<String> classLabels = [
      'abnormal',
      'artifact',
      'murmur',
      'normal',
    ];
    
    int? idx;
    if (rawLabel is int) {
      idx = rawLabel;
    } else if (rawLabel is String) {
      // pull digits out of e.g. "class 1" or "1"
      final m = RegExp(r'\d+').firstMatch(rawLabel);
      if (m != null) idx = int.tryParse(m.group(0)!);
    }
    if (idx != null) {
      // handle both 0-based and 1-based indices
      if (idx >= 0 && idx < classLabels.length) {
        return classLabels[idx];
      }
      if (idx > 0 && idx <= classLabels.length) {
        return classLabels[idx - 1];
      }
    }
    // fallback to whatever was returned
    return rawLabel.toString();
  }

  @override
  Widget build(BuildContext context) {
    final raw = results['prediction']['label'] ?? results['prediction']['class_label'];
    final text = _mapLabel(raw);
    
    return AlertDialog(
      title: const Text('Heart Sound Classification Results'),
      content: Column(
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
          Text('Predicted Class: $text',
               style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Confidence: ${(results['prediction']['confidence'] * 100).toStringAsFixed(2)}%'),
        ],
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