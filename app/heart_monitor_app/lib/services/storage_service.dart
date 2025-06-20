import 'package:firebase_storage/firebase_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'dart:typed_data';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final String _bucketName = 'audio-recordings';
  
  // Public getters for supabase and bucketName
  SupabaseClient get supabase => _supabase;
  String get bucketName => _bucketName;
  
  /// Upload a standard audio recording
  /// Returns the public URL of the uploaded file
  Future<String?> uploadAudio(String userId) async {
    // Pick audio file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );

    if (result == null) return null;

    try {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        if (result.files.single.path == null) return null;
        File file = File(result.files.single.path!);
        bytes = await file.readAsBytes();
        fileName = result.files.single.name;
      }

      if (bytes == null || fileName == null) {
        throw Exception("Failed to get file data");
      }

      // Create a unique filename with timestamp
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileType = fileName.split('.').last;
      final uniqueFileName = 'audio_${timestamp}.$fileType';
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      print('Successfully uploaded audio to Supabase at: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('Error in upload process: $e');
      return null;
    }
  }
  
  /// Upload a valve-specific audio recording
  /// Returns the public URL of the uploaded file
  Future<String?> uploadValveAudio(String userId, String valve) async {
    if (!['AV', 'PV', 'TV', 'MV'].contains(valve)) {
      throw ArgumentError('Invalid valve identifier. Must be one of: AV, PV, TV, MV');
    }
    
    // Pick audio file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );

    if (result == null) return null;

    try {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        if (result.files.single.path == null) return null;
        File file = File(result.files.single.path!);
        bytes = await file.readAsBytes();
        fileName = result.files.single.name;
      }

      if (bytes == null || fileName == null) {
        throw Exception("Failed to get file data");
      }

      // Create a unique filename with valve identifier
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileType = fileName.split('.').last;
      final uniqueFileName = 'audio_${valve}_${timestamp}.$fileType';
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      print('Successfully uploaded $valve recording to Supabase at: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('Error in valve audio upload process: $e');
      return null;
    }
  }
  
  /// Upload an ECG file (CSV format)
  /// Returns the public URL of the uploaded file
  Future<String?> uploadEcgFile(String userId) async {
    // Pick CSV file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
      allowMultiple: false,
    );

    if (result == null) return null;

    try {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        if (result.files.single.path == null) return null;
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
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      print('Successfully uploaded ECG to Supabase at: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('Error in ECG upload: $e');
      return null;
    }
  }
  
  /// Upload a file with a specific file type
  /// Returns the public URL of the uploaded file
  Future<String?> uploadFile(String userId, List<String> allowedExtensions, String filePrefix) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      allowMultiple: false,
    );

    if (result == null) return null;

    try {
      Uint8List? bytes;
      String? fileName;
      
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        if (result.files.single.path == null) return null;
        File file = File(result.files.single.path!);
        bytes = await file.readAsBytes();
        fileName = result.files.single.name;
      }

      if (bytes == null || fileName == null) {
        throw Exception("Failed to get file data");
      }

      // Extract file extension
      final fileExt = fileName.split('.').last;
      
      // Create a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${filePrefix}_${timestamp}.$fileExt';
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      return publicUrl;
    } catch (e) {
      print('Error in file upload: $e');
      return null;
    }
  }
  
  /// Upload binary data with a generated filename
  /// Useful when dealing with audio recorded directly in the app
  Future<String?> uploadBinaryData(String userId, Uint8List data, String fileExt, String prefix) async {
    try {
      if (data.isEmpty) {
        throw Exception("Empty data provided");
      }

      // Create a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${prefix}_${timestamp}.$fileExt';
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload binary data to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, data);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      return publicUrl;
    } catch (e) {
      print('Error in binary upload: $e');
      return null;
    }
  }
  
  /// Upload a file from a local path
  /// Useful for files generated by recording packages
  Future<String?> uploadLocalFile(String userId, String localPath, String prefix) async {
    try {
      final file = File(localPath);
      if (!await file.exists()) {
        throw Exception("File not found at path: $localPath");
      }
      
      final bytes = await file.readAsBytes();
      final fileName = localPath.split('/').last;
      final fileExt = fileName.split('.').last;
      
      // Create a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${prefix}_${timestamp}.$fileExt';
      final folderPath = userId;
      final filePath = '$folderPath/$uniqueFileName';
      
      // Upload file to Supabase
      await _supabase.storage
          .from(_bucketName)
          .uploadBinary(filePath, bytes);
      
      // Get public URL for the uploaded file
      final publicUrl = _supabase.storage
          .from(_bucketName)
          .getPublicUrl(filePath);
          
      return publicUrl;
    } catch (e) {
      print('Error in local file upload: $e');
      return null;
    }
  }
  
  /// Delete a file from Supabase storage
  Future<bool> deleteFile(String url) async {
    try {
      // Extract the file path from the URL
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments;
      
      // Find the bucket name and file path in the URL
      int bucketIndex = pathSegments.indexOf('object');
      if (bucketIndex == -1 || bucketIndex + 2 >= pathSegments.length) {
        throw Exception("Invalid Supabase URL format");
      }
      
      // The file path is everything after the bucket name
      final filePath = pathSegments.sublist(bucketIndex + 2).join('/');
      
      // Delete the file
      await _supabase.storage
          .from(_bucketName)
          .remove([filePath]);
      
      return true;
    } catch (e) {
      print('Error deleting file: $e');
      return false;
    }
  }
  
  /// Get a list of all files for a user
  Future<List<FileObject>> listUserFiles(String userId) async {
    try {
      final result = await _supabase.storage
          .from(_bucketName)
          .list(path: userId);
      
      return result;
    } catch (e) {
      print('Error listing files: $e');
      return [];
    }
  }
  
  /// Check if the storage service is available
  Future<bool> isStorageAvailable() async {
    try {
      // Try to list the root folder of the bucket
      await _supabase.storage
          .from(_bucketName)
          .list();
      
      return true;
    } catch (e) {
      print('Storage service check failed: $e');
      return false;
    }
  }
}