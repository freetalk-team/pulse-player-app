import 'dart:io';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';

import '../utils.dart';
import '../storage.dart';
import '../database/local_database.dart';

import '../../shared/models/track.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';

import 'download_state.dart';

class CompletedTrack {
  final Track track;
  final int id;

  const CompletedTrack({
    required this.track,
    required this.id
  });

  DownloadTask task() {
    return DownloadTask(
      key: DownloadKey(type: DownloadType.track, id: track.id),
      title: track.title,
      status: DownloadStatus.completed,
      downloadedTracks: 1,
      id: id
    );
  }
}

class DownloadManager extends ValueNotifier<Map<DownloadKey, DownloadTask>> {
  DownloadManager._() : super({});
  static final DownloadManager instance = DownloadManager._();

	final Dio _dio = Dio(
    //  BaseOptions(
    //   connectTimeout: const Duration(seconds: 5),
    //   receiveTimeout: const Duration(seconds: 10),
    //   sendTimeout: const Duration(seconds: 10),
    // ),
  );

  Timer? _cleanupDebounceTimer;
  // Keeps items on screen for 15 seconds after download activity stops completely
  static const Duration _cleanupDelayDuration = Duration(seconds: 15);

  // Clean up timers if the singleton wrapper is ever terminated (useful for hot-reloads/testing)
  void disposeTimers() {
    _cleanupDebounceTimer?.cancel();
  }

  // --- TRACK PROCESSING ---
  Future<void> downloadTrack(Track track) async {
    final key = DownloadKey(type: DownloadType.track, id: track.id);
    if (value.containsKey(key)) return;

    final task = DownloadTask(key: key, title: track.title);
    _updateTask(task.copyWith(status: DownloadStatus.downloading));

    try {
      final int id = await _executeTrackFileDownload(track);

      _updateTask(task.copyWith(
        status: DownloadStatus.completed, 
        downloadedTracks: 1,
        id: id
      ));
    } catch (e) {
      debugPrint('Download error: ${e.toString()}');

      _updateTask(task.copyWith(status: DownloadStatus.failed, errorMessage: e.toString()));
    }
  }

  Future<void> downloadCollection(List<Track> tracks) async {
    for (final track in tracks) {
      await downloadTrack(track);
    }
  }

  // --- ALBUM BATCH PROCESSING ---
  Future<void> downloadAlbum(Album album, List<Track> tracks) async {
    final key = DownloadKey(type: DownloadType.album, id: album.id);
    if (value.containsKey(key) || tracks.isEmpty) return;

    final task = DownloadTask(key: key, title: album.name, totalTracks: tracks.length);
    _updateTask(task.copyWith(status: DownloadStatus.downloading));

    try {

      String? localThumb;
      if (album.coverPath != null && album.coverPath!.isNotEmpty) {
        localThumb = await downloadThumb(album.coverPath!);
      }

      final id = await Database.instance.insert(album, overwrites: { 'coverPath': localThumb });

      int completedCount = 0;
      for (final track in tracks) {
        final int trackId = await _executeTrackFileDownload(track, albumId: id);
        completedCount++;

        _updateTask(task.copyWith(
          status: DownloadStatus.downloading, 
          downloadedTracks: completedCount,
          id: id,
        ), completedTrack: CompletedTrack(track: track, id: trackId));
      }

      _updateTask(task.copyWith(
        status: DownloadStatus.completed, 
        downloadedTracks: completedCount,
        id: id,
      ));

    } catch (e) {
      debugPrint('Download error: ${e.toString()}');

      _updateTask(task.copyWith(status: DownloadStatus.failed));
    }

  }

  // --- PLAYLIST BATCH PROCESSING ---
  Future<void> downloadPlaylist(Playlist playlist, List<Track> tracks) async {
    final key = DownloadKey(type: DownloadType.playlist, id: playlist.id);
    if (value.containsKey(key) || tracks.isEmpty) return;

    final task = DownloadTask(key: key, title: playlist.name, totalTracks: tracks.length);
    _updateTask(task.copyWith(status: DownloadStatus.downloading));

    try {

      final id = await Database.instance.insert(playlist);

      int completedCount = 0;
      for (final track in tracks) {
          final int trackId = await _executeTrackFileDownload(track, playlistId: id);
          completedCount++;



          _updateTask(task.copyWith(
            status: DownloadStatus.downloading, 
            downloadedTracks: completedCount,
            id: id
          ), completedTrack: CompletedTrack(track: track, id: trackId));
      }

      _updateTask(task.copyWith(
        status: DownloadStatus.completed, 
        downloadedTracks: completedCount,
        id: id,
      ));

    } catch (e) {
      debugPrint('Download error: ${e.toString()}');
      
      _updateTask(task.copyWith(status: DownloadStatus.failed));
    }
  }

  Future<String?> downloadThumb(String thumbUrl, { String? filename }) async {

    try {
      final String thumbPath = Uri.parse(thumbUrl).path;
      
      String thumbFilename = p.basename(thumbPath);

      if (filename != null) {
        final ext = p.extension(thumbFilename);

        if (ext.isEmpty) return null;

        thumbFilename = '$filename$ext';
      }
      
      final String localThumbPath = p.join(Storage.instance.thumbDir, thumbFilename);

      if (!File(localThumbPath).existsSync()) {
        debugPrint('[DOWNLOAD] thumb: $thumbUrl => $thumbFilename');

        await _dio.download(thumbUrl, localThumbPath, options: Options(
          receiveTimeout: const Duration(seconds: 5),
        ));
      }

      return thumbFilename;
    } 
    catch (e) {
        debugPrint('Failed to download thumb: ${e.toString()}');
    }

    return null;
  } 

  // --- MAP UPDATER ---
  void _updateTask(DownloadTask updatedTask, { CompletedTrack? completedTrack }) {
    final currentMap = Map<DownloadKey, DownloadTask>.from(value);
    currentMap[updatedTask.key] = updatedTask;

    if (completedTrack != null) {
      final DownloadTask task = completedTrack.task();
      currentMap[task.key] = task;
    }

    value = currentMap;

    // Trigger the automated cleanup cycle reset every time any task updates its status/progress
    _scheduleAutomaticHistoryCleanup();
  }

  void _scheduleAutomaticHistoryCleanup() {
    // Cancel the existing pending countdown if a new download tick arrives
    _cleanupDebounceTimer?.cancel();

    // Start a fresh countdown from the moment of the last network state update
    _cleanupDebounceTimer = Timer(_cleanupDelayDuration, () {
      _executeCleanupCycle();
    });
  }

  void _executeCleanupCycle() {
    final currentMap = Map<DownloadKey, DownloadTask>.from(value);
    bool stateWasModified = false;

    // Use removeWhere to strip completed and failed tasks out in a single run
    currentMap.removeWhere((key, task) {
      final isFinished = task.status == DownloadStatus.completed || 
                         task.status == DownloadStatus.failed;
                         
      if (isFinished) stateWasModified = true;
      return isFinished;
    });

    // Only notify listeners and trigger a redraw if records were actually cleaned up
    if (stateWasModified) {
      value = currentMap;
      debugPrint('Download History Auto-Cleanup executed: Inactive items removed safely.');
    }
  }

  Future<int> _executeTrackFileDownload(Track track, { int? albumId, int? playlistId }) async {
    //await Future.delayed(const Duration(milliseconds: 1000));

    final mediaDir = Storage.instance.mediaDir;

    final existing = await Database.instance.find(Track.model(), { 'hash': track.hash });
    if (existing != null) {

      debugPrint('Track exists: ${track.title}');

      Map<String, Object?> update = {};

      if ((existing.thumbPath == null || existing.thumbPath!.isEmpty) && 
          (track.thumbPath != null && track.thumbPath!.isNotEmpty)) {
        update['thumb_path'] =  await downloadThumb(track.thumbPath!);
      }

      if (existing.artist.isEmpty && track.artist.isNotEmpty) {
        update['artist'] = track.artist;
      }

      if (existing.genre.isEmpty && track.genre.isNotEmpty) {
        update['genre'] = track.genre;
      }

      if (albumId != null) {
        update['album_id'] = albumId;
      }

      if (update.isNotEmpty) {
        await Database.instance.update(Track.tableName, existing.id, update);
      }

      if (playlistId != null) {
        await Database.instance.linkTrackToPlaylist(playlistId, existing.id);
      }

      return existing.id;
    }

    String filename = '${track.title[0].toUpperCase() + track.title.substring(1).toLowerCase()}.${track.mime}';

    if (track.artist.isNotEmpty) {
      filename = '${titleCase(track.artist)} - $filename';
    }

    final String localFilePath = p.join(mediaDir, filename);

    if (!File(localFilePath).existsSync()) {

      // 2. Download Core Binary Stream with active percentage calculation hooks
      await _dio.download(
        track.path, 
        localFilePath,
        // onReceiveProgress: (received, total) {
        // 	if (total != -1) {
        // 		final double liveProgress = received / total;
        // 		final progressMap = Map<int, DownloadState>.from(value);
        // 		progressMap[track.id] = DownloadState(status: DownloadStatus.downloading, progress: liveProgress);
        // 		value = progressMap; // Triggers UI rebuilds across the app
        // 	}
        // },
      );

    }

    // 3. Download Thumbnail Asset if it exists
    String? thumbFilename;
    if (track.thumbPath != null && track.thumbPath!.isNotEmpty) {
      thumbFilename = await downloadThumb(track.thumbPath!);
    }

    // 4. Save metadata profiles directly into SQLite
    return await Database.instance.insertTrack(
      track, 
      filename, 
      thumbFilename,
      replace: false,
      albumId: albumId,
      playlistId: playlistId
    );
  }

  
}
