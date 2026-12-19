import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class Storage {
	static final Storage instance = Storage._internal();

  late final Directory _appDir;
	late final Directory _mediaDir;
	late final Directory _thumbDir;

  String get appDir => _appDir.path;
	String get mediaDir => _mediaDir.path;
	String get thumbDir => _thumbDir.path;

  Storage._internal();

	Future<void> init() async {

		try {

			_appDir = await getApplicationDocumentsDirectory();
			
			_mediaDir = Directory(p.join(appDir, 'media'));
			if (!await _mediaDir.exists()) await _mediaDir.create(recursive: true);


			_thumbDir = Directory(p.join(appDir, 'thumb'));
			if (!await _thumbDir.exists()) await _thumbDir.create(recursive: true);

			//await syncDownloadedTrackIds();

		} catch (e) {
			debugPrint("Failed to init storage: $e");
		}

	}
}