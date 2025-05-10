import 'package:flutter/material.dart';
import '../models/ai_report.dart';
import '../services/report_service.dart';
import '../services/firebase_service.dart';
import 'package:intl/intl.dart';

class ReportDetailPage extends StatefulWidget {
  final String reportId;
  
  const ReportDetailPage({Key? key, required this.reportId}) : super(key: key);

  @override
  _ReportDetailPageState createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final ReportService _reportService = ReportService();
  final FirebaseService _firebaseService = FirebaseService();
  
  AiReport? report;
  bool isLoading = true;
  
  @override
  void initState() {
    super.initState();
    _loadReport();
  }
  
  Future<void> _loadReport() async {
    setState(() {
      isLoading = true;
    });
    
    try {
      final user = _firebaseService.currentUser;
      if (user != null) {
        final loadedReport = await _reportService.getReport(user.uid, widget.reportId);
        setState(() {
          report = loadedReport;
        });
      }
    } catch (e) {
      print('Error loading report: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load report: $e')),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }
  
  String _getReportTypeTitle() {
    if (report == null) return 'Medical Report';
    
    switch (report!.reportType) {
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
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getReportTypeTitle()),
        backgroundColor: _getReportColor(),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              // TODO: Implement sharing functionality
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sharing coming soon!')),
              );
            },
          ),
        ],
      ),
      body: isLoading 
        ? const Center(child: CircularProgressIndicator())
        : report == null
          ? const Center(child: Text('Report not found'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Report header
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: _getReportColor().withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _getReportColor().withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getReportTypeTitle(),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Generated on ${DateFormat('MMM d, yyyy').format(report!.createdAt)}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Report content
                  Text(
                    report!.generatedText,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Disclaimer
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withOpacity(0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Important Disclaimer',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'This AI-generated report is for informational purposes only and should not replace professional medical advice. Always consult with a qualified healthcare provider for proper diagnosis and treatment.',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
  
  Color _getReportColor() {
    if (report == null) return Colors.blue;
    
    switch (report!.reportType) {
      case 'classification':
        return Colors.purple;
      case 'ecg':
        return Colors.red;
      case 'murmur':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }
}