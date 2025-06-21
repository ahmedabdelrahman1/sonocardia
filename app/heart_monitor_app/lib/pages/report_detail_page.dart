import 'package:flutter/material.dart';
import '../models/ai_report.dart';
import '../services/report_service.dart';
import '../services/firebase_service.dart';
import 'package:intl/intl.dart';
import '../models/ecg_data.dart';
import '../models/murmur_data.dart';
import '../models/classification_result.dart';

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

  Widget _buildReportContent() {
    if (report == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main report content based on type
        _getReportTypeContent(),
        
        // Doctor Comments Section
        _buildDoctorCommentsSection(),
      ],
    );
  }

  Widget _getReportTypeContent() {
    switch (report!.reportType) {
      case 'ecg':
        return _buildEcgReport();
      case 'murmur':
        return _buildMurmurReport();
      case 'classification':
        return _buildClassificationReport();
      default:
        return _buildDefaultReport();
    }
  }

  Widget _buildDoctorCommentsSection() {
    // Check if doctor comments exist in sourceData
    final sourceData = report!.sourceData;
    if (sourceData == null || sourceData['doctor_comments'] == null) {
      return const SizedBox.shrink();
    }

    final doctorComments = sourceData['doctor_comments'];
    String? commentText;
    String? doctorName;
    String? reviewStatus;
    String? reviewDate;

    // Handle different possible structures of doctor_comments
    if (doctorComments is String) {
      commentText = doctorComments;
    } else if (doctorComments is Map<String, dynamic>) {
      commentText = doctorComments['comment'] ?? doctorComments['comments'];
      doctorName = doctorComments['doctor_name'] ?? doctorComments['reviewed_by'];
      reviewStatus = doctorComments['status'] ?? doctorComments['review_status'];
      reviewDate = doctorComments['review_date'] ?? doctorComments['date'];
    }

    // Don't show section if there's no actual comment text
    if (commentText == null || commentText.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        
        _buildSectionHeader('Doctor Review'),
        
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Review status badge if available
              if (reviewStatus != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(reviewStatus).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _getStatusColor(reviewStatus).withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    reviewStatus.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _getStatusColor(reviewStatus),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              
              // Doctor comment text
              _formatReportText(commentText),
              
              const SizedBox(height: 16),
              
              // Doctor info and date
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (doctorName != null)
                    Text(
                      'Dr. $doctorName',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    )
                  else
                    Text(
                      'Reviewed by Doctor',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                  
                  if (reviewDate != null)
                    Text(
                      _formatReviewDate(reviewDate),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'approved':
        return Colors.green;
      case 'rejected':
      case 'declined':
        return Colors.red;
      case 'pending':
      case 'under_review':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  String _formatReviewDate(String dateString) {
    try {
      // Try to parse the date string
      DateTime date = DateTime.parse(dateString);
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      // If parsing fails, return the original string
      return dateString;
    }
  }

  Widget _buildEcgReport() {
    final ecgData = EcgData.fromJson(report!.sourceData);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Summary'),
        _buildInfoCard([
          _buildInfoRow('Overall Severity', ecgData.overallSeverity),
          _buildInfoRow('Heart Rate', '${ecgData.heartRate.toStringAsFixed(1)} BPM'),
          _buildInfoRow('Total Beats Analyzed', ecgData.totalBeats.toString()),
        ]),
        
        const SizedBox(height: 24),
        
        _buildSectionHeader('Arrhythmia Findings'),
        if (ecgData.arrhythmias.isEmpty)
          const Text('No arrhythmias detected')
        else
          _buildArrhythmiaTable(ecgData.arrhythmias),
          
        const SizedBox(height: 24),
        
        _buildSectionHeader('Detailed Analysis'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: _formatReportText(report!.generatedText),
        ),
      ],
    );
  }

  Widget _buildMurmurReport() {
    final murmurData = MurmurData.fromJson(report!.sourceData);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Murmur Characteristics'),
        _buildMurmurCharacteristicsTable(murmurData.characteristics),
        
        const SizedBox(height: 24),
        
        _buildSectionHeader('Detailed Analysis'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: _formatReportText(report!.generatedText),
        ),
      ],
    );
  }

  Widget _buildClassificationReport() {
    final classificationResult = ClassificationResult.fromJson(report!.sourceData);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Classification Results'),
        _buildInfoCard([
          _buildInfoRow('Classification', classificationResult.label),
          _buildInfoRow('Confidence', '${(classificationResult.confidence * 100).toStringAsFixed(1)}%'),
        ]),
        
        const SizedBox(height: 24),
        
        _buildSectionHeader('Detailed Analysis'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: _formatReportText(report!.generatedText),
        ),
      ],
    );
  }

  Widget _buildDefaultReport() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: _formatReportText(report!.generatedText),
    );
  }

  Widget _formatReportText(String text) {
    // Split the text into segments based on asterisks
    final segments = text.split(RegExp(r'\*\*'));
    final List<TextSpan> textSpans = [];
    
    for (int i = 0; i < segments.length; i++) {
      // Even indices are normal text, odd indices are bold text
      if (i % 2 == 0) {
        textSpans.add(TextSpan(
          text: segments[i],
          style: const TextStyle(
            fontSize: 16,
            height: 1.6,
            color: Colors.black87,
          ),
        ));
      } else {
        textSpans.add(TextSpan(
          text: segments[i],
          style: const TextStyle(
            fontSize: 16,
            height: 1.6,
            color: Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ));
      }
    }
    
    return RichText(
      text: TextSpan(children: textSpans),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
      decoration: BoxDecoration(
        color: _getReportColor().withOpacity(0.1),
        border: Border(
          bottom: BorderSide(
            color: _getReportColor().withOpacity(0.3),
            width: 2,
          ),
        ),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: _getReportColor(),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              color: _getReportColor(),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArrhythmiaTable(List<ArrhythmiaFinding> arrhythmias) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(_getReportColor().withOpacity(0.1)),
          dataRowColor: MaterialStateProperty.all(Colors.white),
          columnSpacing: 24,
          horizontalMargin: 16,
          columns: [
            DataColumn(
              label: Text(
                'Type',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Severity',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Confidence',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Action',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
          ],
          rows: arrhythmias.map((finding) {
            return DataRow(
              cells: [
                DataCell(Text(
                  finding.type,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
                DataCell(Text(
                  finding.severity,
                  style: TextStyle(
                    color: _getSeverityColor(finding.severity),
                    fontWeight: FontWeight.w500,
                  ),
                )),
                DataCell(Text(
                  '${(finding.confidence * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
                DataCell(Text(
                  finding.action,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildMurmurCharacteristicsTable(Map<String, MurmurCharacteristic> characteristics) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(_getReportColor().withOpacity(0.1)),
          dataRowColor: MaterialStateProperty.all(Colors.white),
          columnSpacing: 24,
          horizontalMargin: 16,
          columns: [
            DataColumn(
              label: Text(
                'Characteristic',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Prediction',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Probability',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(),
                ),
              ),
            ),
          ],
          rows: characteristics.values.map((char) {
            return DataRow(
              cells: [
                DataCell(Text(
                  char.name.replaceAll('*', ''),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
                DataCell(Text(
                  char.prediction.replaceAll('*', ''),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
                DataCell(Text(
                  '${(char.probability * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                )),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Color _getSeverityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      case 'LOW':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 24),
          onPressed: () => Navigator.of(context).pop(),
          splashRadius: 24,
          tooltip: 'Back',
        ),
        title: Text(
          _getReportTypeTitle(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: _getReportColor(),
        actions: [
          IconButton(
            icon: const Icon(Icons.share, color: Colors.white),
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
                  _buildReportContent(),
                  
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