import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:typed_data';
import 'dart:io' if (dart.library.html) 'dart:html' as html;
import 'package:path_provider/path_provider.dart';
import 'package:google_fonts/google_fonts.dart';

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

  bool isRecording = false;
  bool isLoading = false;
  bool isPlaying = false;
  bool isClassifying = false;
  bool isAnalyzingMurmur = false; // New: Flag for murmur analysis process
  String? audioPath;
  Duration duration = Duration.zero;
  Duration position = Duration.zero;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final supabase = Supabase.instance.client;
  final String _bucketName = 'audio-recordings';
  final String _flaskApiUrl = 'http://192.168.1.4:5000/classify';
  final String _murmurApiUrl = 'http://192.168.1.4:5000/predict_murmur_characteristics'; // New: API endpoint for murmur characteristics
  final String _ecgApiUrl = 'http://192.168.1.4:5000/analyze_ecg';
  
  // Classification results
  Map<String, dynamic>? classificationResults;
  Map<String, dynamic>? murmurCharacteristicsResults; // New: Store murmur characteristics
  Map<String, dynamic>? ecgAnalysisResults;
  // New: Map to store paths for each valve recording
  Map<String, String?> valveAudioPaths = {
    'AV': null,
    'PV': null,
    'TV': null,
    'MV': null,
  };
  
  // ECG-related variables
  Map<String, String?> ecgFilePaths = {
    'lead1': null,
    'lead2': null,
  };
  bool isAnalyzingEcg = false;

  // New: Track currently selected valve and playing audio
  String? currentValve;
  String? currentlyPlayingAudio;

  @override
  void initState() {
    super.initState();
    _setupAudioPlayer();
  }

  void _setupAudioPlayer() {
    _audioPlayer.onDurationChanged.listen((newDuration) {
      setState(() {
        duration = newDuration;
      });
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      setState(() {
        position = newPosition;
      });
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      setState(() {
        isPlaying = false;
        position = Duration.zero;
      });
    });
  }

  // Keep your existing methods (startRecording, stopRecording, uploadAudio) as they are
  // Upload method for ECG leads
Future<void> uploadEcgFile() async {
  try {
    setState(() {
      isLoading = true;
    });
    
    // Get current user from Firebase Auth
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not authenticated.");
    }

    // Pick CSV file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
      allowMultiple: false,
    );

    if (result != null) {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        if (result.files.single.path == null) return;
        File file = File(result.files.single.path!);
        bytes = await file.readAsBytes();
        fileName = result.files.single.name;
      }

      if (bytes == null || fileName == null) {
        throw Exception("Failed to get file data");
      }
      
      // Create a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = 'ecg_${timestamp}.csv';
      final folderPath = user.uid;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      print('Successfully uploaded ECG to Supabase at: $publicUrl');
      
      // Save metadata to Firebase
      try {
        await _firestore.collection('ecg_recordings').doc(timestamp.toString()).set({
          'fileName': uniqueFileName,
          'fileType': 'csv',
          'timestamp': FieldValue.serverTimestamp(),
          'user_id': user.uid
        });
        
        // Update UI - store the same file for both leads since they're in the same file
        setState(() {
          ecgFilePaths['lead1'] = publicUrl;
          ecgFilePaths['lead2'] = publicUrl; // Use the same file for both leads
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ECG file uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        print('Firebase error: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File uploaded but metadata could not be saved: ${e.toString()}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  } catch (e) {
    print('Error in ECG upload: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error uploading ECG: ${e.toString()}'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    setState(() {
      isLoading = false;
    });
  }
}

List<String>? ecgColumnNames;

// New method to parse CSV headers
Future<List<String>?> parseEcgColumnNames(String fileUrl) async {
  try {
    final response = await http.get(Uri.parse(fileUrl));
    if (response.statusCode != 200) {
      return null;
    }
    
    // Get the first line of the CSV which contains headers
    final csvData = utf8.decode(response.bodyBytes);
    final lines = csvData.split('\n');
    if (lines.isEmpty) return null;
    
    // Parse headers, handle quoted column names
    final headers = lines[0].split(',')
        .map((header) => header.trim().replaceAll(RegExp('[\'"]'), ''))
        .toList();
    
    print('Detected ECG columns: $headers');
    return headers;
  } catch (e) {
    print('Error parsing ECG columns: $e');
    return null;
  }
}

// Method to find best matching V-lead column
String? findVLeadColumn(List<String> columns) {
  // Try to find any V-lead column (V1, V2, V3, V4, V5)
  for (final column in columns) {
    final cleanColumn = column.replaceAll(RegExp('[\'"]'), '');
    if (RegExp(r'^V[1-5]$', caseSensitive: false).hasMatch(cleanColumn)) {
      return column;
    }
  }
  return null;
}
// Method to analyze ECG data
// Method to analyze ECG data
Future<void> analyzeEcg() async {
  if (ecgFilePaths['lead1'] == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please upload an ECG file first'),
        backgroundColor: Colors.orange,
      ),
    );
    return;
  }

  setState(() {
    isAnalyzingEcg = true;
  });

  try {
    // Parse column names first
    final fileUrl = ecgFilePaths['lead1']!;
    final columns = await parseEcgColumnNames(fileUrl);
    
    // Get file data
    final response = await http.get(Uri.parse(fileUrl));
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch ECG file from URL');
    }
    
    // Create multipart request
    final request = http.MultipartRequest('POST', Uri.parse(_ecgApiUrl));
    
    // Add the ECG data file
    request.files.add(
      http.MultipartFile.fromBytes(
        'ecg_data',
        response.bodyBytes,
        filename: 'ecg_data.csv',
      ),
    );
    
    // Handle column detection
    if (columns != null && columns.isNotEmpty) {
      // For lead1, use 'MLII' if available
      String? lead1Column;
      for (final column in columns) {
        if (column.contains('MLII')) {
          lead1Column = column;
          break;
        }
      }
      
      // For lead2, find any V-lead column
      String? vLeadColumn = findVLeadColumn(columns);
      
      // Add detected columns to request
      if (lead1Column != null) {
        request.fields['lead1_column'] = lead1Column;
        print('Using lead1 column: $lead1Column');
      } else {
        request.fields['lead1_column'] = "'MLII'"; // Fallback
      }
      
      if (vLeadColumn != null) {
        request.fields['lead2_column'] = vLeadColumn;
        print('Using lead2 column: $vLeadColumn');
      } else {
        request.fields['lead2_column'] = "'V5'"; // Fallback
      }
    } else {
      // Fallback to default columns with quotes
      request.fields['lead1_column'] = "'MLII'";
      request.fields['lead2_column'] = "'V5'";
    }
    
    request.fields['num_predictions'] = '100';
    request.fields['auto_detect_leads'] = 'true'; // Tell server to try auto-detection

    // Send request and process response
    final streamedResponse = await request.send();
    final response2 = await http.Response.fromStream(streamedResponse);
    
    if (response2.statusCode == 200) {
      final result = jsonDecode(response2.body);
      
      setState(() {
        ecgAnalysisResults = result;
      });
      
      _showEcgAnalysisResults(result);
      
      // Save to Firestore
      final user = _auth.currentUser;
      if (user != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
        await _firestore
           .collection('ecg_analysis_results')
           .doc(timestamp)
           .set({
          'user_id': user.uid,
          'ecg_file': fileUrl,
          'results': result,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } else {
      throw Exception('Failed to analyze ECG: ${response2.statusCode} - ${response2.body}');
    }
  } catch (e) {
    print('ECG analysis error: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error analyzing ECG: ${e.toString()}'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    setState(() {
      isAnalyzingEcg = false;
    });
  }
}

// Method to show ECG analysis results
void _showEcgAnalysisResults(Map<String, dynamic> results) {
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
  
  showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Row(
        children: [
          const Text('ECG Analysis Results'),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _getSeverityColor(overallSeverity),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              overallSeverity,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                  Text('Overall Severity Rating: $overallSeverity'), // Added explicit severity display here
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
    ),
  );
}

// Add this helper method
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
// Helper methods for ECG results display
Color _getSeverityColor(String severity) {
  switch (severity.toUpperCase()) {
    case 'HIGH':
      return Colors.red;
    case 'MEDIUM':
      return Colors.orange;
    case 'LOW':
      return Colors.yellow.shade700;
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
  // Modified togglePlayback method to handle both main audio and valve recordings
  Future<void> togglePlayback() async {
    String? audioToPlay = currentValve != null ? valveAudioPaths[currentValve] : audioPath;
    
    if (audioToPlay == null) return;

    try {
      if (isPlaying && currentlyPlayingAudio == audioToPlay) {
        await _audioPlayer.pause();
        setState(() {
          isPlaying = false;
          currentlyPlayingAudio = null;
        });
      } else {
        // If playing something else, stop it first
        if (isPlaying) {
          await _audioPlayer.stop();
        }
        
        if (kIsWeb) {
          // For web, use the URL directly
          await _audioPlayer.play(UrlSource(audioToPlay));
        } else {
          // For mobile, use the local file
          await _audioPlayer.play(DeviceFileSource(audioToPlay));
        }
        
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
  
  Future<void> startRecording() async {
  if (isLoading) return;
  setState(() {
    isLoading = true;
    isRecording = true;
  });

  try {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User is not authenticated.");
    }

    final uid = user.uid;
    print("Authenticated User UID: $uid");

    await _firestore.collection('recordings').doc(uid).set({
      'isRecording': true,
      'timestamp': DateTime.now(),
    });

    print("Recording started successfully.");
  } catch (e) {
    print("Failed to start recording: $e");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to start recording: $e')),
    );
  } finally {
    setState(() {
      isLoading = false;
    });
  }
}

Future<void> stopRecording() async {
  if (isLoading) return;
  setState(() {
    isLoading = true;
    isRecording = false;
  });

  try {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore.collection('recordings').doc(user.uid).set({
      'isRecording': false,
      'timestamp': DateTime.now(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recording saved!')),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to stop recording: $e')),
    );
  } finally {
    setState(() {
      isLoading = false;
    });
  }
}

Future<void> uploadAudio() async {
  try {
    setState(() {
      isLoading = true;
    });

    // Debug Supabase connection
    print('Supabase client initialized: ${supabase != null}');
    
    // Get current user from Firebase Auth
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not authenticated.");
    }

    // Pick audio file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );

    if (result != null) {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        // Web platform handling
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        // Mobile platform handling
        if (result.files.single.path == null) return;
        File file = File(result.files.single.path!);
        bytes = await file.readAsBytes();
        fileName = result.files.single.name;
      }

      if (bytes == null || fileName == null) {
        throw Exception("Failed to get file data");
      }

      final fileSize = bytes.length;
      final fileType = fileName.split('.').last;
      
      // Create a unique filename with timestamp
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = 'audio_${timestamp}.$fileType';
      final folderPath = user.uid;
      final filePath = '$folderPath/$uniqueFileName';
      
      print('Attempting to upload to Supabase bucket: $_bucketName');
      print('File path in Supabase: $filePath');
      
      // Upload file to Supabase
      await supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      print('Successfully uploaded file to Supabase at: $publicUrl');
      
      // Save metadata to Firebase
      try {
        final recordId = timestamp.toString();
        
        await _firestore.collection('audio_recording2').doc(recordId).set({
          'fileName': uniqueFileName,
          'fileSize': fileSize,
          'fileType': fileType,
          'timestamp': FieldValue.serverTimestamp(),
          'user_id': user.uid
        });
        
        print('Metadata saved to Firebase in audio_recording2 collection');
        
        // Update UI
        setState(() {
          audioPath = publicUrl; // Store the public URL instead of local path
        });
        
        _setupAudioPlayer();
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Audio file uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (firestoreError) {
        print('Firestore error: $firestoreError');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File uploaded but metadata could not be saved: ${firestoreError.toString()}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  } catch (e) {
    print('Error in upload process: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error uploading audio: ${e.toString()}'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    setState(() {
      isLoading = false;
    });
  }
}

Future<void> classifyAudio() async {
  if (audioPath == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please upload an audio file first'),
        backgroundColor: Colors.orange,
      ),
    );
    return;
  }

  setState(() {
    isClassifying = true;
  });

  try {
    // Create multipart request
    final request = http.MultipartRequest('POST', Uri.parse(_flaskApiUrl));
    
    // Handle file based on platform
    // Handle file based on platform
if (kIsWeb) {
  // For web, get the audio file from Supabase URL
  final response = await http.get(Uri.parse(audioPath!));
  if (response.statusCode != 200) {
    throw Exception('Failed to fetch audio file from URL');
  }
  
  request.files.add(
    http.MultipartFile.fromBytes(
      'audio',
      response.bodyBytes,
      filename: 'audio.wav',
    ),
  );
} else {
  // For mobile, download the file from the URL to a temp file
  final response = await http.get(Uri.parse(audioPath!));
  if (response.statusCode != 200) {
    throw Exception('Failed to fetch audio file from URL');
  }
  
  // Get a temp directory
  final tempDir = await getTemporaryDirectory();
  final tempFile = File('${tempDir.path}/audio.wav');
  
  // Write the file data
  await tempFile.writeAsBytes(response.bodyBytes);

  // Add the file to the request
  request.files.add(
    await http.MultipartFile.fromPath(
      'audio',
      tempFile.path,
    ),
  );
}

    // Add headers
    request.headers.addAll({
      'Content-Type': 'multipart/form-data',
    });

    // Send request and get response
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    
    if (response.statusCode == 200) {
      final result = jsonDecode(response.body);
      
      // Map raw to human before setState/save
      if (result['prediction']?['class_label'] != null) {
        final raw = result['prediction']['class_label'];
        final mapped = _mapLabel(raw);
        // overwrite label in the JSON
        result['prediction']['label'] = mapped;
      } else if (result['prediction']?['label'] != null) {
        final raw = result['prediction']['label'];
        final mapped = _mapLabel(raw);
        // overwrite label in the JSON
        result['prediction']['label'] = mapped;
      }
      
      setState(() {
        classificationResults = result;
      });
      
      _showClassificationResults(result);
      
      // Save to Firestore
      final user = _auth.currentUser;
      if (user != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
        await _firestore
           .collection('results_classification')
           .doc(timestamp)
           .set({
          'user_id': user.uid,
          'recording_id': audioPath!.split('/').last,
          'type': 'classification_model',
          'predicted_class': result['prediction']['label'],  // already mapped
          'confidence': result['prediction']['confidence'],
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Results saved successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      throw Exception('Failed to classify: ${response.statusCode} - ${response.body}');
    }
  } catch (e) {
    print('Classification error: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error classifying audio: ${e.toString()}'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    setState(() {
      isClassifying = false;
    });
  }
}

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

void _showClassificationResults(Map<String, dynamic> results) {
  final raw = results['prediction']['label'] ?? results['prediction']['class_label'];
  final text = _mapLabel(raw);
  showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Heart Sound Classification Results'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
    ),
  );
}

  // New method to upload valve-specific recordings
  Future<void> uploadValveAudio(String valve) async {
    try {
      setState(() {
        isLoading = true;
      });
      
      // Get current user from Firebase Auth
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception("User not authenticated.");
      }

      // Pick audio file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null) {
        Uint8List? bytes;
        String? fileName;
        
        if (kIsWeb) {
          bytes = result.files.single.bytes;
          fileName = result.files.single.name;
        } else {
          if (result.files.single.path == null) return;
          File file = File(result.files.single.path!);
          bytes = await file.readAsBytes();
          fileName = result.files.single.name;
        }

        if (bytes == null || fileName == null) {
          throw Exception("Failed to get file data");
        }

        final fileSize = bytes.length;
        final fileType = fileName.split('.').last;
        
        // Create a unique filename with valve identifier
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final uniqueFileName = 'audio_${valve}_${timestamp}.$fileType';
        final folderPath = user.uid;
        final filePath = '$folderPath/$uniqueFileName';
        
        // Upload file to Supabase
        await supabase.storage
            .from(_bucketName)
            .uploadBinary(filePath, bytes);
        
        // Get public URL for the uploaded file
        final publicUrl = supabase.storage
            .from(_bucketName)
            .getPublicUrl(filePath);
            
        print('Successfully uploaded $valve recording to Supabase at: $publicUrl');
        
        // Save metadata to Firebase
        try {
          final recordId = "${valve}_${timestamp}";
          
          await _firestore.collection('valve_recordings').doc(recordId).set({
            'fileName': uniqueFileName,
            'fileSize': fileSize,
            'fileType': fileType,
            'valve': valve,
            'timestamp': FieldValue.serverTimestamp(),
            'user_id': user.uid
          });
          
          // Update UI
          setState(() {
            valveAudioPaths[valve] = publicUrl; // Store the public URL
            currentValve = valve; // Set as current valve for playback
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$valve recording uploaded successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } catch (firestoreError) {
          print('Firestore error: $firestoreError');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File uploaded but metadata could not be saved'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      print('Error in valve upload process: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading valve recording: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // New method for murmur characteristics analysis
  Future<void> analyzeMurmurCharacteristics() async {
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

    setState(() {
      isAnalyzingMurmur = true;
    });

    try {
      // Create multipart request for the murmur characteristics endpoint
      final request = http.MultipartRequest('POST', Uri.parse(_murmurApiUrl));
      
      // Add each valve recording to the request
      for (final entry in valveAudioPaths.entries) {
        final valve = entry.key;
        final audioUrl = entry.value!;
        
        // Get the audio data from URL
        final response = await http.get(Uri.parse(audioUrl));
        if (response.statusCode != 200) {
          throw Exception('Failed to fetch audio file for $valve from URL');
        }
        
        request.files.add(
          http.MultipartFile.fromBytes(
            valve, // Use valve name (AV, PV, TV, MV) as the field name
            response.bodyBytes,
            filename: '${valve}.wav',
          ),
        );
      }
      
      // Optionally add original locations if available
      if (classificationResults != null) {
        request.fields['original_locations'] = 'AV+PV+TV+MV'; // Default comprehensive
      }

      // Send request and get response
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        
        setState(() {
          murmurCharacteristicsResults = result;
        });
        
        _showMurmurCharacteristicsResults(result);
        
        // Save to Firestore
        final user = _auth.currentUser;
        if (user != null) {
          final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
          await _firestore
             .collection('murmur_characteristics_results')
             .doc(timestamp)
             .set({
            'user_id': user.uid,
            'valve_recordings': valveAudioPaths.map((k, v) => MapEntry(k, v ?? "None")),
            'results': result,
            'timestamp': FieldValue.serverTimestamp(),
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Murmur characteristics saved successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        throw Exception('Failed to analyze murmur: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Murmur analysis error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error analyzing murmur: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isAnalyzingMurmur = false;
      });
    }
  }

  // New method to show murmur characteristics results
  void _showMurmurCharacteristicsResults(Map<String, dynamic> results) {
    final characteristics = results['murmur_characteristics'];
    if (characteristics == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No murmur characteristics found in results'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                    onPressed: isLoading ? null : (isRecording ? stopRecording : startRecording),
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
                    onPressed: isLoading || isRecording ? null : uploadAudio,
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
                   // New ECG Analysis Section
const SizedBox(height: 30),
Container(
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.blue[50],
    border: Border.all(color: Colors.blue),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.monitor_heart_outlined, color: Colors.blue),
          SizedBox(width: 8),
          Text(
            'ECG Analysis',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      const Text(
        'Upload ECG lead files (CSV format) to analyze heart rhythm and detect arrhythmias.',
        style: TextStyle(fontSize: 14),
      ),
      const SizedBox(height: 16),
      
      // ECG lead upload buttons
      Row(
        children: [
          Expanded(
            child: ElevatedButton(
  onPressed: isLoading ? null : uploadEcgFile,
  style: ElevatedButton.styleFrom(
    backgroundColor: ecgFilePaths['lead1'] != null ? Colors.green : Colors.blue,
    padding: const EdgeInsets.symmetric(vertical: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.upload_file, color: Colors.white),
      const SizedBox(width: 8),
      Text(
        ecgFilePaths['lead1'] != null ? 'ECG Uploaded ✓' : 'Upload ECG File (CSV)',
        style: const TextStyle(fontSize: 16, color: Colors.white),
      ),
    ],
  ),
),
          ),
        ],
      ),
      
      const SizedBox(height: 16),
      
      // Analyze ECG button
      ElevatedButton(
        onPressed: ecgFilePaths.values.every((path) => path != null) && !isAnalyzingEcg 
                  ? analyzeEcg 
                  : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            isAnalyzingEcg 
                ? const SizedBox(
                    width: 20, 
                    height: 20, 
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                  )
                : const Icon(Icons.monitor_heart, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              isAnalyzingEcg ? 'Analyzing...' : 'Analyze ECG',
              style: const TextStyle(fontSize: 16, color: Colors.white),
            ),
          ],
        ),
      ),
      
      // Display ECG analysis results if available
      if (ecgAnalysisResults != null) ...[
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']).withOpacity(0.1),
            border: Border.all(color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity'])),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _getSeverityIcon(ecgAnalysisResults!['summary']['overall_severity']),
                    color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ECG Analysis Results',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Heart Rate: ${ecgAnalysisResults!['summary']['average_heart_rate'].toStringAsFixed(1)} BPM',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              
              if (ecgAnalysisResults!['arrhythmia_results'].isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Arrhythmias Detected: ${ecgAnalysisResults!['arrhythmia_results'].length}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Severity: ${ecgAnalysisResults!['summary']['overall_severity']}',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: _getSeverityColor(ecgAnalysisResults!['summary']['overall_severity']),
                  ),
                ),
              ] else
                const Text(
                  'No arrhythmias detected',
                  style: TextStyle(color: Colors.green),
                ),
              
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => _showEcgAnalysisResults(ecgAnalysisResults!),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: const Text('View Detailed Results'),
              ),
            ],
          ),
        ),
      ],
    ],
  ),
),
                  if (audioPath != null) ...[
                    const SizedBox(height: 20),
                    
                    // Get Results Button
                    ElevatedButton(
                      onPressed: isClassifying ? null : classifyAudio,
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
                    
                    // Audio Player Controls
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          // Progress Bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_formatDuration(position)),
                              Expanded(
                                child: Slider(
                                  value: position.inSeconds.toDouble(),
                                  max: duration.inSeconds.toDouble(),
                                  onChanged: (value) async {
                                    final newPosition = Duration(seconds: value.toInt());
                                    await _audioPlayer.seek(newPosition);
                                    setState(() {
                                      position = newPosition;
                                    });
                                  },
                                ),
                              ),
                              Text(_formatDuration(duration)),
                            ],
                          ),
                          // Play/Pause Button
                          IconButton(
                            onPressed: togglePlayback,
                            icon: Icon(
                              isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                              size: 48,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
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
                            TextButton(
                              onPressed: () => _showClassificationResults(classificationResults!),
                              child: const Text('View Full Results'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    
                    // If murmur is detected, show additional section for valve recordings
                    if (showMurmurSection) ...[
                      const SizedBox(height: 30),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.amber[50],
                          border: Border.all(color: Colors.amber),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.info_outline, color: Colors.amber),
                                SizedBox(width: 8),
                                Text(
                                  'Murmur Detected',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'For detailed murmur analysis, please upload recordings for all four heart valve positions (AV, PV, TV, MV).',
                              style: TextStyle(fontSize: 14),
                            ),
                            const SizedBox(height: 16),
                            
                            // Valve upload buttons in a grid
                            GridView.count(
                              crossAxisCount: 2,
                              childAspectRatio: 2.5,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              children: [
                                for (final valve in ['AV', 'PV', 'TV', 'MV'])
                                  ElevatedButton(
                                    onPressed: isLoading ? null : () => uploadValveAudio(valve),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: valveAudioPaths[valve] != null ? Colors.green : Colors.blue,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          valve,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          valveAudioPaths[valve] != null ? 'Uploaded ✓' : 'Upload',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                                                        // Audio controls for valve recordings
                            if (valveAudioPaths.values.any((path) => path != null)) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Listen to Valve Recordings:',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final entry in valveAudioPaths.entries)
                                          if (entry.value != null)
                                            ElevatedButton(
                                              onPressed: () {
                                                setState(() {
                                                  currentValve = entry.key;
                                                });
                                                togglePlayback();
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: currentValve == entry.key && isPlaying 
                                                                 ? Colors.red 
                                                                 : Colors.teal,
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 12, 
                                                  vertical: 8
                                                ),
                                              ),
                                              child: Text(
                                                currentValve == entry.key && isPlaying 
                                                ? 'Stop ${entry.key}' 
                                                : 'Play ${entry.key}',
                                              ),
                                            ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            
                            const SizedBox(height: 16),
                            
                            // Analyze murmur button
                            ElevatedButton(
                              onPressed: valveAudioPaths.values.every((path) => path != null) && !isAnalyzingMurmur 
                                        ? analyzeMurmurCharacteristics 
                                        : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  isAnalyzingMurmur 
                                      ? const SizedBox(
                                          width: 20, 
                                          height: 20, 
                                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                                        )
                                      : const Icon(Icons.monitor_heart, color: Colors.white),
                                  const SizedBox(width: 8),
                                  Text(
                                    isAnalyzingMurmur ? 'Analyzing...' : 'Analyze Murmur Characteristics',
                                    style: const TextStyle(fontSize: 16, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            
                            // Display murmur characteristics results if available
                            if (murmurCharacteristicsResults != null) ...[
                              const SizedBox(height: 20),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.amber[50],
                                  border: Border.all(color: Colors.amber.shade300),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Murmur Characteristics',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.amber,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    
                                    if (murmurCharacteristicsResults!['murmur_characteristics'] != null) ...[
                                      for (final entry in (murmurCharacteristicsResults!['murmur_characteristics'] as Map<String, dynamic>).entries.take(3)) ...[
                                        Text(
                                          '${entry.key.replaceAll('_', ' ')}: ${entry.value['prediction']}',
                                          style: const TextStyle(fontWeight: FontWeight.w500),
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                      
                                      TextButton(
                                        onPressed: () => _showMurmurCharacteristicsResults(murmurCharacteristicsResults!),
                                        child: const Text('View All Details'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    // After the closing of the murmur section (around line 947) in your build method
// Add this code:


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
    _audioPlayer.dispose();
    super.dispose();
  }
}