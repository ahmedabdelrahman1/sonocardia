import 'package:flutter/material.dart';

class MurmurSectionWidget extends StatelessWidget {
  final Map<String, String?> valveAudioPaths;
  final Map<String, dynamic>? murmurCharacteristicsResults;
  final bool isLoading;
  final bool isAnalyzing;
  final String? currentValve;
  final bool isPlaying;
  final Function(String) onUploadValve;
  final Function(String) onPlayValve;
  final Function() onAnalyzeMurmur;
  final Function(Map<String, dynamic>) onViewResults;
  
  const MurmurSectionWidget({
    Key? key,
    required this.valveAudioPaths,
    this.murmurCharacteristicsResults,
    required this.isLoading,
    required this.isAnalyzing,
    required this.currentValve,
    required this.isPlaying,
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
                  onPressed: isLoading ? null : () => onUploadValve(valve),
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
                            onPressed: () => onPlayValve(entry.key),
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
            onPressed: valveAudioPaths.values.every((path) => path != null) && !isAnalyzing 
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