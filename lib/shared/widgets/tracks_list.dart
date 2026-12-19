// lib/shared/widgets/tracks_list.dart
import 'package:flutter/material.dart';
import '../models/track.dart';

class TracksList extends StatelessWidget {
  final List<Track> tracks;

  const TracksList({super.key, required this.tracks});

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) {
      return const Center(
        child: Text(
          'No items found.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      itemCount: tracks.length,
      itemBuilder: (context, index) {
        final track = tracks[index];
        return ListTile(
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.music_note, color: Colors.blueAccent),
          ),
          title: Text(
            track.title,
            style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white),
          ),
          subtitle: Text(
            track.artist,
            style: const TextStyle(color: Colors.grey),
          ),
          trailing: IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.grey),
            onPressed: () {},
          ),
          onTap: () {
            // Handle execution trigger to global audio service
          },
        );
      },
    );
  }
}
