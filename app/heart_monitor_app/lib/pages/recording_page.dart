import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/scheduler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

import '../controller/recording_controller.dart';
import '../controller/classification_controller.dart';
import '../controller/ecg_controller.dart';
import '../controller/murmur_controller.dart';
import '../widgets/recording/audio_player_widget.dart';
import '../widgets/recording/classification_result_dialog.dart';
import '../widgets/recording/ecg_result_dialog.dart';
import '../widgets/recording/ecg_section_widget.dart';
import '../widgets/recording/murmur_result_dialog.dart';
import '../widgets/recording/murmur_section_widget.dart';
import '../pages/report_detail_page.dart';
import '../services/firebase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RecordingPage extends StatefulWidget {
  const RecordingPage({super.key});

  @override
  _RecordingPageState createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  static const List<String> classLabels = [
    'abnormal',
    'artifact',
    'murmur',
    'normal',
  ];

  // Controllers
  final RecordingController _recordingController = RecordingController();
  final ClassificationController _classificationController = ClassificationController();
  final EcgController _ecgController = EcgController();
  final MurmurController _murmurController = MurmurController();
  
  // Supabase
  final _supabase = Supabase.instance.client;
  final _supabaseBucket = 'recordings';

  // UI state
  bool isRecording = false;
  bool isLoading = false;
  bool isPlaying = false;
  bool isClassifying = false;
  bool isAnalyzingMurmur = false;
  bool isAnalyzingEcg = false;
  bool isGeneratingReport = false;
  String? classificationReportId;
  String? ecgReportId;
  String? murmurReportId;
  
  // Data state
  String? audioPath;
  Map<String, String?> valveAudioPaths = {'AV': null, 'PV': null, 'TV': null, 'MV': null};
  Map<String, String?> ecgFilePaths = {'lead1': null, 'lead2': null};
  Map<String, dynamic>? classificationResults;
  Map<String, dynamic>? murmurCharacteristicsResults;
  Map<String, dynamic>? ecgAnalysisResults;
  
  // Audio player state
  Duration duration = Duration.zero;
  Duration position = Duration.zero;
  String? currentValve;
  String? currentlyPlayingAudio;
  List<String>? ecgColumnNames;
  bool _isFirstLoad = true;
  final FirebaseService _firebaseService = FirebaseService();
  StreamSubscription<DocumentSnapshot>? _recordingStatusSubscription;
    @override
  void initState() {
    super.initState();
    _setupAudioPlayer();
    
    // Show ECG placement dialog on first load
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_isFirstLoad) {
        _showEcgPlacementDialog();
        _isFirstLoad = false;
      }
    });

    _listenToRecordingStatus();
  }
  
  void _setupAudioPlayer() {
    final audioPlayer = _recordingController.audioService.player;
    
    audioPlayer.onDurationChanged.listen((newDuration) {
      setState(() {
        duration = newDuration;
      });
    });

    audioPlayer.onPositionChanged.listen((newPosition) {
      setState(() {
        position = newPosition;
      });
    });

    audioPlayer.onPlayerComplete.listen((_) {
      setState(() {
        isPlaying = false;
        position = Duration.zero;
      });
    });
  }
  
  // Helper methods
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  String _mapLabel(dynamic rawLabel) {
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
  
Future<void> _generateClassificationReport() async {
    if (classificationResults == null) return;
    
    // Add file info
    classificationResults!['recording_url'] = audioPath;
    
    setState(() { isGeneratingReport = true; });
    
    try {
      final reportId = await _classificationController.generateClassificationReport(classificationResults!);
      
      if (reportId != null) {
        setState(() { classificationReportId = reportId; });
        
        _showReportGeneratedDialog('classification', reportId);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating report: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isGeneratingReport = false; });
    }
  }
  
  // New method to generate ECG report
  Future<void> _generateEcgReport() async {
    if (ecgAnalysisResults == null) return;
    
    // Add file info
    ecgAnalysisResults!['ecg_file'] = ecgFilePaths['lead1'];
    
    setState(() { isGeneratingReport = true; });
    
    try {
      final reportId = await _ecgController.generateEcgReport(ecgAnalysisResults!);
      
      if (reportId != null) {
        setState(() { ecgReportId = reportId; });
        
        _showReportGeneratedDialog('ecg', reportId);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating report: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isGeneratingReport = false; });
    }
  }
  
  // New method to generate murmur report
  Future<void> _generateMurmurReport() async {
    if (murmurCharacteristicsResults == null) return;
    
    // Add file info
    murmurCharacteristicsResults!['valve_recordings'] = valveAudioPaths;
    
    setState(() { isGeneratingReport = true; });
    
    try {
      final reportId = await _murmurController.generateMurmurReport(murmurCharacteristicsResults!);
      
      if (reportId != null) {
        setState(() { murmurReportId = reportId; });
        
        _showReportGeneratedDialog('murmur', reportId);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating report: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isGeneratingReport = false; });
    }
  }
  
  // New method to show report generation confirmation
  void _showReportGeneratedDialog(String reportType, String reportId) {
    String title;
    Color color;
    IconData icon;
    
    switch (reportType) {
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
        title = 'Medical Report';
        color = Colors.blue;
        icon = Icons.description;
    }
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.check_circle, color: color),
            const SizedBox(width: 10),
            Text('Report Generated'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your $title report has been successfully generated by AI!',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            const Text(
              'The report provides easy-to-understand explanations of your results.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReportDetailPage(reportId: reportId),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            child: const Text('View Report'),
          ),
        ],
      ),
    );
  }

  // Dialog helper methods
  void _showClassificationResults(Map<String, dynamic> results) {
    showDialog(
      context: context,
      builder: (context) => ClassificationResultDialog(results: results),
    );
  }
  
  void _showEcgAnalysisResults(Map<String, dynamic> results) {
    showDialog(
      context: context,
      builder: (context) => EcgResultDialog(results: results),
    );
  }
  
  void _showMurmurCharacteristicsResults(Map<String, dynamic> results) {
    showDialog(
      context: context,
      builder: (context) => MurmurResultDialog(results: results),
    );
  }
    // Action handler methods
  Future<void> handleStartRecording() async {
    if (isLoading) return;
    
    setState(() { isLoading = true; });
    
    try {
      await _recordingController.startRecording();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start recording: $e')),
      );
    } finally {
      setState(() { isLoading = false; });
    }
  }
  
  Future<void> handleStopRecording() async {
    if (isLoading) return;
    setState(() { isLoading = true; });
    try {
      await _recordingController.stopRecording();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recording saved!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to stop recording: $e')),
      );
    } finally {
      setState(() { isLoading = false; });
    }
  }
  
  Future<void> handleUploadAudio() async {
    if (isLoading || isRecording) return;
    
    setState(() { isLoading = true; });
    
    try {
      final url = await _recordingController.uploadAudio();
      if (url != null) {
        setState(() {
          audioPath = url;
          ecgFilePaths['lead1'] = url;
          ecgFilePaths['lead2'] = url;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Audio file uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading audio: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isLoading = false; });
    }
  }
  
  Future<void> handleUploadValveAudio(String valve) async {
    if (isLoading) return;
    
    setState(() { isLoading = true; });
    
    try {
      final url = await _recordingController.uploadValveAudio(valve);
      if (url != null) {
        setState(() { 
          valveAudioPaths[valve] = url;
          currentValve = valve;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$valve recording uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading valve recording: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isLoading = false; });
    }
  }
  
  Future<void> handleUploadEcgFile() async {
    if (isLoading) return;
    
    setState(() { isLoading = true; });
    
    try {
      final url = await _ecgController.uploadEcgFile();
      if (url != null) {
        setState(() { 
          ecgFilePaths['lead1'] = url;
          ecgFilePaths['lead2'] = url; // Use the same file for both leads
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ECG file uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Parse columns
        final columns = await _ecgController.parseEcgColumnNames(url);
        setState(() {
          ecgColumnNames = columns;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading ECG file: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isLoading = false; });
    }
  }
     Future<void> handleClassifyAudio() async {
    if (audioPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload an audio file first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() { isClassifying = true; });
    
    try {
      final result = await _classificationController.classifyAudio(audioPath!);
      if (result != null) {
        setState(() { classificationResults = result; });
        
        _showClassificationResults(result);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Classification successful!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Automatically generate AI report
        _generateClassificationReport();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Classification failed - no result returned'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error classifying audio: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isClassifying = false; });
    }
  }
  
   Future<void> handleAnalyzeEcg() async {
    if (ecgFilePaths['lead1'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload an ECG file first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() { isAnalyzingEcg = true; });
    
    try {
      final ecgPath = ecgFilePaths['lead1'];
      if (ecgPath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ECG file path is missing'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      final result = await _ecgController.analyzeEcg(ecgPath);
      if (result != null) {
        // Use the rawData from the EcgData object
        final resultMap = result.rawData; 
        
        setState(() { ecgAnalysisResults = resultMap; });
        
        _showEcgAnalysisResults(resultMap);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ECG analysis successful!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Automatically generate AI report
        _generateEcgReport();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error analyzing ECG: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isAnalyzingEcg = false; });
    }
  }
  
   Future<void> handleAnalyzeMurmurCharacteristics() async {
    // Check if all valve recordings are uploaded
    final missingValves = valveAudioPaths.entries
        .where((entry) => entry.value == null)
        .map((entry) => entry.key)
        .toList();
        
    if (missingValves.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please upload recordings for all valves first: ${missingValves.join(", ")}'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() { isAnalyzingMurmur = true; });
    
    try {
      // Convert to non-nullable map for controller
      final nonNullablePaths = Map<String, String>.fromEntries(
        valveAudioPaths.entries.where((e) => e.value != null).map((e) => MapEntry(e.key, e.value!))
      );
      
      final result = await _murmurController.analyzeMurmurCharacteristics(nonNullablePaths);
      if (result != null) {
        setState(() { murmurCharacteristicsResults = result; });
        
        _showMurmurCharacteristicsResults(result);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Murmur analysis successful!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Automatically generate AI report
        _generateMurmurReport();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error analyzing murmur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() { isAnalyzingMurmur = false; });
    }
  }
  
  Future<void> togglePlayback() async {
    String? audioToPlay = currentValve != null ? valveAudioPaths[currentValve] : audioPath;
    
    if (audioToPlay == null) return;

    try {
      if (isPlaying && currentlyPlayingAudio == audioToPlay) {
        await _recordingController.audioService.pause();
        setState(() {
          isPlaying = false;
          currentlyPlayingAudio = null;
        });
      } else {
        // If playing something else, stop it first
        if (isPlaying) {
          await _recordingController.audioService.stop();
        }
        
        await _recordingController.audioService.play(audioToPlay, isWeb: kIsWeb);
        
        setState(() {
          isPlaying = true;
          currentlyPlayingAudio = audioToPlay;
        });
      }
    } catch (e) {
      print('Error playing audio: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to play audio: $e')),
      );
    }
  }
  
  void handlePlayValve(String valve) {
    setState(() {
      currentValve = valve;
    });
    togglePlayback();
  }
  
  Future<void> handleSeek(Duration newPosition) async {
    await _recordingController.audioService.seek(newPosition);
    setState(() {
      position = newPosition;
    });
  }
    @override
  Widget build(BuildContext context) {
    print('build: isRecording=$isRecording');
    if (isLoading) {
      return Center(child: CircularProgressIndicator());
    }
    // Determine if we need to show the murmur section based on classification results
    bool showMurmurSection = classificationResults != null && 
      (classificationResults!['prediction']['label'] == 'murmur' || 
       classificationResults!['prediction']['class_label'] == 'murmur');
    
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Recording',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),),
        backgroundColor: Colors.redAccent,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.info, color: Colors.white),
            onPressed: _showEcgPlacementDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header section with recording status
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    isRecording ? "Recording in Progress" : "Recording Stopped",
                    style: const TextStyle(
                      fontSize: 24,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRecording ? "Visualizing ECG and Heart Sound Below" : "Press Start to Record",
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Record Button
                  ElevatedButton(
                    onPressed: isLoading ? null : (isRecording ? handleStopRecording : handleStartRecording),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isRecording ? Colors.red : Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      isRecording ? 'Stop Recording' : 'Start Recording',
                      style: const TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Upload Button
                  ElevatedButton(
                    onPressed: isLoading || isRecording ? null : handleUploadAudio,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.upload_file, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Upload Audio',
                          style: TextStyle(fontSize: 18, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                   
                  // ECG Analysis Section using the widget
                  const SizedBox(height: 30),
                  EcgSectionWidget(
                    ecgFilePaths: ecgFilePaths,
                    ecgAnalysisResults: ecgAnalysisResults,
                    isLoading: isLoading,
                    isAnalyzing: isAnalyzingEcg,
                    onUpload: handleUploadEcgFile,
                    onAnalyze: handleAnalyzeEcg,
                    onViewResults: _showEcgAnalysisResults,
                  ),
                                    if (audioPath != null) ...[
                    const SizedBox(height: 20),
                    
                    // Get Results Button
                    ElevatedButton(
                      onPressed: isClassifying ? null : handleClassifyAudio,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          isClassifying 
                              ? const SizedBox(
                                  width: 20, 
                                  height: 20, 
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                                )
                              : const Icon(Icons.psychology, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            isClassifying ? 'Analyzing...' : 'Classify Heart Sound',
                            style: const TextStyle(fontSize: 18, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Audio Player Controls using the widget
                    AudioPlayerWidget(
                      audioPath: audioPath!,
                      position: position,
                      duration: duration,
                      isPlaying: isPlaying && currentValve == null,
                      onPlayPause: togglePlayback,
                      onSeek: handleSeek,
                    ),
                    
                    // Display classification results if available
                     if (classificationResults != null) ...[
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.purple[50],
          border: Border.all(color: Colors.purple.shade200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Classification Results',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.purple,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Predicted Class: ${_mapLabel(classificationResults!['prediction']['label'] ?? classificationResults!['prediction']['class_label'])}',
            ),
            Text(
              'Confidence: ${(classificationResults!['prediction']['confidence'] * 100).toStringAsFixed(2)}%',
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => _showClassificationResults(classificationResults!),
                  child: const Text('View Full Results'),
                ),
                if (classificationReportId != null)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ReportDetailPage(reportId: classificationReportId!),
                        ),
                      );
                    },
                    icon: const Icon(Icons.description, size: 16),
                    label: const Text('View Report'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.purple,
                    ),
                  )
                else if (isGeneratingReport)
                   TextButton.icon(
                    onPressed: null,
                    icon: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.purple),
                      ),
                    ),
                    label: Text('Generating Report...'),
                  )
                else
                  TextButton.icon(
                    onPressed: _generateClassificationReport,
                    icon: const Icon(Icons.description, size: 16),
                    label: const Text('Generate Report'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.purple,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
                    
                    // If murmur is detected, show additional section for valve recordings
                    if (showMurmurSection) ...[
                      const SizedBox(height: 30),
                      MurmurSectionWidget(
                        valveAudioPaths: valveAudioPaths,
                        murmurCharacteristicsResults: murmurCharacteristicsResults,
                        isLoading: isLoading,
                        isAnalyzing: isAnalyzingMurmur,
                        currentValve: currentValve,
                        isPlaying: isPlaying,
                        onUploadValve: handleUploadValveAudio,
                        onPlayValve: handlePlayValve,
                        onAnalyzeMurmur: handleAnalyzeMurmurCharacteristics,
                        onViewResults: _showMurmurCharacteristicsResults,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _recordingController.audioService.player.dispose();
    super.dispose();
  }

  // New method to show ECG placement dialog
  void _showEcgPlacementDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ECG Lead Placement Guide'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/ecg_placement.png', // Changed path: Assuming assets/ is declared in pubspec.yaml
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 10),
              const Text(
                'It is recommended to snap the sensor pads on the leads before application to the body. The closer to the heart the pads are, the better the measurement. The cables are color-coded to help identify proper placement.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Red: RA (Right Arm)', style: TextStyle(fontSize: 12)),
                  Text('Yellow: LA (Left Arm)', style: TextStyle(fontSize: 12)),
                  Text('Green: RL (Right Leg)', style: TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got It'),
          ),
        ],
      ),
    );
  }

  void _listenToRecordingStatus() {
    final user = _firebaseService.currentUser;
    if (user == null) return;
    final userUID = user.uid;
    print('Listening to Firestore for user: $userUID');
    _recordingStatusSubscription = FirebaseFirestore.instance
        .collection('recordings')
        .doc(userUID)
        .snapshots()
        .listen((snapshot) async {
      if (snapshot.exists) {
        final newIsRecording = snapshot['isRecording'] ?? false;
        print('Firestore isRecording: $newIsRecording');
        
        // When recording stops, fetch the new files.
        if (mounted && isRecording && !newIsRecording) {
            print("Recording finished trigger detected. Fetching latest files.");
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('New recording detected! Fetching files...'),
                backgroundColor: Colors.blue,
              ),
            );
            await _fetchLatestFiles();
        }

        if (mounted) {
          setState(() {
            isRecording = newIsRecording;
          });
        }
      }
    });
  }

  Future<void> _fetchLatestFiles() async {
    final userUID = _firebaseService.currentUser?.uid;
    if (userUID == null) {
      print("Cannot fetch files: user not logged in.");
      return;
    }
    if (mounted) {
      setState(() { isLoading = true; });
    }
  
    try {
      // List audio files from Supabase
      final audioPathPrefix = '$userUID/audio/';
      print('Fetching audio files from Supabase path: $audioPathPrefix');
      final audioFiles = await _supabase.storage
          .from(_supabaseBucket)
          .list(path: audioPathPrefix);
      print('Found ${audioFiles.length} audio files.');
      audioFiles.forEach((f) => print(' - Audio file: ${f.name}'));
  
      // List ECG files from Supabase
      final ecgPathPrefix = '$userUID/ecg/';
      print('Fetching ECG files from Supabase path: $ecgPathPrefix');
      final ecgFiles = await _supabase.storage
          .from(_supabaseBucket)
          .list(path: ecgPathPrefix);
      print('Found ${ecgFiles.length} ECG files.');
      ecgFiles.forEach((f) => print(' - ECG file: ${f.name}'));
  
      // Find the latest audio file by recording number
      String? latestAudioName;
      int maxAudioNum = -1;
      for (final f in audioFiles) {
        final match = RegExp(r'_(\d+)\.wav$').firstMatch(f.name);
        if (match != null) {
          final num = int.tryParse(match.group(1)!);
          if (num != null && num > maxAudioNum) {
            maxAudioNum = num;
            latestAudioName = f.name;
          }
        }
      }
  
      // Find the latest ECG file by recording number
      String? latestEcgName;
      int maxEcgNum = -1;
      for (final f in ecgFiles) {
        final match = RegExp(r'_(\d+)_ecg\.csv$').firstMatch(f.name);
        if (match != null) {
          final num = int.tryParse(match.group(1)!);
          if (num != null && num > maxEcgNum) {
            maxEcgNum = num;
            latestEcgName = f.name;
          }
        }
      }
      
      if (latestAudioName != null) {
        print('Latest audio file determined: $latestAudioName');
      } else {
        print('Could not determine latest audio file.');
      }
      if (latestEcgName != null) {
        print('Latest ECG file determined: $latestEcgName');
      } else {
        print('Could not determine latest ECG file.');
      }
  
      final audioUrl = (latestAudioName != null)
          ? _supabase.storage
              .from(_supabaseBucket)
              .getPublicUrl('$audioPathPrefix$latestAudioName')
          : null;
  
      final ecgUrl = (latestEcgName != null)
          ? _supabase.storage
              .from(_supabaseBucket)
              .getPublicUrl('$ecgPathPrefix$latestEcgName')
          : null;
      
      print('Public audio URL: $audioUrl');
      print('Public ECG URL: $ecgUrl');
  
      if (mounted) {
        setState(() {
          audioPath = audioUrl;
          ecgFilePaths['lead1'] = ecgUrl;
          ecgFilePaths['lead2'] = ecgUrl; // Assuming same file for both leads
        });
      }

      if (audioUrl != null || ecgUrl != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Latest recordings loaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not find any new recordings in storage.'),
            backgroundColor: Colors.orange,
          ),
        );
      }

    } catch (e) {
      print('Error fetching latest files: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching files: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() { isLoading = false; });
    }
  }
}