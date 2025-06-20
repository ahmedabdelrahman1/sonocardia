import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/ai_report.dart';
import 'display_report.dart';
import 'package:intl/intl.dart';

class PatientAnalyticsPage extends StatelessWidget {
  final String userId;

  const PatientAnalyticsPage({Key? key, required this.userId}) : super(key: key);

  Stream<QuerySnapshot> _getPatientReports() {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Helper method to handle createdAt field conversion
  String _getCreatedAtString(dynamic createdAtField) {
    if (createdAtField == null) {
      return DateTime.now().toIso8601String();
    }
    
    if (createdAtField is Timestamp) {
      return createdAtField.toDate().toIso8601String();
    }
    
    if (createdAtField is String) {
      // If it's already a string, validate it's a proper ISO8601 string
      try {
        DateTime.parse(createdAtField);
        return createdAtField;
      } catch (e) {
        print('Invalid date string format: $createdAtField');
        return DateTime.now().toIso8601String();
      }
    }
    
    // If it's any other type, return current time
    print('Unexpected createdAt type: ${createdAtField.runtimeType}');
    return DateTime.now().toIso8601String();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patient Reports'),
        centerTitle: true,
        backgroundColor: Colors.blueAccent,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _getPatientReports(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            print('Error fetching reports: ${snapshot.error}');
            return Center(child: Text('Error loading reports: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No reports found for this patient.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final reportDoc = snapshot.data!.docs[index];
              final reportData = reportDoc.data() as Map<String, dynamic>;
              final reportId = reportDoc.id;

              try {
                final aiReport = AiReport.fromJson({
                   'reportId': reportId,
                   'reportType': reportData['reportType'] ?? 'unknown',
                   'generatedText': reportData['generatedText'] ?? 'No generated text.',
                   'fileInfo': reportData['fileInfo'],
                   'createdAt': _getCreatedAtString(reportData['createdAt']),
                   'sourceData': reportData['sourceData'] ?? {},
                   
                });

                return Card(
                   margin: const EdgeInsets.symmetric(vertical: 8.0),
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                   child: ListTile(
                     leading: CircleAvatar(
                         backgroundColor: Colors.blueAccent.withOpacity(0.2),
                         child: Icon(_getReportIcon(aiReport.reportType), color: Colors.blueAccent)
                     ),
                     title: Text(
                       _getReportTitle(aiReport.reportType),
                       style: const TextStyle(fontWeight: FontWeight.bold),
                     ),
                     subtitle: Text(
                       'Generated on: ${DateFormat('MMM d, yyyy').format(aiReport.createdAt)}',
                       style: TextStyle(color: Colors.grey[600]),
                     ),
                     trailing: const Icon(Icons.arrow_forward_ios, color: Colors.grey),
                     onTap: () {
                       Navigator.push(
                         context,
                         MaterialPageRoute(
                           builder: (context) => DisplayReportPage(report: aiReport, userId: userId),
                         ),
                       );
                     },
                   ),
                 );
              } catch (e) {
                print('Error parsing report data for doc ${reportDoc.id}: $e');
                 return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      title: Text('Error loading report: ${reportDoc.id}'),
                      subtitle: Text('Details: $e'),
                      leading: Icon(Icons.error, color: Colors.red),
                    ),
                 );
              }
            },
          );
        },
      ),
    );
  }

  String _getReportTitle(String reportType) {
    switch (reportType) {
      case 'classification':
        return 'Heart Sound Classification Report';
      case 'ecg':
        return 'ECG Analysis Report';
      case 'murmur':
        return 'Murmur Characteristics Report';
      default:
        return 'Medical Report';
    }
  }

  IconData _getReportIcon(String reportType) {
    switch (reportType) {
      case 'classification':
        return Icons.multitrack_audio;
      case 'ecg':
        return Icons.monitor_heart;
      case 'murmur':
        return Icons.hearing;
      default:
        return Icons.description;
    }
  }
}