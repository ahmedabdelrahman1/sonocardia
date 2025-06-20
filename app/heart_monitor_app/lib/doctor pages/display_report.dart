import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:csv/csv.dart';
import 'package:http/http.dart' as http;
import '../models/ai_report.dart';
import '../models/ecg_data.dart';
import '../models/murmur_data.dart';
import '../models/classification_result.dart';
import '../services/report_service.dart';
import '../services/doctor_notiy_service.dart';

class DisplayReportPage extends StatefulWidget {
  final AiReport report;
  final String userId;

  const DisplayReportPage({Key? key, required this.report, required this.userId}) : super(key: key);

  @override
  State<DisplayReportPage> createState() => _DisplayReportPageState();
}

class _DisplayReportPageState extends State<DisplayReportPage> {
  final TextEditingController _commentsController = TextEditingController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final ReportService _reportService = ReportService();
  
  bool _isPlaying = false;
  String _currentPlayingUrl = '';
  bool _isProcessing = false;
  List<List<dynamic>>? _ecgData;
  
  @override
  void initState() {
    super.initState();
    _debugPrintReportData();
    _loadEcgDataIfNeeded();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _commentsController.dispose();
    super.dispose();
  }
   
   void _debugPrintReportData() {
  print('=== COMPREHENSIVE REPORT DEBUG INFO ===');
  print('Report ID: ${widget.report.reportId}');
  print('Report Type: ${widget.report.reportType}');
  print('User ID: ${widget.userId}');
  print('Created At: ${widget.report.createdAt}');
  
  // Debug fileInfo
  print('--- FILE INFO DEBUG ---');
  print('File Info: ${widget.report.fileInfo}');
  print('File Info Type: ${widget.report.fileInfo.runtimeType}');
  print('File Info is null: ${widget.report.fileInfo == null}');
  
  // Debug sourceData comprehensively
  print('--- SOURCE DATA DEBUG ---');
  print('Source Data: ${widget.report.sourceData}');
  print('Source Data Type: ${widget.report.sourceData.runtimeType}');
  print('Source Data Keys: ${widget.report.sourceData.keys.toList()}');
  
  // Check each possible file-related key
  final fileKeys = ['fileName', 'url', 'file_name', 'file_url', 'audioUrl', 'audioFileName', 'csvUrl', 'csvFileName'];
  for (String key in fileKeys) {
    if (widget.report.sourceData.containsKey(key)) {
      print('Found key "$key": ${widget.report.sourceData[key]}');
    }
  }
  
  // Check for nested file data
  final nestedKeys = ['fileData', 'file_data', 'uploadedFile', 'uploaded_file'];
  for (String key in nestedKeys) {
    if (widget.report.sourceData.containsKey(key)) {
      print('Found nested key "$key": ${widget.report.sourceData[key]}');
      if (widget.report.sourceData[key] is Map) {
        final nestedData = widget.report.sourceData[key] as Map<String, dynamic>;
        print('Nested data keys: ${nestedData.keys.toList()}');
      }
    }
  }
  
  // Check for valve-specific data (for murmur reports)
  if (widget.report.reportType == 'murmur') {
    final valveKeys = ['AV', 'MV', 'PV', 'TV'];
    for (String valve in valveKeys) {
      if (widget.report.sourceData.containsKey(valve)) {
        print('Found valve "$valve": ${widget.report.sourceData[valve]}');
      }
    }
  }
  
  print('==========================================');
}
  Future<void> _loadEcgDataIfNeeded() async {
  if (widget.report.reportType == 'ecg') {
    final csvUrl = widget.report.fileInfo['url'] as String?;
    
    if (csvUrl != null && csvUrl.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(csvUrl));
        if (response.statusCode == 200) {
          final csvData = const CsvToListConverter().convert(response.body);
          setState(() {
            _ecgData = csvData;
          });
        }
      } catch (e) {
        print('Error loading ECG data: $e');
      }
    }
  }
}

  Future<void> _handleApproval(bool approved) async {
  setState(() {
    _isProcessing = true;
  });

  try {
    // Update the sourceData with doctor approval
    final updatedSourceData = Map<String, dynamic>.from(widget.report.sourceData);
    updatedSourceData['doctor_approved'] = approved;
    
    // Add doctor comments if any
    if (_commentsController.text.isNotEmpty) {
      updatedSourceData['doctor_comments'] = _commentsController.text;
    }
    
    // Update the report in Firestore
    await _reportService.updateReportApproval(
      widget.userId, 
      widget.report.reportId, 
      approved, 
      _commentsController.text
    );

    // Send notification to patient
    final notificationSent = await DoctorNotificationService.notifyPatientAboutReportReview(
      patientId: widget.userId,
      reportId: widget.report.reportId,
      reportType: widget.report.reportType,
      isApproved: approved,
      // doctorName will be fetched automatically from Firestore
    );

    if (mounted) {
      String message = approved ? 'Report approved successfully!' : 'Report rejected successfully!';
      if (notificationSent) {
        message += ' Patient has been notified.';
      } else {
        message += ' (Note: Could not send notification to patient)';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: approved ? Colors.green : Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
      Navigator.of(context).pop();
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating report: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } finally {
    setState(() {
      _isProcessing = false;
    });
  }
}

  Future<void> _playAudio(String url) async {
    try {
      if (_isPlaying && _currentPlayingUrl == url) {
        await _audioPlayer.pause();
        setState(() {
          _isPlaying = false;
        });
      } else {
        if (_isPlaying) {
          await _audioPlayer.stop();
        }
        await _audioPlayer.play(UrlSource(url));
        setState(() {
          _isPlaying = true;
          _currentPlayingUrl = url;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error playing audio: $e')),
      );
    }
  }

  Future<void> _downloadFile(String url, String fileName) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error downloading file: $e')),
      );
    }
  }

  // Helper methods from original code
  String _getReportTypeTitle() {
    switch (widget.report.reportType) {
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

  Color _getReportColor(String reportType) {
    switch (reportType) {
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

Widget _buildEcgFileWidgetFromSourceData() {
  final url = widget.report.fileInfo['url'] as String? ?? '';
  final fileName = widget.report.fileInfo['fileName'] as String? ?? 'ECG Data';
  
  if (url.isEmpty) return Container();

  return Column(
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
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
        child: Row(
          children: [
            Icon(Icons.show_chart, color: _getReportColor(widget.report.reportType)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    'ECG Data File',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _downloadFile(url, fileName),
              icon: Icon(
                Icons.download,
                color: _getReportColor(widget.report.reportType),
              ),
            ),
          ],
        ),
      ),
      if (_ecgData != null) _buildEcgChart(),
    ],
  );
}

Widget _buildClassificationFileWidgetFromSourceData() {
 
  
  final url = widget.report.fileInfo['url'] as String? ?? '';
  final fileName = widget.report.fileInfo['fileName'] as String? ?? 'Audio Recording';
  
  print('URL: $url');
  print('FileName: $fileName');
  print('URL is empty: ${url.isEmpty}');
  
  if (url.isEmpty) {
    print('Returning empty container - URL is empty');
    return Container();
  }

  print('Building audio file widget with fileName: $fileName');
  
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      color: Colors.red, // Change to red temporarily to see if it appears
      borderRadius: BorderRadius.circular(12),
      // ... rest of decoration
    ),
    child: Row(
      children: [
        Icon(Icons.audiotrack, color: Colors.red), // Make it obvious
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fileName,
                style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white),
              ),
              Text(
                'Heart Sound Recording',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => _playAudio(url),
          icon: Icon(
            _isPlaying && _currentPlayingUrl == url ? Icons.pause : Icons.play_arrow,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
}

Widget _buildMurmurFilesWidgetFromSourceData() {
  // For murmur reports, data is stored in valve-specific format
  final valveNames = {
    'AV': 'Aortic Valve', 
    'MV': 'Mitral Valve', 
    'PV': 'Pulmonary Valve', 
    'TV': 'Tricuspid Valve'
  };
  
  List<Widget> valveWidgets = [];
  
  for (var entry in valveNames.entries) {
    final valve = entry.key;
    final valveName = entry.value;
    
    // Get data from fileInfo first (has fileName, url, fileType)
    final valveFileInfo = widget.report.fileInfo?[valve] as Map<String, dynamic>?;
    
    String? url;
    String? fileName;
    
    if (valveFileInfo != null) {
      // Primary source: fileInfo
      url = valveFileInfo['url'] as String?;
      fileName = valveFileInfo['fileName'] as String?;
      
      print('Valve $valve from fileInfo - URL: $url, FileName: $fileName');
    } else {
      // Fallback: try sourceData valve_recordings
      final valveRecordings = widget.report.sourceData?['valve_recordings'] as Map<String, dynamic>?;
      url = valveRecordings?[valve] as String?;
      fileName = url?.split('/').last; // Extract filename from URL
      
      print('Valve $valve from sourceData - URL: $url, FileName: $fileName');
    }
    
    if (url != null && url.isNotEmpty) {
      valveWidgets.add(
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.symmetric(vertical: 4),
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
          child: Row(
            children: [
              Icon(Icons.audiotrack, color: _getReportColor(widget.report.reportType)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      valveName,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      fileName ?? '$valveName Recording',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _playAudio(url!),
                icon: Icon(
                  _isPlaying && _currentPlayingUrl == url ? Icons.pause : Icons.play_arrow,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
  
  if (valveWidgets.isEmpty) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Text(
        'No murmur recordings found', 
        style: TextStyle(color: Colors.grey[600])
      ),
    );
  }
  
  return Column(children: valveWidgets);
}

Widget _buildFileSection() {
  // Handle different report types differently
  if (widget.report.reportType == 'murmur') {
    // For murmur reports, check if valve recordings exist
    final valveNames = ['AV', 'MV', 'PV', 'TV'];
    bool hasAnyValveData = false;
    
    // Check fileInfo for valve data
    for (String valve in valveNames) {
      final valveData = widget.report.fileInfo?[valve] as Map<String, dynamic>?;
      if (valveData != null && valveData['url'] != null && (valveData['url'] as String).isNotEmpty) {
        hasAnyValveData = true;
        break;
      }
    }
    
    // If no valve data in fileInfo, check sourceData
    if (!hasAnyValveData) {
      final valveRecordings = widget.report.sourceData?['valve_recordings'] as Map<String, dynamic>?;
      if (valveRecordings != null) {
        for (String valve in valveNames) {
          final url = valveRecordings[valve] as String?;
          if (url != null && url.isNotEmpty) {
            hasAnyValveData = true;
            break;
          }
        }
      }
    }
    
    print('Murmur report - Has valve data: $hasAnyValveData');
    
    if (!hasAnyValveData) {
      print('No valve data found for murmur report');
      return Container();
    }
  } else {
    // For non-murmur reports (classification, ecg), check single file data
    final fileName = widget.report.fileInfo?['fileName'] as String?;
    final url = widget.report.fileInfo?['url'] as String?;
    
    print('FileName from fileInfo: $fileName');
    print('URL from fileInfo: $url');
    
    // If not found in fileInfo, try sourceData for fallback
    if (fileName == null || url == null || url.isEmpty) {
      final sourceDataUrl = widget.report.sourceData?['recording_url'] as String?;
      final audioInfo = widget.report.sourceData?['audio_info'] as Map<String, dynamic>?;
      final sourceDataFileName = audioInfo?['filename'] as String?;
      
      print('Fallback - FileName from sourceData: $sourceDataFileName');
      print('Fallback - URL from sourceData: $sourceDataUrl');
      
      if ((sourceDataFileName == null || sourceDataUrl == null || sourceDataUrl.isEmpty)) {
        print('No file data found in either source');
        return Container();
      }
    }
  }
  
  print('Report type: ${widget.report.reportType}');
  
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _buildSectionHeader('Files & Recordings'),
      if (widget.report.reportType == 'classification')
        _buildClassificationFileWidgetFromSourceData()
      else if (widget.report.reportType == 'murmur')
        _buildMurmurFilesWidgetFromSourceData()
      else if (widget.report.reportType == 'ecg')
        _buildEcgFileWidgetFromSourceData(),
      const SizedBox(height: 24),
    ],
  );
}

 Widget _buildClassificationFileWidget() {
  print('Building classification file widget');
  final fileInfo = widget.report.fileInfo;
  print('FileInfo contents: $fileInfo');
  
  if (fileInfo == null) {
    return Container(
      padding: EdgeInsets.all(16),
      child: Text('No file info available!', style: TextStyle(color: Colors.red)),
    );
  }
  
  final url = fileInfo.url ?? '';
  final fileName = fileInfo.fileName ?? 'Audio Recording';
  
  print('URL: $url');
  print('FileName: $fileName');
  
  if (url.isEmpty) {
    return Container(
      padding: EdgeInsets.all(16),
      child: Text('URL is empty!', style: TextStyle(color: Colors.red)),
    );
  }

  // Rest of your existing code...
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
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
    child: Row(
      children: [
        Icon(Icons.audiotrack, color: _getReportColor(widget.report.reportType)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fileName,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Heart Sound Recording',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => _playAudio(url),
          icon: Icon(
            _isPlaying && _currentPlayingUrl == url ? Icons.pause : Icons.play_arrow,
            color: _getReportColor(widget.report.reportType),
          ),
        ),
      ],
    ),
  );
}

  Widget _buildMurmurFilesWidget() {
    final fileInfo = widget.report.fileInfo as Map<String, dynamic>;
    final valveNames = {'AV': 'Aortic Valve', 'MV': 'Mitral Valve', 'PV': 'Pulmonary Valve', 'TV': 'Tricuspid Valve'};
    
    return Column(
      children: valveNames.entries.map((entry) {
        final valve = entry.key;
        final valveName = entry.value;
        final valveData = fileInfo[valve] as Map<String, dynamic>?;
        
        if (valveData == null) return Container();
        
        final url = valveData['url'] as String? ?? '';
        final fileName = valveData['fileName'] as String? ?? '$valveName Recording';
        
        if (url.isEmpty) return Container();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.symmetric(vertical: 4),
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
          child: Row(
            children: [
              Icon(Icons.audiotrack, color: _getReportColor(widget.report.reportType)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      valveName,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      fileName,
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _playAudio(url),
                icon: Icon(
                  _isPlaying && _currentPlayingUrl == url ? Icons.pause : Icons.play_arrow,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEcgFileWidget() {
    final fileInfo = widget.report.fileInfo as Map<String, dynamic>;
    final url = fileInfo['url'] as String? ?? '';
    final fileName = fileInfo['fileName'] as String? ?? 'ECG Data';
    
    if (url.isEmpty) return Container();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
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
          child: Row(
            children: [
              Icon(Icons.show_chart, color: _getReportColor(widget.report.reportType)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      'ECG Data File',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _downloadFile(url, fileName),
                icon: Icon(
                  Icons.download,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ],
          ),
        ),
        if (_ecgData != null) _buildEcgChart(),
      ],
    );
  }

  Widget _buildEcgChart() {
    if (_ecgData == null || _ecgData!.isEmpty) return Container();

    // Assuming first column is time and second is ECG values
    List<FlSpot> spots = [];
    
    try {
      for (int i = 1; i < _ecgData!.length && i < 1000; i++) { // Limit to 1000 points for performance
        if (_ecgData![i].length >= 2) {
          double x = double.tryParse(_ecgData![i][0].toString()) ?? i.toDouble();
          double y = double.tryParse(_ecgData![i][1].toString()) ?? 0.0;
          spots.add(FlSpot(x, y));
        }
      }
    } catch (e) {
      print('Error parsing ECG data: $e');
      return Container();
    }

    if (spots.isEmpty) return Container();

    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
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
          Text(
            'ECG Waveform Preview',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _getReportColor(widget.report.reportType),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: true),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 40),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 30),
                  ),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: false,
                    color: _getReportColor(widget.report.reportType),
                    barWidth: 1,
                    dotData: FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApprovalSection() {
    return Container(
      padding: const EdgeInsets.all(16),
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
          Text(
            'Doctor Review',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _getReportColor(widget.report.reportType),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _commentsController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Add your comments here...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _getReportColor(widget.report.reportType)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isProcessing ? null : () => _handleApproval(false),
                  icon: const Icon(Icons.close),
                  label: Text(_isProcessing ? 'Processing...' : 'Reject'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isProcessing ? null : () => _handleApproval(true),
                  icon: const Icon(Icons.check),
                  label: Text(_isProcessing ? 'Processing...' : 'Accept'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    switch (widget.report.reportType) {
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

  Widget _buildEcgReport() {
    final ecgData = EcgData.fromJson(widget.report.sourceData);
    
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
          child: _formatReportText(widget.report.generatedText),
        ),
      ],
    );
  }

  Widget _buildMurmurReport() {
  final murmurData = MurmurData.fromJson(widget.report.sourceData);
  
  // Get murmur characteristics from the correct location
  final murmurCharacteristics = widget.report.sourceData['murmur_characteristics'] as Map<String, dynamic>? ?? {};
  
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _buildSectionHeader('Murmur Characteristics'),
      _buildMurmurCharacteristicsTable(murmurCharacteristics),
      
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
        child: _formatReportText(widget.report.generatedText),
      ),
    ],
  );
}

  Widget _buildClassificationReport() {
    final classificationResult = ClassificationResult.fromJson(widget.report.sourceData);
    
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
          child: _formatReportText(widget.report.generatedText),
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
      child: _formatReportText(widget.report.generatedText),
    );
  }

  Widget _formatReportText(String text) {
    final segments = text.split(RegExp(r'\*\*'));
    final List<TextSpan> textSpans = [];
    
    for (int i = 0; i < segments.length; i++) {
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
        color: _getReportColor(widget.report.reportType).withOpacity(0.1),
        border: Border(
          bottom: BorderSide(
            color: _getReportColor(widget.report.reportType).withOpacity(0.3),
            width: 2,
          ),
        ),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: _getReportColor(widget.report.reportType),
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
              color: _getReportColor(widget.report.reportType),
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
          headingRowColor: MaterialStateProperty.all(_getReportColor(widget.report.reportType).withOpacity(0.1)),
          dataRowColor: MaterialStateProperty.all(Colors.white),
          columnSpacing: 24,
          horizontalMargin: 16,
          columns: [
            DataColumn(
              label: Text(
                'Type',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Severity',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Confidence',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(widget.report.reportType),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Action',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getReportColor(widget.report.reportType),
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

 Widget _buildMurmurCharacteristicsTable(Map<String, dynamic> characteristics) {
  // Map the characteristic keys to display names
  final characteristicNames = {
    'Murmur_locations': 'Murmur Locations',
    'Systolic_murmur_grading': 'Systolic Grading',
    'Systolic_murmur_pitch': 'Pitch',
    'Systolic_murmur_quality': 'Quality',
    'Systolic_murmur_shape': 'Shape',
    'Systolic_murmur_timing': 'Timing',
  };

  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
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
      children: characteristicNames.entries.map((entry) {
        final key = entry.key;
        final displayName = entry.value;
        
        // Get the characteristic data
        final characteristicData = characteristics[key] as Map<String, dynamic>?;
        
        // Extract the prediction value
        final prediction = characteristicData?['prediction'] as String? ?? 'N/A';
        
        // You can also get probability if needed
        final probability = characteristicData?['probability'] as double?;
        final probabilityText = probability != null ? ' (${(probability * 100).toStringAsFixed(1)}%)' : '';
        
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                displayName,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
              Text(
                prediction == 'N/A' ? prediction : '$prediction$probabilityText',
                style: TextStyle(
                  color: prediction == 'N/A' ? Colors.grey[600] : Colors.black87,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    ),
  );
}

  Color _getSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'mild':
        return Colors.green;
      case 'moderate':
        return Colors.orange;
      case 'severe':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          _getReportTypeTitle(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _getReportColor(widget.report.reportType),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              // Implement share functionality
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Report Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.only(bottom: 16),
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
                  Row(
                    children: [
                      Icon(
                        Icons.medical_services,
                        color: _getReportColor(widget.report.reportType),
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _getReportTypeTitle(),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _getReportColor(widget.report.reportType),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Generated: ${DateFormat('MMM dd, yyyy - HH:mm').format(widget.report.createdAt)}',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                  if (widget.report.sourceData['doctor_approved'] != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          widget.report.sourceData['doctor_approved'] == true
                              ? Icons.check_circle
                              : Icons.cancel,
                          color: widget.report.sourceData['doctor_approved'] == true
                              ? Colors.green
                              : Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.report.sourceData['doctor_approved'] == true
                              ? 'Approved by Doctor'
                              : 'Rejected by Doctor',
                          style: TextStyle(
                            color: widget.report.sourceData['doctor_approved'] == true
                                ? Colors.green
                                : Colors.red,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // File Section
            _buildFileSection(),

            // Report Content
            _buildReportContent(),

            const SizedBox(height: 24),

            // Doctor comments if exist
            if (widget.report.sourceData['doctor_comments'] != null) ...[
              _buildSectionHeader('Doctor Comments'),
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
                child: Text(
                  widget.report.sourceData['doctor_comments'],
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.6,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Approval Section (only show if not yet approved/rejected)
            if (widget.report.sourceData['doctor_approved'] == null)
              _buildApprovalSection(),
          ],
        ),
      ),
    );
  }
}