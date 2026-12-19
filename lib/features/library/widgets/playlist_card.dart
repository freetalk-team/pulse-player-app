import 'package:flutter/material.dart';

import '../../../core/network/download_state.dart';

import '../../../shared/models/playlist.dart';

import 'badge.dart';
import 'playlist_cover_art.dart';

class PlaylistCard extends StatelessWidget {

	final Playlist playlist;
	final VoidCallback? onTap;
	final VoidCallback? onLongPress;
	final VoidCallback? onListTracks;

	const PlaylistCard({
		super.key,
		required this.playlist,
		this.onTap,
    this.onLongPress,
		this.onListTracks
	});

	@override
	Widget build(BuildContext context) {

		return InkWell(
			borderRadius: BorderRadius.circular(8),
			onTap: onTap,
      onLongPress: onLongPress,
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.start,
				children: [
					Expanded(
						child: Stack(
							children: [
								ClipRRect(
									borderRadius: BorderRadius.circular(8),
									child: Container(
										width: double.infinity,
										color: const Color(0xFF161616),
										child: PlaylistCoverArt(paths: playlist.coverPath),
									),
								),
                if (playlist.duration > 0)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: buildDuration(playlist.duration),
                  ),
								// EXPLICIT DETAIL BUTTON
								Positioned(
									top: 4,
									right: 4,
									child: CircleAvatar(
										radius: 14,
										backgroundColor: Colors.black54,
										child: IconButton(
											padding: EdgeInsets.zero,
											icon: const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.white),
											onPressed: onListTracks
										),
									),
								),

                Positioned(
                  bottom: 4,
                  right: 4,
                  child: buildCardDownloadIndicator(DownloadType.playlist, playlist.id),
                ),
							],
						),
					),
					const SizedBox(height: 6),
					Padding(
						padding: const EdgeInsets.symmetric(horizontal: 4.0),
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Text(playlist.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
								Text('${playlist.trackCount} Tracks', style: const TextStyle(color: Colors.grey, fontSize: 11)),
							],
						),
					),
				],
			),
		);

	}
}