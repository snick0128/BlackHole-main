
class LyricLine {
  final Duration time;
  final String text;

  LyricLine({required this.time, required this.text});
}

class LyricParser {
  static List<LyricLine> parse(String lyrics) {
    if (lyrics.isEmpty) return [];
    
    final List<LyricLine> lines = [];
    final RegExp regExp = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\](.*)');
    
    for (final String line in lyrics.split('\n')) {
      final Match? match = regExp.firstMatch(line);
      if (match != null) {
        final int minutes = int.parse(match.group(1)!);
        final double seconds = double.parse(match.group(2)!);
        final Duration time = Duration(minutes: minutes, milliseconds: (seconds * 1000).toInt());
        final String text = match.group(3)!.trim();
        lines.add(LyricLine(time: time, text: text));
      } else if (line.trim().isNotEmpty && !line.startsWith('[')) {
        // If it's just plain text without timestamps, we can't sync it properly
        // but let's keep it as a fallback if needed.
        // For now, we only return synced lines for the synced view.
      }
    }
    return lines;
  }
}
