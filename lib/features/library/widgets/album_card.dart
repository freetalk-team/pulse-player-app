import 'package:flutter/material.dart';

import '../../../core/network/download_state.dart';

import '../../../shared/models/album.dart';
import '../../../shared/widgets/image.dart';

import 'badge.dart';

class AlbumCard extends StatelessWidget {
  final Album album;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onListTracks;

  const AlbumCard({
    super.key,
    required this.album,
    this.onTap,
    this.onLongPress,
    this.onListTracks,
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
                    height: double.infinity,
                    color: const Color(0xFF161616),
                    child: loadThumb(
                      album.coverPath, 
                      size: double.infinity, 
                      icon: Icons.album_rounded,
                      iconColor: Colors.blueAccent,
                      iconSize: 48,
                      center: true
                    )
                  ),
                ),

                if (album.duration > 0)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: buildDuration(album.duration),
                  ),
                // EXPLICIT DETAIL BUTTON: Floating on top-right card corner layout
                Positioned(
                  top: 4,
                  right: 4,
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.white),
                      onPressed: onListTracks,
                    ),
                  ),
                ),
                // NEW: DOWNLOAD STATUS OVERLAY BADGE (Bottom-Right Corner)
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: buildCardDownloadIndicator(DownloadType.album, album.id),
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
                Text(
                  album.name, 
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), 
                  maxLines: 1, 
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${album.trackCount} Tracks', 
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
}
