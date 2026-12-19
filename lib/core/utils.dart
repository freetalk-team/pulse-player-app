
Future<void> sleep(int ms) async {
  await Future.delayed(Duration(milliseconds: ms));
}

bool isUrl(String path) {
  final uri = Uri.tryParse(path);
  return uri != null &&
      uri.hasScheme &&
      (uri.scheme == 'http' || uri.scheme == 'https');
}

String formatDuration(int seconds) {
	if (seconds <= 0) return "--:--";
	final int minutes = seconds ~/ 60;
	final int remainingSeconds = seconds % 60;
	return "$minutes:${remainingSeconds.toString().padLeft(2, '0')}";
}

String formatDurationLong(int seconds) {
  if (seconds <= 60) return '${seconds}s';

  final duration = Duration(seconds: seconds);
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);

  if (hours > 0) {
    return '${hours}h ${minutes}m';
  }
  
  return '${minutes}m';
}

String titleCase(String text) {
	return text
			.split(' ')
			.map((word) {
				if (word.isEmpty) return word;

				return word[0].toUpperCase() +
						word.substring(1).toLowerCase();
			})
			.join(' ');
}