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

class RecordingPage extends StatefulWidget {
  const RecordingPage({super.key});

  @override
  _RecordingPageState createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  bool isRecording = false;
  bool isLoading = false;
  bool isPlaying = false;
  bool isClassifying = false;
  String? audioPath;
  Duration duration = Duration.zero;
  Duration position = Duration.zero;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final supabase = Supabase.instance.client;
  final String _bucketName = 'audio-recordings';
  final String _flaskApiUrl = 'http://192.168.1.6:5000/classify'; // Update with your Flask server URL
  
  // Classification results
  Map<String, dynamic>? classificationResults;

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

      if (result != null && result.files.single.path != null) {
        // Get file details from picked file
        File file = File(result.files.single.path!);
        final fileSize = await file.length();
        final fileType = result.files.single.extension ?? 'mp3';
        
        // Create a unique filename with timestamp
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final fileName = 'audio_${timestamp}.$fileType';
        final folderPath = user.uid;
        final filePath = '$folderPath/$fileName';
        
        print('Attempting to upload to Supabase bucket: $_bucketName');
        print('File path in Supabase: $filePath');
        
        // STEP 1: Upload file to Supabase ONLY
        await supabase.storage
            .from(_bucketName)
            .upload(filePath, file);
        
        // Get public URL for the uploaded file
        final publicUrl = supabase.storage
            .from(_bucketName)
            .getPublicUrl(filePath);
            
        print('Successfully uploaded file to Supabase at: $publicUrl');
        
        // STEP 2: Save metadata to Firebase (using audio_recording2 collection)
        try {
          // Generate a document ID
          final recordId = timestamp.toString();
          
          // Save metadata to audio_recording2 collection
          await _firestore.collection('audio_recording2').doc(recordId).set({
            'fileName': fileName,
            'fileSize': fileSize,
            'fileType': fileType,
            'timestamp': FieldValue.serverTimestamp(),
            'user_id': user.uid
          });
          
          print('Metadata saved to Firebase in audio_recording2 collection');
          
          // Update UI
          setState(() {
            audioPath = file.path;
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
          // File uploaded to Supabase but metadata failed - notify user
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

  Future<void> togglePlayback() async {
    if (audioPath == null) return;

    try {
      if (isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.play(DeviceFileSource(audioPath!));
      }
      setState(() {
        isPlaying = !isPlaying;
      });
    } catch (e) {
      print('Error playing audio: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to play audio: $e')),
      );
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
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
      final request = http.MultipartRequest('POST', Uri.parse(_flaskApiUrl));
      final file = File(audioPath!);
      final fileStream = http.ByteStream(file.openRead());
      final fileLength = await file.length();
      
      final multipartFile = http.MultipartFile(
        'audio', 
        fileStream, 
        fileLength,
        filename: file.path.split('/').last
      );
      
      request.files.add(multipartFile);
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        
        setState(() {
          classificationResults = result;
        });
        
        _showClassificationResults(result);
        
        // Save to Firestore using existing fields
        final user = _auth.currentUser;
        if (user != null) {
          final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
          final recordingId = audioPath!.split('/').last;

          await _firestore.collection('results_classification').doc(timestamp).set({
            'user_id': user.uid,
            'recording_id': recordingId,
            'type': 'severity_model',
            'Diastolic_Timing': result['prediction']['details']['diastolic_timing'] ?? '',
            'Most_Audible_Location': result['prediction']['details']['most_audible_location'] ?? '',
            'Murmur': result['prediction']['details']['murmur'] ?? '',
            'Murmur_Locations': result['prediction']['details']['murmur_locations'] ?? '',
            'Systolic_Timing': result['prediction']['details']['systolic_timing'] ?? '',
            // 'classification_results': result['prediction']['details'] ?? {},
            'Prediction': result['prediction']['confidence'] ?? 0.0,
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Results saved successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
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

  void _showClassificationResults(Map<String, dynamic> results) {
    final prediction = results['prediction'];
    final details = prediction['details'];
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Heart Sound Classification Results'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Confidence: ${(prediction['confidence'] * 100).toStringAsFixed(2)}%', 
                style: const TextStyle(fontWeight: FontWeight.bold)),
              const Divider(),
              Text('Murmur: ${details['murmur']}'),
              Text('Murmur Locations: ${details['murmur_locations']}'),
              Text('Systolic Timing: ${details['systolic_timing']}'),
              Text('Most Audible Location: ${details['most_audible_location']}'),
              Text('Diastolic Timing: ${details['diastolic_timing']}'),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recording'),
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
                            Text('Murmur: ${classificationResults!['prediction']['details']['murmur']}'),
                            Text('Confidence: ${(classificationResults!['prediction']['confidence'] * 100).toStringAsFixed(2)}%'),
                            const SizedBox(height: 4),
                            TextButton(
                              onPressed: () => _showClassificationResults(classificationResults!),
                              child: const Text('View Full Results'),
                            ),
                          ],
                        ),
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
    _audioPlayer.dispose();
    super.dispose();
  }
}