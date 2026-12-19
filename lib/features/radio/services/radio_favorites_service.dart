// import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/utils.dart';
import '../../../core/database/local_database.dart';
import '../../../core/network/download_manager.dart';
import '../../../core/audio/player_notifier.dart';

import '../../../shared/models/radio_station.dart';


import 'radio_api_service.dart';

class RadioFavoritesService {
  // static const String _storageKey = 'favorite_radio_stations';

  static Future<List<RadioStation>> loadStations() async {
    List<RadioStation> list = [];

    final db = Database.instance;
    final dm = DownloadManager.instance;
    final model = RadioStation.model();

    try {
      List<RadioStation> stations = await db.query(model, limit: 50);

      if (stations.isNotEmpty) return stations;

      stations = await RadioApiService.fetchTopStations();

      debugPrint('[RADIO] Fetched top stations: ${stations.length}');

      for (final RadioStation s in stations) {

        debugPrint('[RADIO] Adding station: ${s.id},  ${s.favicon}');

        RadioStation station = s;

        if (s.favicon.isNotEmpty) {

          final String? localThumbFile = await dm.downloadThumb(s.favicon, filename: s.id.toRadixString(16));

          station = s.copyWith(favicon: localThumbFile ?? '');
        }
  
        list.add(station);
      }

      await db.insertStations(list);

      return db.query(model, limit: 50);

    } catch(e) {
      debugPrint('Failed to fetch top stations: ${e.toString()}');
    }

    return [];
  }

  static Future<List<RadioStation>> queryFavoriteStations({
    String query = '', 
    String sort = 'rating',
    int offset = 0,
    int limit = 30,
  }) async {

    debugPrint('[RADIO] favorite: q=$query, s=$sort, o=$offset');

    return Database.instance.query(RadioStation.model(favorite: true),
      query: query,
      sort: sort,
      offset: offset,
      limit: limit)
    ;
  }

  static Future<List<RadioStation>> queryStations({
    String query = '', 
    String sort = 'rating',
    int offset = 0,
    int limit = 30,
  }) async {

    debugPrint('[RADIO] stations: q=$query, s=$sort, o=$offset');

    final db = Database.instance;

    List<RadioStation> stations = [];


    try {

      final cache = await db.getCache(RadioStation.tableName);

      SearchCache? search = await cache.find(query);

      if (search == null || isExpired(search.lastUpdated, 7)) {

        stations = await RadioApiService.searchStations(
          name: query,
          // order: sort,
          offset: offset,
          limit: limit);

        stations = await saveStations(stations);

        await cache.update(SearchCache(
          query: query, 
          lastUpdated: DateTime.now(),
          offset: stations.length,
          more: stations.length >= limit));

        return stations;
      }

      stations = await db.query(RadioStation.model(),
        query: query,
        sort: sort,
        offset: offset,
        limit: limit);

      if (stations.length >= limit || !search.more) return stations;

      final count = limit - stations.length;

      List<RadioStation> found = await RadioApiService.searchStations(
          name: query,
          // order: sort,
          offset: search.offset,
          limit: count);

      found = await saveStations(found);

      if (found.length < count) {
        await cache.update(search.update(more: false));
      }
      else {
        await cache.update(search.update(more: true, offset: found.length ));
      }

      stations.addAll(found);
    }
    catch (e) {
      debugPrint('Failed to fetch stations: ${e.toString()}');
    }
    
    return stations;
  }

  static Future<RadioStation> setFavorite(RadioStation station, bool favorite) async {
    //await LocalDatabaseHelper.instance.update('stations', id, { favorite: favorite });

    final dm = DownloadManager.instance;
    final db = Database.instance;

    try {

      String? favicon = station.favicon;

      if (favicon.isNotEmpty && isUrl(favicon)) {
          favicon = await dm.downloadThumb(favicon, filename: station.hexid);
      }

      final s = station.copyWith(favorite: favorite, favicon: favicon);

      await db.upsert(s, ['id', 'uuid']);

      if (favorite) {
        RadioApiService.voteStation(s.uuid);
      }

      return s;
    }
    catch (_) {}

    return station;
  }

  static bool isPlaying(RadioStation station) {
    final PlayerNotifier player = PlayerNotifier.instance;
    return player.isRadioMode && station.id == player.activeRadioStation!.id;
  }

  static Future<void> play(RadioStation station) async {
    final dm = DownloadManager.instance;
    final db = Database.instance;
    final player = PlayerNotifier.instance;

    try {
      await player.playRadio(station);

      String? favicon = station.favicon;
      RadioStation s = station;
      bool updateAll = false;

      if (favicon.isNotEmpty && isUrl(favicon)) {
          favicon = await dm.downloadThumb(favicon, filename: station.hexid);

          s = station.copyWith(favicon: favicon);
          updateAll = true;
      }

      await db.upsert(
        s, 
        ['id', 'uuid'], 
        updateAll: updateAll, 
        incrementRating: true, 
        updatePlayedAt: true
      );

    }
    catch (e) {
      debugPrint('[RADIO] Failed to play radio: ${e.toString()}');
    }

  }

  // static Future<List<RadioStation>> loadFavorites() async {
  //   final prefs = await SharedPreferences.getInstance();
  //   final jsonString = prefs.getString(_storageKey);
  //   if (jsonString == null) return [];
    
  //   try {
  //     final List<dynamic> decoded = jsonDecode(jsonString);
  //     return decoded.map((item) => RadioStation.fromJson(item)).toList();
  //   } catch (_) {
  //     return [];
  //   }
  // }

  // static Future<void> saveFavorites(List<RadioStation> stations) async {
  //   final prefs = await SharedPreferences.getInstance();
  //   final jsonString = jsonEncode(stations.map((s) => {
  //     'changeid': s.changeId,
  //     'name': s.name,
  //     'url_resolved': s.url,
  //     'favicon': s.favicon,
  //     'country': s.country,
  //     'tags': s.tags,
  //     //'votes': s.votes,
  //   }).toList());
  //   await prefs.setString(_storageKey, jsonString);
  // }
}

bool isExpired(DateTime date, int days) {
  return DateTime.now().difference(date).inDays >= days;
}

Future<List<RadioStation>> saveStations(List<RadioStation> stations) async {
  List<RadioStation> list = [];

  final db = Database.instance;
  final dm = DownloadManager.instance;

  for (final RadioStation s in stations) {

    //debugPrint('[RADIO] Adding station: ${s.id},  ${s.favicon}');

    RadioStation station = s;

    if (s.favicon.isNotEmpty) {

      final String? localThumbFile = await dm.downloadThumb(s.favicon, filename: s.hexid);

      station = s.copyWith(favicon: localThumbFile ?? '');
    }

    list.add(station);
  }

  await db.insertStations(list);

  return list;
}