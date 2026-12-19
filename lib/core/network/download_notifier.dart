import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';

import '../utils.dart';
import '../storage.dart';
import '../database/local_database.dart';

import '../../shared/models/track.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';

enum DownloadStatus { notDownloaded, downloading, downloaded }

class DownloadState {
	final DownloadStatus status;
	final double progress; // Value between 0.0 and 1.0

	DownloadState({
		required this.status, 
		required this.progress,
	});
}

class DownloadNotifier extends ValueNotifier<Map<int, DownloadState>> {
	static final DownloadNotifier instance = DownloadNotifier._internal();
	final Dio _dio = Dio();



	DownloadNotifier._internal() : super({});

	Future<void> init() async {

		try {

			//await syncDownloadedTrackIds();

		} catch (e) {
			debugPrint("Failed to init download notifier: $e");
		}

	}

	// Call on app startup to find already downloaded tracks
	Future<void> syncDownloadedTrackIds() async {
		final db = Database.instance.database;
		final List<Map<String, dynamic>> records = await db.query('tracks', columns: ['id']);
		
		final Map<int, DownloadState> initialStates = {};
		for (var row in records) {
			final id = row['id'] as int;
			initialStates[id] = DownloadState(status: DownloadStatus.downloaded, progress: 1.0);
		}
		value = initialStates;
	}

	// Download an entire Album collection explicitly
	Future<void> downloadFullAlbum(Album album, List<Track> tracks) async {

		final localCoverPath = album.coverPath != null && album.coverPath!.isNotEmpty
			? p.basename(album.coverPath!)
			: null;

		// 1. Insert Album record metadata into database first
		final int id = await Database.instance.insert(album, overwrites: {
      'coverPath': localCoverPath
    });

		// 2. Loop through and initiate download workers for each track item
		for (var track in tracks) {
			// Modify track object on the fly to tie it to this album relation id
			await downloadTrack(track, albumId: id);
		}
	}

	// Download an entire Playlist collection explicitly
	Future<void> downloadFullPlaylist(Playlist playlist, List<Track> tracks) async {
		// 1. Insert global playlist profile structure
		final int id = await Database.instance.insert(playlist);

		// 2. Process track items and link them in our junction mapping table
		for (var track in tracks) {
			await downloadTrack(track, replace: false, playlistId: id);
			//await LocalDatabaseHelper.instance.linkTrackToPlaylist(id, track.id);
		}
	}

	// Core single track explicit downloader
	Future<void> downloadTrack(Track track, { int ?albumId, bool replace = true, int ?playlistId }) async {
		// Prevent duplicate download workers
		if (value[track.id]?.status == DownloadStatus.downloading) return;

    final mediaDir = Storage.instance.mediaDir;

		try {

      final existing = await Database.instance.find(Track.model(), { 'hash': track.hash });
      if (existing != null) {

        debugPrint('Track exists: ${track.title}');

        Map<String, Object?> update = {};

        if ((existing.thumbPath == null || existing.thumbPath!.isEmpty) && 
            (track.thumbPath != null && track.thumbPath!.isNotEmpty)) {
          update['thumb_path'] =  await _downloadThumb(track);
        }

        if (existing.artist.isEmpty && track.artist.isNotEmpty) {
          update['artist'] = track.artist;
        }

        if (existing.genre.isEmpty && track.genre.isNotEmpty) {
          update['genre'] = track.genre;
        }

        if (update.isNotEmpty) {
          await Database.instance.update(Track.tableName, existing.id, update);
        }

        return;
      }


      debugPrint('Downloading track: ${track.title}');

      // 1. Mark as downloading
      final updatedMap = Map<int, DownloadState>.from(value);
      updatedMap[track.id] = DownloadState(status: DownloadStatus.downloading, progress: 0.0);
      value = updatedMap;


			// final Directory appDir = await getApplicationDocumentsDirectory();
			// final Directory mediaDir = Directory(p.join(appDir.path, 'offline_media'));
			// if (!await mediaDir.exists()) await mediaDir.create(recursive: true);

			String filename = '${track.title[0].toUpperCase() + track.title.substring(1).toLowerCase()}.${track.mime}';

			if (track.artist.isNotEmpty) {
				filename = '${titleCase(track.artist)} - $filename';
			}

      // final uri = Uri.parse('http://192.168.8.3:4321/media/123');
      // print(uri.path); // /media/123

			final String localFilePath = p.join(mediaDir, filename);

			if (!File(localFilePath).existsSync()) {

				// 2. Download Core Binary Stream with active percentage calculation hooks
				await _dio.download(
					track.path, 
					localFilePath,
					onReceiveProgress: (received, total) {
						if (total != -1) {
							final double liveProgress = received / total;
							final progressMap = Map<int, DownloadState>.from(value);
							progressMap[track.id] = DownloadState(status: DownloadStatus.downloading, progress: liveProgress);
							value = progressMap; // Triggers UI rebuilds across the app
						}
					},
				);

			}

			// 3. Download Thumbnail Asset if it exists
			String? thumbFilename = await _downloadThumb(track);

			// 4. Save metadata profiles directly into SQLite
			await Database.instance.insertTrack(
				track, 
				filename, 
				thumbFilename,
				replace: false,
				albumId: albumId,
				playlistId: playlistId
			);

			// 5. Finalize status as downloaded
			final successMap = Map<int, DownloadState>.from(value);
			successMap[track.id] = DownloadState(status: DownloadStatus.downloaded, progress: 1.0);
			value = successMap;
		} catch (e) {
			debugPrint("Failed download process: $e");
			final errorMap = Map<int, DownloadState>.from(value);
			errorMap.remove(track.id); // Reverts back to notDownloaded state
			value = errorMap;
		}
	}

	// Batch downloader utility for entire collections (Albums/Playlists)
	Future<void> downloadCollection(List<Track> tracks) async {
		for (var track in tracks) {
			// Fires downloads in a non-blocking sequence loop
			downloadTrack(track);
		}
	}

	Future<void> deleteDownloadedTrack(Track track) async {
		try {
			// 1. Fetch file locations from SQLite database records
			final db = Database.instance.database;
			final List<Map<String, dynamic>> records = await db.query(
				'tracks',
				columns: ['path', 'thumb_path'],
				where: 'id = ?',
				whereArgs: [track.id],
			);

			if (records.isNotEmpty) {
				final String? localFilePath = records.first['path'] as String?;
				final String? localThumbPath = records.first['thumb_path'] as String?;

				// 2. Safely purge raw physical audio/video tracks binary source files from device disk
				if (localFilePath != null && localFilePath.isNotEmpty) {
					final file = File(localFilePath);
					if (await file.exists()) await file.delete();
				}

				// 3. Purge accompanying picture thumbnail files if present
				if (localThumbPath != null && localThumbPath.isNotEmpty) {
					final thumbFile = File(localThumbPath);
					if (await thumbFile.exists()) await thumbFile.delete();
				}
			}

			// 4. Remove metadata indices records from SQLite
			await Database.instance.delete(track);

			// 5. Update global app states so checkmark overlay indicators clear instantly
			final updatedMap = Map<int, DownloadState>.from(value);
			updatedMap.remove(track.id); // Drops it back to NotDownloaded status layout
			value = updatedMap;
			
			debugPrint("Purged file storage and unindexed track id: ${track.id}");
		} catch (e) {
			debugPrint("Failed tracking deletion error: $e");
		}
	}

  Future<void> deleteAlbum(Album album) async {
    try {
      await Database.instance.delete(album);
		} catch (e) {
			debugPrint("Failed to delete album: $e");
		}
  }

  Future<void> deletePlaylist(Playlist playlist) async {
    try {
      await Database.instance.delete(playlist);
		} catch (e) {
			debugPrint("Failed to delete playlist: $e");
		}
  }

  Future<String?> _downloadThumb(Track track) async {

    final thumbDir = Storage.instance.thumbDir;

    String? localThumbPath;
    String? thumbFilename;
    if (track.thumbPath != null && track.thumbPath!.isNotEmpty) {
      thumbFilename = p.basename(track.thumbPath!);
      //final String thumbExtension = p.extension(track.thumbPath!).isEmpty ? '.jpg' : p.extension(track.thumbPath!);
      localThumbPath = p.join(thumbDir, thumbFilename);

      if (!File(localThumbPath).existsSync()) {
        await _dio.download(track.thumbPath!, localThumbPath);
      }
    }

    return thumbFilename;
  }
}

