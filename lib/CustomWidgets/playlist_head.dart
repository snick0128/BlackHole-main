import 'package:flutter/material.dart';

class PlaylistHead extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final String? imageUrl;
  final int? songCount;
  final VoidCallback? onPlayTap;
  final VoidCallback? onShuffleTap;
  final List? songsList;
  final bool offline;
  final bool fromDownloads;
  
  const PlaylistHead({
    Key? key,
    this.title,
    this.subtitle,
    this.imageUrl,
    this.songCount,
    this.onPlayTap,
    this.onShuffleTap,
    this.songsList,
    this.offline = false,
    this.fromDownloads = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (imageUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                imageUrl!,
                height: 200,
                width: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 200,
                    width: 200,
                    color: Colors.grey[800],
                    child: const Icon(Icons.music_note, size: 80),
                  );
                },
              ),
            )
          else
            Container(
              height: 200,
              width: 200,
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.music_note, size: 80),
            ),
          const SizedBox(height: 16),
          Text(
            title ?? '',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[400],
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (songCount != null) ...[
            const SizedBox(height: 4),
            Text(
              '$songCount ${songCount == 1 ? 'song' : 'songs'}',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
          if (onPlayTap != null || onShuffleTap != null) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (onPlayTap != null)
                  ElevatedButton.icon(
                    onPressed: onPlayTap,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Play'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                if (onPlayTap != null && onShuffleTap != null)
                  const SizedBox(width: 16),
                if (onShuffleTap != null)
                  ElevatedButton.icon(
                    onPressed: onShuffleTap,
                    icon: const Icon(Icons.shuffle),
                    label: const Text('Shuffle'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[800],
                      foregroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
