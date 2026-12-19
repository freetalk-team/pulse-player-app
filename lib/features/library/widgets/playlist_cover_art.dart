import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/utils.dart';

class PlaylistCoverArt extends StatelessWidget {
  final List<String> paths;

  const PlaylistCoverArt({
    super.key, 
    required this.paths, 
  });

  @override
  Widget build(BuildContext context) {

    // Fallback: If empty, show standard placeholder icon
    if (paths.isEmpty) {
      return const Center(child: Icon(Icons.playlist_play_rounded, size: 54, color: Colors.blueAccent));
    }

  final Widget Function(String) loadImage =
    !isUrl(paths[0])
      ? (path) => Image.file(
            File(path),
            fit: BoxFit.cover,
            errorBuilder: _errorIcon,
          )
      : (path) => Image.network(
            path,
            fit: BoxFit.cover,
            errorBuilder: _errorIcon,
          );

  if (paths.length == 1) {
    return SizedBox.expand(
      child: loadImage(paths[0]),
    );
  }

  return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: loadImage(paths[0])),
              Expanded(child: loadImage(paths[1])),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: loadImage(
                  paths[paths.length > 2 ? 2 : 0],
                ),
              ),
              Expanded(
                child: loadImage(
                  paths[paths.length > 3 ? 3 : 1],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorIcon(BuildContext context, Object error, StackTrace? stackTrace) {
    return Container(color: const Color(0xFF222222));
  }
}
