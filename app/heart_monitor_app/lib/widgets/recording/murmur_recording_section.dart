import 'package:flutter/material.dart';

class MurmurSectionWidget2 extends StatelessWidget {
  final Map<String, String?> valveAudioPaths;
  final Map<String, dynamic>? murmurCharacteristicsResults;
  final bool isLoading;
  final bool isAnalyzing;
  final bool isRecording;
  final String? currentValve;
  final bool isPlaying;
  final String? recordingValve;
  final Function(String) onStartRecordingValve;
  final Function() onStopRecording;
  final Function(String) onUploadValve;
  final Function(String) onPlayValve;
  final Function() onAnalyzeMurmur;
  final Function(Map<String, dynamic>) onViewResults;
  
  const MurmurSectionWidget2({
    Key? key,
    required this.valveAudioPaths,
    this.murmurCharacteristicsResults,
    required this.isLoading,
    required this.isAnalyzing,
    required this.isRecording,
    required this.currentValve,
    required this.isPlaying,
    this.recordingValve,
    required this.onStartRecordingValve,
    required this.onStopRecording,
    required this.onUploadValve,
    required this.onPlayValve,
    required this.onAnalyzeMurmur,
    required this.onViewResults,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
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
            'For detailed murmur analysis, please record or upload recordings for all four heart valve positions (AV, PV, TV, MV).',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          
          // Valve recording/upload buttons in a grid
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 1.8,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              for (final valve in ['AV', 'PV', 'TV', 'MV'])
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: recordingValve == valve ? Colors.red : Colors.transparent,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      // Record Button
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isLoading ? null : (
                            recordingValve == valve 
                              ? onStopRecording 
                              : () => onStartRecordingValve(valve)
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: recordingValve == valve 
                              ? Colors.red 
                              : (valveAudioPaths[valve] != null ? Colors.green : Colors.orange),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                recordingValve == valve 
                                  ? Icons.stop 
                                  : Icons.mic,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                valve,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                recordingValve == valve 
                                  ? 'Stop' 
                                  : (valveAudioPaths[valve] != null ? 'Re-record' : 'Record'),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Upload Button
                      SizedBox(
                        height: 30,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isLoading || isRecording ? null : () => onUploadValve(valve),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.upload_file, color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                'Upload',
                                style: const TextStyle(fontSize: 10, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          
          // Recording status indicator
          if (isRecording && recordingValve != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                border: Border.all(color: Colors.red),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.fiber_manual_record, color: Colors.red, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Recording $recordingValve valve position...',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
          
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
                            onPressed: isRecording ? null : () => onPlayValve(entry.key),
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
            onPressed: valveAudioPaths.values.every((path) => path != null) && !isAnalyzing && !isRecording
                      ? onAnalyzeMurmur 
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
                isAnalyzing 
                    ? const SizedBox(
                        width: 20, 
                        height: 20, 
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                      )
                    : const Icon(Icons.monitor_heart, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  isAnalyzing ? 'Analyzing...' : 'Analyze Murmur Characteristics',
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
                      onPressed: () => onViewResults(murmurCharacteristicsResults!),
                      child: const Text('View All Details'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}