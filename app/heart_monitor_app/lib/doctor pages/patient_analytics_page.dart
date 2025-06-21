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
      try {
        DateTime.parse(createdAtField);
        return createdAtField;
      } catch (e) {
        print('Invalid date string format: $createdAtField');
        return DateTime.now().toIso8601String();
      }
    }
    
    print('Unexpected createdAt type: ${createdAtField.runtimeType}');
    return DateTime.now().toIso8601String();
  }

  // Helper method to determine if report is pending or reviewed
  bool _isPendingReport(Map<String, dynamic> reportData) {
    final sourceData = reportData['sourceData'] as Map<String, dynamic>?;
    if (sourceData == null) return true; // Treat as pending if no sourceData
    
    final doctorApproved = sourceData['doctor_approved'];
    return doctorApproved == null; // Pending if doctor_approved is null
  }

  // Helper method to get approval status
  String _getApprovalStatus(Map<String, dynamic> reportData) {
    final sourceData = reportData['sourceData'] as Map<String, dynamic>?;
    if (sourceData == null) return 'Pending Review';
    
    final doctorApproved = sourceData['doctor_approved'];
    if (doctorApproved == null) return 'Pending Review';
    if (doctorApproved == true) return 'Approved';
    if (doctorApproved == false) return 'Rejected';
    return 'Unknown Status';
  }

  // Helper method to get status color
  Color _getStatusColor(Map<String, dynamic> reportData) {
    final sourceData = reportData['sourceData'] as Map<String, dynamic>?;
    if (sourceData == null) return Colors.orange;
    
    final doctorApproved = sourceData['doctor_approved'];
    if (doctorApproved == null) return Colors.orange; // Pending
    if (doctorApproved == true) return Colors.green; // Approved
    if (doctorApproved == false) return Colors.red; // Rejected
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Patient Reports'),
          centerTitle: true,
          backgroundColor: Colors.blueAccent,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(
                icon: Icon(Icons.pending_actions),
                text: 'Pending Reports',
              ),
              Tab(
                icon: Icon(Icons.verified),
                text: 'Reviewed Reports',
              ),
            ],
          ),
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

            // Separate reports into pending and reviewed
            final allDocs = snapshot.data!.docs;
            final pendingReports = <QueryDocumentSnapshot>[];
            final reviewedReports = <QueryDocumentSnapshot>[];

            for (final doc in allDocs) {
              final reportData = doc.data() as Map<String, dynamic>;
              if (_isPendingReport(reportData)) {
                pendingReports.add(doc);
              } else {
                reviewedReports.add(doc);
              }
            }

            return TabBarView(
              children: [
                // Pending Reports Tab
                _buildReportsList(pendingReports, isPendingTab: true),
                // Reviewed Reports Tab
                _buildReportsList(reviewedReports, isPendingTab: false),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildReportsList(List<QueryDocumentSnapshot> reports, {required bool isPendingTab}) {
    if (reports.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isPendingTab ? Icons.pending_actions : Icons.verified,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              isPendingTab ? 'No pending reports' : 'No reviewed reports',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final reportDoc = reports[index];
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

          final approvalStatus = _getApprovalStatus(reportData);
          final statusColor = _getStatusColor(reportData);

          return Card(
            margin: const EdgeInsets.symmetric(vertical: 8.0),
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Stack(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.blueAccent.withOpacity(0.2),
                    child: Icon(_getReportIcon(aiReport.reportType), color: Colors.blueAccent),
                  ),
                  if (!isPendingTab)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Icon(
                          approvalStatus == 'Approved' ? Icons.check : Icons.close,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              title: Text(
                _getReportTitle(aiReport.reportType),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Generated on: ${DateFormat('MMM d, yyyy').format(aiReport.createdAt)}',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      approvalStatus,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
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