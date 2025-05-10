import 'package:flutter/material.dart';
import '../../controller/recording_controller.dart';

class AudioPlayerWidget extends StatefulWidget {
  final String audioPath;
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final Function() onPlayPause;
  final Function(Duration) onSeek;

  const AudioPlayerWidget({
    Key? key,
    required this.audioPath,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onSeek,
  }) : super(key: key);

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Text(_formatDuration(widget.position)),
              Expanded(
                child: Slider(
                  value: widget.position.inSeconds.toDouble(),
                  max: widget.duration.inSeconds.toDouble(),
                  onChanged: (value) {
                    final newPosition = Duration(seconds: value.toInt());
                    widget.onSeek(newPosition);
                  },
                ),
              ),
              Text(_formatDuration(widget.duration)),
            ],
          ),
          // Play/Pause Button
          IconButton(
            onPressed: widget.onPlayPause,
            icon: Icon(
              widget.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
              size: 48,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
}