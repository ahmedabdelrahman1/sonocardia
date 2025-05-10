import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class ApiService {
  final String _flaskApiUrl = 'http://192.168.1.4:5000/classify';
  final String _murmurApiUrl = 'http://192.168.1.4:5000/predict_murmur_characteristics';
  final String _ecgApiUrl = 'http://192.168.1.4:5000/analyze_ecg';
  
  /// Classifies the audio file at the given URL
  Future<Map<String, dynamic>?> classifyAudio(String audioUrl) async {
    try {
      // Create multipart request
      final request = http.MultipartRequest('POST', Uri.parse(_flaskApiUrl));
      
      // Get audio data from URL
      final response = await http.get(Uri.parse(audioUrl));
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

      // Add headers
      request.headers.addAll({
        'Content-Type': 'multipart/form-data',
      });

      // Send request and get response
      final streamedResponse = await request.send();
      final responseData = await http.Response.fromStream(streamedResponse);
      
      if (responseData.statusCode == 200) {
        return jsonDecode(responseData.body);
      } else {
        throw Exception('Failed to classify: ${responseData.statusCode} - ${responseData.body}');
      }
    } catch (e) {
      print('Classification error: $e');
      return null;
    }
  }
  
  /// Analyzes murmur characteristics from audio files for different valve locations
  Future<Map<String, dynamic>?> analyzeMurmur(Map<String, String> valveAudioPaths) async {
    try {
      // Check if all required valves are present
      if (!valveAudioPaths.containsKey('AV') || !valveAudioPaths.containsKey('PV') ||
          !valveAudioPaths.containsKey('TV') || !valveAudioPaths.containsKey('MV')) {
        throw Exception('Missing valve recordings');
      }
      
      // Create multipart request for the murmur characteristics endpoint
      final request = http.MultipartRequest('POST', Uri.parse(_murmurApiUrl));
      
      // Add each valve recording to the request
      for (final entry in valveAudioPaths.entries) {
        final valve = entry.key;
        final audioUrl = entry.value;
        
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
      
      // Optionally add original locations if needed
      request.fields['original_locations'] = 'AV+PV+TV+MV'; // Default comprehensive

      // Send request and get response
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to analyze murmur: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Murmur analysis error: $e');
      return null;
    }
  }
  
  /// Parses column names from an ECG CSV file
  Future<List<String>?> parseEcgColumnNames(String fileUrl) async {
    try {
      final response = await http.get(Uri.parse(fileUrl));
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch ECG file');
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
  
  /// Finds a V-lead column in the given column names list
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
  
  /// Analyzes an ECG file for arrhythmias and other cardiac conditions
  Future<Map<String, dynamic>?> analyzeEcg(String ecgFileUrl) async {
    try {
      // Get the ECG data file
      final response = await http.get(Uri.parse(ecgFileUrl));
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch ECG file from URL');
      }
      
      // Parse column names first to determine leads
      final columns = await parseEcgColumnNames(ecgFileUrl);
      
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
      
      request.fields['num_predictions'] = '50';
      request.fields['auto_detect_leads'] = 'true'; // Tell server to try auto-detection

      // Send request and process response
      final streamedResponse = await request.send();
      final ecgResponse = await http.Response.fromStream(streamedResponse);
      
      if (ecgResponse.statusCode == 200) {
        return jsonDecode(ecgResponse.body);
      } else {
        throw Exception('Failed to analyze ECG: ${ecgResponse.statusCode} - ${ecgResponse.body}');
      }
    } catch (e) {
      print('ECG analysis error: $e');
      return null;
    }
  }
  
  /// Downloads a file from a URL to a temporary file
  Future<File?> downloadFileToTemp(String url, String filename) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw Exception('Failed to download file from URL');
      }
      
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$filename');
      
      await file.writeAsBytes(response.bodyBytes);
      return file;
    } catch (e) {
      print('Error downloading file: $e');
      return null;
    }
  }
  
  /// Perform a simple health check to see if the API server is running
  Future<bool> isServerRunning() async {
    try {
      final response = await http.get(
        Uri.parse('http://192.168.1.4:5000/health'),
        headers: {'Connection': 'keep-alive'},
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      print('Server health check failed: $e');
      return false;
    }
  }
}