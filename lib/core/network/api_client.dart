// lib/core/network/api_client.dart
import 'package:dio/dio.dart';

import '../../shared/models/track.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';

class ApiClient {
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 4),
    receiveTimeout: const Duration(seconds: 10),
  ));

  String get baseUrl => _dio.options.baseUrl;

  /// Dynamically updates the endpoint target to point to the active host server
  void updateTargetInstance(String host, int port) {
    _dio.options.baseUrl = 'http://$host:$port';
  }

  /// Fetches track listings from the desktop Fastify target engine
  Future<List<Track>> fetchTracks({
    required int offset, 
    required int limit, 
    String? query,
    String? sort
  }) async {

    String q = '';
    String s = '';

    if (query != null && query.isNotEmpty) q = '&query=${Uri.encodeComponent(query)}';
    if (sort != null) s = '&sort=$sort';

    final String endpoint = '/api/tracks?offset=$offset&limit=$limit$q$s';

    // print('Query remote: $endpoint, ${_dio.options.baseUrl}');

    try {
      final response = await _dio.get(endpoint);
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data is List ? response.data : [];
        return _loadTracks(data);
      }
      return [];
    } catch (e) {
      print('API Error fetching remote music indices: $e');
      rethrow;
    }
  }

  Future<List<Album>> fetchAlbums({required int offset, required int limit, String? query, String? sort}) async {
    final response = await _dio.get('/api/collection/albums?offset=$offset&limit=$limit');
    if (response.statusCode == 200) {
      final List<dynamic> data = response.data;
      return data.map((json) => Album.fromJson(json, baseUrl: baseUrl)).toList();
    }
    throw Exception('Failed to load albums');
  }

  Future<List<Playlist>> fetchPlaylists({required int offset, required int limit, String? query, String? sort}) async {
    final response = await _dio.get('/api/collection/playlists?offset=$offset&limit=$limit');
    if (response.statusCode == 200) {
      final List<dynamic> data = response.data;
      return data.map((json) => Playlist.fromJson(json, baseUrl: baseUrl)).toList();
    }
    throw Exception('Failed to load playlists');
  }

  Future<List<Track>> fetchAlbumTracks(int albumId) async {
    final response = await _dio.get('/api/album/$albumId/tracks');
    if (response.statusCode == 200) {
      final List<dynamic> data = response.data;
      return _loadTracks(data);
    }
    throw Exception('Failed to load album tracks');
  }

  Future<List<Track>> fetchPlaylistTracks(int playlistId) async {
    final response = await _dio.get('/api/playlist/$playlistId/tracks');
    if (response.statusCode == 200) {
      final List<dynamic> data = response.data;
      return _loadTracks(data);
    }
    throw Exception('Failed to load playlist tracks');
  }

  List<Track> _loadTracks(List<dynamic> tracks) {
    return tracks.map((json) => Track.fromJson(json, baseUrl: baseUrl)).toList();
  }
}
