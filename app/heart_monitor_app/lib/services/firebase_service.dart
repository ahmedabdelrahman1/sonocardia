import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'onesignal_notification_service.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  /// Get the currently authenticated user
  User? get currentUser => _auth.currentUser;
  
  /// Check if a user is currently authenticated
  bool get isUserAuthenticated => currentUser != null;
  
  /// Start a new recording session
  Future<void> startRecording() async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");

    await _firestore.collection('recordings').doc(user.uid).set({
      'isRecording': true,
      'timestamp': DateTime.now(),
    });
  }
  
  /// Stop the current recording session
  Future<void> stopRecording() async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");

    await _firestore.collection('recordings').doc(user.uid).set({
      'isRecording': false,
      'timestamp': DateTime.now(),
    });
  }
  
  /// Save metadata for a regular audio recording
  Future<void> saveAudioMetadata(String audioUrl) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = audioUrl.split('/').last;
    final fileType = fileName.split('.').last;
    
    await _firestore.collection('audio_recording2').doc(timestamp.toString()).set({
      'fileName': fileName,
      'fileType': fileType,
      'url': audioUrl,
      'timestamp': FieldValue.serverTimestamp(),
      'user_id': user.uid
    });
  }
  
  /// Save metadata for a valve-specific audio recording
  Future<void> saveValveAudioMetadata(String audioUrl, String valve) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = audioUrl.split('/').last;
    final fileType = fileName.split('.').last;
    final recordId = "${valve}_${timestamp}";
    
    await _firestore.collection('valve_recordings').doc(recordId).set({
      'fileName': fileName,
      'fileType': fileType,
      'url': audioUrl,
      'valve': valve,
      'timestamp': FieldValue.serverTimestamp(),
      'user_id': user.uid
    });
  }
  
  /// Save metadata for an ECG recording
  Future<void> saveEcgMetadata(String ecgUrl) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = ecgUrl.split('/').last;
    
    await _firestore.collection('ecg_recordings').doc(timestamp.toString()).set({
      'fileName': fileName,
      'fileType': 'csv',
      'url': ecgUrl,
      'timestamp': FieldValue.serverTimestamp(),
      'user_id': user.uid
    });
  }
  
  /// Save heart sound classification results
  Future<void> saveClassificationResult(String audioUrl, Map<String, dynamic> result) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    
    // Extract values with null checks to avoid runtime errors
    String? predictedClass;
    double? confidence;
    
    if (result.containsKey('prediction') && result['prediction'] is Map) {
      final prediction = result['prediction'] as Map<String, dynamic>;
      predictedClass = prediction['label'] ?? prediction['class_label'];
      confidence = prediction['confidence'] is num ? prediction['confidence'] : 0.0;
    }
    
    await _firestore.collection('results_classification').doc(timestamp).set({
      'user_id': user.uid,
      'recording_id': audioUrl.split('/').last,
      'recording_url': audioUrl,
      'type': 'classification_model',
      'predicted_class': predictedClass ?? 'unknown',
      'confidence': confidence ?? 0.0,
      'raw_result': result,
      'timestamp': FieldValue.serverTimestamp(),
      'doctor_approved': false,
      'approved_at': null,
    });
  }
  
  /// Save ECG analysis results
  Future<void> saveEcgResults(String ecgUrl, Map<String, dynamic> results) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    
    // Extract summary info for easier querying
    String severity = 'NORMAL';
    double heartRate = 0.0;
    int arrhythmiaCount = 0;
    
    if (results.containsKey('summary') && results['summary'] is Map) {
      final summary = results['summary'] as Map<String, dynamic>;
      severity = summary['overall_severity']?.toString() ?? 'NORMAL';
      
      if (summary['average_heart_rate'] is num) {
        heartRate = (summary['average_heart_rate'] as num).toDouble();
      }
    }
    
    if (results.containsKey('arrhythmia_results') && results['arrhythmia_results'] is List) {
      arrhythmiaCount = (results['arrhythmia_results'] as List).length;
    }
    
    await _firestore.collection('ecg_analysis_results').doc(timestamp).set({
      'user_id': user.uid,
      'ecg_file': ecgUrl,
      'severity': severity,
      'heart_rate': heartRate,
      'arrhythmia_count': arrhythmiaCount,
      'results': results,
      'timestamp': FieldValue.serverTimestamp(),
      'created_at': DateTime.now().toIso8601String(),
      'doctor_approved': false,
      'approved_at': null,
    });
  }
  
  /// Save murmur analysis results
  Future<void> saveMurmurResults(Map<String, String> valveAudioPaths, Map<String, dynamic> results) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    
    // Extract some key characteristics for easier querying if available
    Map<String, dynamic> characteristics = {};
    
    if (results.containsKey('murmur_characteristics') && 
        results['murmur_characteristics'] is Map<String, dynamic>) {
      
      final murmurChars = results['murmur_characteristics'] as Map<String, dynamic>;
      
      for (final entry in murmurChars.entries) {
        if (entry.value is Map && entry.value['prediction'] != null) {
          characteristics[entry.key] = entry.value['prediction'];
        }
      }
    }
    
    await _firestore.collection('murmur_characteristics_results').doc(timestamp).set({
      'user_id': user.uid,
      'valve_recordings': valveAudioPaths,
      'key_characteristics': characteristics,
      'results': results,
      'timestamp': FieldValue.serverTimestamp(),
      'created_at': DateTime.now().toIso8601String(),
      'doctor_approved': false,
      'approved_at': null,
    });
  }
  
  /// Retrieve a user's recent recordings
  Future<List<DocumentSnapshot>> getUserRecordings({int limit = 10}) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final snapshot = await _firestore
        .collection('audio_recording2')
        .where('user_id', isEqualTo: user.uid)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
        
    return snapshot.docs;
  }
  
  /// Retrieve a user's recent classification results
  Future<List<DocumentSnapshot>> getUserClassificationResults({int limit = 10}) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final snapshot = await _firestore
        .collection('results_classification')
        .where('user_id', isEqualTo: user.uid)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
        
    return snapshot.docs;
  }
  
  /// Retrieve a user's recent ECG analysis results
  Future<List<DocumentSnapshot>> getUserEcgResults({int limit = 10}) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final snapshot = await _firestore
        .collection('ecg_analysis_results')
        .where('user_id', isEqualTo: user.uid)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
        
    return snapshot.docs;
  }
  
  /// Retrieve a user's recent murmur analysis results
  Future<List<DocumentSnapshot>> getUserMurmurResults({int limit = 10}) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    final snapshot = await _firestore
        .collection('murmur_characteristics_results')
        .where('user_id', isEqualTo: user.uid)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
        
    return snapshot.docs;
  }
  
  /// Delete a specific recording and its associated results
  Future<void> deleteRecording(String recordingId) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    // Delete the recording document
    await _firestore.collection('audio_recording2').doc(recordingId).delete();
    
    // Find and delete any associated classification results
    final resultsQuery = await _firestore
        .collection('results_classification')
        .where('recording_id', isEqualTo: recordingId)
        .get();
        
    for (final doc in resultsQuery.docs) {
      await doc.reference.delete();
    }
  }
  
  /// Add a medical note to a recording
  Future<void> addNoteToRecording(String recordingId, String note) async {
    final user = currentUser;
    if (user == null) throw Exception("User not authenticated.");
    
    await _firestore.collection('audio_recording2').doc(recordingId).update({
      'notes': FieldValue.arrayUnion([{
        'text': note,
        'created_at': DateTime.now().toIso8601String(),
        'created_by': user.uid
      }])
    });
  }
  Future<void> sendNotificationToDoctor(
  String doctorId, 
  String patientName, 
  String date, 
  String time, 
  String appointmentId
) async {
  await OneSignalNotificationService.sendNotificationToUser(
    userId: doctorId,
    title: 'New Appointment Request',
    body: '$patientName has booked an appointment on $date at $time',
    data: {
      'appointmentId': appointmentId,
      'type': 'new_appointment',
      'patientName': patientName,
      'date': date,
      'time': time,
    },
  );
}

Future<void> sendNotificationToPatient(
  String patientId,
  String doctorName,
  String status,
  String date,
  String time,
  String appointmentId,
) async {
  final statusText = status == 'accepted' ? 'accepted' : 'rejected';
  
  await OneSignalNotificationService.sendNotificationToUser(
    userId: patientId,
    title: 'Appointment ${status == 'accepted' ? 'Accepted' : 'Rejected'}',
    body: 'Dr. $doctorName has $statusText your appointment for $date at $time',
    data: {
      'appointmentId': appointmentId,
      'type': 'appointment_status_update',
      'status': status,
      'doctorName': doctorName,
      'date': date,
      'time': time,
    },
  );
}
Future<void> sendChatNotification({
  required String recipientId,
  required String senderName,
  required String message,
  required String chatId,
}) async {
  // Don't send notification if the recipient is the current user
  if (recipientId == currentUser?.uid) return;
  
  try {
    // First try users collection
    DocumentSnapshot userDoc = await _firestore
        .collection('users')
        .doc(recipientId)
        .get();
    
    String? playerId;
    
    if (userDoc.exists) {
      playerId = userDoc.data() is Map ? (userDoc.data() as Map)['oneSignalPlayerId'] : null;
    }
    
    // If not found in users, try doctors collection
    if (playerId == null || playerId.isEmpty) {
      userDoc = await _firestore
          .collection('doctors')
          .doc(recipientId)
          .get();
      
      if (userDoc.exists) {
        playerId = userDoc.data() is Map ? (userDoc.data() as Map)['oneSignalPlayerId'] : null;
      }
    }
    
    if (playerId == null || playerId.isEmpty) {
      print('Recipient has no OneSignal Player ID');
      return;
    }
    
    await OneSignalNotificationService.sendNotificationToUser(
      userId: recipientId,
      title: senderName,
      body: message,
      data: {
        'chatId': chatId,
        'senderId': currentUser?.uid ?? '',
        'senderName': senderName,
        'type': 'chat_message',
      },
    );
  } catch (e) {
    print('Error sending chat notification: $e');
  }
}

// Get user details for notification
Future<Map<String, dynamic>?> getUserDetails(String userId) async {
  try {
    final userDoc = await _firestore
        .collection('users')
        .doc(userId)
        .get();
    
    return userDoc.data();
  } catch (e) {
    print('Error getting user details: $e');
    return null;
  }
}

// Doctor Approval Methods

/// Update doctor approval status for classification results
Future<void> updateClassificationApproval(String audioUrl, bool approved) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  // Find the classification result document
  final querySnapshot = await _firestore
      .collection('results_classification')
      .where('recording_url', isEqualTo: audioUrl)
      .where('user_id', isEqualTo: user.uid)
      .limit(1)
      .get();
  
  if (querySnapshot.docs.isNotEmpty) {
    await querySnapshot.docs.first.reference.update({
      'doctor_approved': approved,
      'approved_at': approved ? FieldValue.serverTimestamp() : null,
    });
  }
}

/// Get doctor approval status for classification results
Future<bool> getClassificationApprovalStatus(String audioUrl) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  final querySnapshot = await _firestore
      .collection('results_classification')
      .where('recording_url', isEqualTo: audioUrl)
      .where('user_id', isEqualTo: user.uid)
      .limit(1)
      .get();
  
  if (querySnapshot.docs.isNotEmpty) {
    final data = querySnapshot.docs.first.data();
    return data['doctor_approved'] ?? false;
  }
  return false;
}

/// Update doctor approval status for ECG results
Future<void> updateEcgApproval(String ecgFileUrl, bool approved) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  // Find the ECG result document
  final querySnapshot = await _firestore
      .collection('ecg_analysis_results')
      .where('ecg_file', isEqualTo: ecgFileUrl)
      .where('user_id', isEqualTo: user.uid)
      .limit(1)
      .get();
  
  if (querySnapshot.docs.isNotEmpty) {
    await querySnapshot.docs.first.reference.update({
      'doctor_approved': approved,
      'approved_at': approved ? FieldValue.serverTimestamp() : null,
    });
  }
}

/// Get doctor approval status for ECG results
Future<bool> getEcgApprovalStatus(String ecgFileUrl) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  final querySnapshot = await _firestore
      .collection('ecg_analysis_results')
      .where('ecg_file', isEqualTo: ecgFileUrl)
      .where('user_id', isEqualTo: user.uid)
      .limit(1)
      .get();
  
  if (querySnapshot.docs.isNotEmpty) {
    final data = querySnapshot.docs.first.data();
    return data['doctor_approved'] ?? false;
  }
  return false;
}

/// Update doctor approval status for murmur results
Future<void> updateMurmurApproval(Map<String, String> valveAudioPaths, bool approved) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  // Find the murmur result document by matching valve recordings
  final querySnapshot = await _firestore
      .collection('murmur_characteristics_results')
      .where('user_id', isEqualTo: user.uid)
      .get();
  
  for (final doc in querySnapshot.docs) {
    final data = doc.data();
    if (data['valve_recordings'] is Map) {
      final storedPaths = Map<String, String>.from(data['valve_recordings']);
      if (_mapsAreEqual(storedPaths, valveAudioPaths)) {
        await doc.reference.update({
          'doctor_approved': approved,
          'approved_at': approved ? FieldValue.serverTimestamp() : null,
        });
        return;
      }
    }
  }
}

/// Get doctor approval status for murmur results
Future<bool> getMurmurApprovalStatus(Map<String, String> valveAudioPaths) async {
  final user = currentUser;
  if (user == null) throw Exception("User not authenticated.");
  
  final querySnapshot = await _firestore
      .collection('murmur_characteristics_results')
      .where('user_id', isEqualTo: user.uid)
      .get();
  
  for (final doc in querySnapshot.docs) {
    final data = doc.data();
    if (data['valve_recordings'] is Map) {
      final storedPaths = Map<String, String>.from(data['valve_recordings']);
      if (_mapsAreEqual(storedPaths, valveAudioPaths)) {
        return data['doctor_approved'] ?? false;
      }
    }
  }
  return false;
}

/// Helper method to compare two maps for equality
bool _mapsAreEqual(Map<String, String> map1, Map<String, String> map2) {
  if (map1.length != map2.length) return false;
  
  for (final key in map1.keys) {
    if (!map2.containsKey(key) || map1[key] != map2[key]) {
      return false;
    }
  }
  return true;
}
}