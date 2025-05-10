import 'package:flutter/material.dart';

class MurmurResultDialog extends StatelessWidget {
  final Map<String, dynamic> results;
  
  const MurmurResultDialog({
    Key? key,
    required this.results,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final characteristics = results['murmur_characteristics'];
    if (characteristics == null) {
      return AlertDialog(
        title: const Text('Error'),
        content: const Text('No murmur characteristics found in results'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }
    
    return AlertDialog(
      title: const Text('Murmur Characteristics Results'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in characteristics.entries) ...[
              Text(
                entry.key.replaceAll('_', ' '),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.purple,
                ),
              ),
              const SizedBox(height: 4),
              if (entry.value is Map) ...[
                Text('Prediction: ${entry.value['prediction']}'),
                Text('Confidence: ${(entry.value['probability'] * 100).toStringAsFixed(2)}%'),
                if (entry.value['original_format'] != null)
                  Text('Original Format: ${entry.value['original_format']}'),
                if (entry.value['simplified_format'] != null)
                  Text('Simplified: ${entry.value['simplified_format']}'),
              ] else
                Text(entry.value.toString()),
              const SizedBox(height: 12),
            ],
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