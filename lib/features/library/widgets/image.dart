import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/utils.dart';

Widget loadLocalThumbImage(double size, String? thumbPath, Widget Function() buildFallbackIcon) {

  Widget image = buildFallbackIcon();

  if (thumbPath != null && thumbPath.isNotEmpty) {
    final File thumbFile = File(thumbPath);

    if (thumbFile.existsSync()) {
      image = Image.file(thumbFile, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => buildFallbackIcon());
    }
  }

  return image;
}

Widget loadRemoteThumbImage(double size, String? thumbPath, Widget Function() buildFallbackIcon) {

  // print('Loading remote thumb: $thumbPath');

  return thumbPath != null && thumbPath.isNotEmpty
    ? Image.network(thumbPath, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => buildFallbackIcon())
    : buildFallbackIcon();
}

Widget loadThumbImage(double size, String? thumbPath, Widget Function() buildFallbackIcon) {
  if (thumbPath == null || thumbPath.isEmpty) return buildFallbackIcon();

 return isUrl(thumbPath)
    ? loadRemoteThumbImage(size, thumbPath, buildFallbackIcon)
    : loadLocalThumbImage(size, thumbPath, buildFallbackIcon);
}