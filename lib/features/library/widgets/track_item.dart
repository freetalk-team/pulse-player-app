import 'package:flutter/material.dart';

import '../../../core/utils.dart';
import '../../../core/network/download_manager.dart';
import '../../../core/network/download_state.dart';

import '../../../shared/models/track.dart';
import '../../../shared/widgets/image.dart';



class TrackItem extends StatelessWidget {

	final Track track;
	final VoidCallback? onTap;
	final VoidCallback? onLongPress;

	const TrackItem({
		super.key,
		required this.track,
		this.onTap,
		this.onLongPress,
	});


	@override
	Widget build(BuildContext context) {

		// 1. INJECT VALUE LISTENABLE TO RENDER DOWNLOAD STATUS OVERLAYS LIVE
		// final Widget leadingWidget = ValueListenableBuilder<Map<int, DownloadState>>(
		// 	valueListenable: DownloadNotifier.instance,
		// 	builder: (context, downloadStates, child) {
		// 		final state = downloadStates[track.id];

		// 		return Stack(
		// 			children: [
		// 				ClipRRect(
		// 					borderRadius: BorderRadius.circular(4),
		// 					child: image, // Core thumbnail base artwork layer
		// 				),
						
		// 				// Overlay Condition 1: Track is actively downloading in the background
		// 				if (state?.status == DownloadStatus.downloading)
		// 					Container(
		// 						width: 40,
		// 						height: 40,
		// 						decoration: BoxDecoration(
		// 							color: Colors.black54, // Dim background to make progress legible
		// 							borderRadius: BorderRadius.circular(4),
		// 						),
		// 						child: Center(
		// 							child: SizedBox(
		// 								width: 20,
		// 								height: 20,
		// 								child: CircularProgressIndicator(
		// 									value: state!.progress, // Accurate real-time loading circle arc
		// 									strokeWidth: 2,
		// 									color: Colors.blueAccent,
		// 								),
		// 							),
		// 						),
		// 					),

		// 				// Overlay Condition 2: Track is fully saved locally to private application sandbox
		// 				if (state?.status == DownloadStatus.downloaded && isRemote)
		// 					Positioned(
		// 						bottom: 0,
		// 						right: 0,
		// 						child: Container(
		// 							decoration: const BoxDecoration(
		// 								color: Colors.black87,
		// 								shape: BoxShape.circle,
		// 							),
		// 							padding: const EdgeInsets.all(1.0),
		// 							child: const Icon(
		// 								Icons.offline_pin_rounded, 
		// 								color: Colors.greenAccent, 
		// 								size: 12,
		// 							),
		// 						),
		// 					),
		// 			],
		// 		);
		// 	},
		// );

		// return Material(
		//   color: Colors.transparent,
		//   child: ListTile(
		//     dense: true,
		//     leading: leadingWidget, // Injected adaptive thumbnail framework
		//     title: Text(track.title, style: const TextStyle(color: Colors.white)),
		//     subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
		//     onTap: () => PlayerNotifier.instance.handleTrackTap(track, baseUrl),
		//   ),
		// );

		final int trackDuration = track.duration;
		final String trackGenre = track.genre;
		final int trackRating = (track.rating / 10).floor();

		return Material(
			color: Colors.transparent,
			child: ListTile(
				dense: true,
				// leading: leadingWidget,
				leading: ClipRRect(
					borderRadius: BorderRadius.circular(4),
					child: loadThumb(track.thumbPath, size: 40, containerColor: const Color(0xFF1A1A1A), iconColor: Colors.blueAccent, iconSize: 20), // Core thumbnail base artwork layer
				),
				title: Text(track.title, style: const TextStyle(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
				//subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
				// MULTI-ROW SUBTITLE CONTAINER FORMATTING GENRE + STATS
				subtitle: Padding(
					padding: const EdgeInsets.only(top: 4.0),
					child: Column(
						crossAxisAlignment: CrossAxisAlignment.start,
						children: [
              Row(
                children: [
                  // Wrap the artist name in Flexible to let it contract if space is limited
                  Flexible(
                    child: Text(
                      track.artist, 
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (trackGenre.isNotEmpty) ...[
                    const Text('  •  ', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    // Wrap the genre text in Flexible to prevent it from clipping the edge
                    Flexible(
                      child: Text(
                        trackGenre, 
                        style: const TextStyle(color: Colors.blueGrey, fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ]
                ],
              ),

							const SizedBox(height: 2),
							// Rating Star Display Row indicator metrics blocks
							Row(
								children: List.generate(5, (starIdx) {
									// Caps display at max 5 stars
									final bool isLit = starIdx < (trackRating ~/ 5).clamp(0, 5) || starIdx < trackRating;
									return Icon(
										Icons.star_rounded,
										color: isLit ? Colors.amber : Colors.grey.withOpacity(0.2),
										size: 12,
									);
								}),
							),
						],
					),
				),
				
				// TRAILING ASSIGNMENT SHOWING TIME RUNTIMES
				trailing: ValueListenableBuilder<Map<DownloadKey, DownloadTask>>(
					valueListenable: DownloadManager.instance,
					builder: (context, downloadStates, _) {
						final key = DownloadKey(type: DownloadType.track, id: track.id);
						final state = downloadStates[key];

						if (state?.status == DownloadStatus.downloading) {
							return SizedBox(
								width: 24,
								height: 24,
								child: CircularProgressIndicator(
									value: state!.progress, // Shows an accurate filling progress ring
									strokeWidth: 2,
									color: Colors.blueAccent,
								),
							);
						} else if (state?.status == DownloadStatus.completed) {
							return const Icon(Icons.check_circle_rounded, color: Colors.green, size: 22);
						} else if (state?.status == DownloadStatus.failed) {
							return const Icon(Icons.cancel, color: Colors.redAccent, size: 22);
						} else {
							return Text(
								formatDuration(trackDuration),
								style: const TextStyle(color: Colors.grey, fontSize: 12, fontFamily: 'monospace'),
							);
						}
					},
				),
				
				onTap: onTap,
				onLongPress: onLongPress,
			),
		);
	}
}
