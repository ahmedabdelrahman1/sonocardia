import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DoctorReviewDialog extends StatelessWidget {
  final String analysisType;
  final VoidCallback? onViewPending;
  
  const DoctorReviewDialog({
    Key? key,
    required this.analysisType,
    this.onViewPending,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    String title;
    Color color;
    IconData icon;
    
    switch (analysisType.toLowerCase()) {
      case 'classification':
        title = 'Heart Sound Classification';
        color = Colors.purple;
        icon = Icons.multitrack_audio;
        break;
      case 'ecg':
        title = 'ECG Analysis';
        color = Colors.red;
        icon = Icons.monitor_heart;
        break;
      case 'murmur':
        title = 'Murmur Characteristics';
        color = Colors.green;
        icon = Icons.hearing;
        break;
      default:
        title = 'Medical Analysis';
        color = Colors.blue;
        icon = Icons.medical_services;
    }
    
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Analysis Complete',
              style: GoogleFonts.orbitron(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule,
                  color: Colors.orange[700],
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Under Doctor Review',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Your $title results have been successfully analyzed and are now being reviewed by our medical team.',
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: Colors.blue[600],
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'You will be notified once the review is complete.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.blue[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'OK',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
        if (onViewPending != null)
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              onViewPending!();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('View Pending'),
          ),
      ],
    );
  }
}