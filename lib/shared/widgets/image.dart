import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../core/storage.dart';

Widget loadThumb(String? urlOrPath, { 
  BoxFit fit = BoxFit.cover,
  IconData icon = Icons.image_not_supported,
  Color iconColor = Colors.grey,
  Color? containerColor,
  double? size,
  double? iconSize,
  bool center = false
}) {

  final ico = Icon(icon, color: iconColor, size: iconSize ?? size);
  final container = containerColor != null
    ? Container(
		    width: size,
		    height: size,
		    color: containerColor,
		    child: ico,
	  )
    : ico;

  final fallbackIcon = center ? Center(child: container) : container;

  if (urlOrPath == null || urlOrPath.isEmpty) return fallbackIcon;

  if (isUrl(urlOrPath)) {
    return Image.network(
      urlOrPath,
      fit: fit,
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => fallbackIcon,
    );
  }

  final path = p.isAbsolute(urlOrPath) 
    ? urlOrPath 
    : p.join(Storage.instance.thumbDir, urlOrPath);

  final file = File(path);

  if (!file.existsSync()) return fallbackIcon;

  return Image.file(
    file,
    fit: fit,
    width: size,
    height: size,
    errorBuilder: (_, __, ___) => fallbackIcon,
  );
}