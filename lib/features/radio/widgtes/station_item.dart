import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/utils.dart';

import '../../../shared/models/radio_station.dart';
import '../../../shared/widgets/image.dart';

import '../services/radio_favorites_service.dart';

class StationItem extends StatelessWidget {

  final RadioStation station;
  final VoidCallback? toggleFavorite;

  const StationItem({
		super.key,
		required this.station,
    this.toggleFavorite
	});

  @override
	Widget build(BuildContext context) {

    final bool isPlayingThis = RadioFavoritesService.isPlaying(station);
    final bool isFav = station.favorite;

    return ListTile(
      onTap: () => RadioFavoritesService.play(station),
      leading: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(color: const Color(0xFF1C1C1C), borderRadius: BorderRadius.circular(4)),
        child: loadThumb(station.favicon, icon: Icons.radio, iconColor: Colors.grey, iconSize: 20),
      ),
      title: Text(
        station.name.trim(),
        maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: isPlayingThis ? Colors.blueAccent : Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(station.tags.isEmpty ? station.country : station.tags, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isPlayingThis) const Icon(Icons.equalizer, color: Colors.blueAccent, size: 20),
          IconButton(
            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.red : Colors.grey, size: 18),
            onPressed: toggleFavorite,
          ),
        ],
      )
    );
  }
}
