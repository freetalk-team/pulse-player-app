
enum DownloadType { track, album, playlist }
enum DownloadStatus { pending, downloading, completed, failed }

class DownloadKey {
  final DownloadType type;
  final int id; // Changed to String to accommodate all ID formats, use int if preferred

  const DownloadKey({required this.type, required this.id});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadKey &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          id == other.id;

  @override
  int get hashCode => Object.hash(type, id);
}

class DownloadTask {
  final DownloadKey key; // Composite key tracking
  final String title;
  final DownloadStatus status;
  final int totalTracks;
  final int downloadedTracks;
	final int? id;
  final String? errorMessage;

  const DownloadTask({
    required this.key,
    required this.title,
    this.status = DownloadStatus.pending,
    this.totalTracks = 1,
    this.downloadedTracks = 0,
		this.id,
    this.errorMessage,
  });

  double get progress => totalTracks > 0 ? downloadedTracks / totalTracks : 0.0;

  DownloadTask copyWith({
    DownloadStatus? status,
    int? downloadedTracks,
    String? errorMessage,
		int? id,
  }) {
    return DownloadTask(
      key: key,
      title: title,
      status: status ?? this.status,
      totalTracks: totalTracks,
      downloadedTracks: downloadedTracks ?? this.downloadedTracks,
      errorMessage: errorMessage ?? this.errorMessage,
			id: id ?? this.id,
    );
  }
}
