import 'package:path/path.dart' as p;

import '../../../core/database/entity.dart';

class RadioStation extends Entity {
  final int changeId;
  final String uuid;
  final String name;
  final String url;
  final String favicon;
  final String country;
  final String countryCode;
  final String state;
  final String language;
  final String tags;
  final bool favorite;
  // final int votes;

  

  //@override
  //String get id => this.id; 

  const RadioStation({
    required super.id,
    required this.changeId,
    required this.uuid,
    required this.name,
    required this.url,
    required this.favicon,
    required this.country,
    required this.countryCode,
    required this.state,
    required this.language,
    required this.tags,
    required this.favorite
    // required this.votes,
  });

  static String tableName = 'station';
  static RadioStationModel model({ bool favorite = false }) => favorite ? RadioStationFavoriteModel() : RadioStationModel();

  @override
  String get table => RadioStation.tableName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadioStation &&
      id == other.id;

  @override
  int get hashCode => id;

  String get hexid => id.toRadixString(16);

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    return RadioStation(
      id: json['stationuuid'].hashCode,
      uuid: json['stationuuid'],
      changeId: (json['changeuuid']?.toString() ?? '').hashCode,
      name: json['name']?.toString() ?? 'Unknown Station',
      url: json['url_resolved']?.toString() ?? json['url']?.toString() ?? '',
      favicon: json['favicon']?.toString() ?? '',
      country: json['country']?.toString() ?? 'Unknown',
      countryCode: json['countrycode']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      language: json['language']?.toString() ?? '',
      tags: json['tags']?.toString() ?? '',
      favorite: false,
      // votes: json['votes'] is int ? json['votes'] : int.tryParse(json['votes']?.toString() ?? '0') ?? 0,
    );
  }

  factory RadioStation.fromSqlite(Map<String, dynamic> row, { String? thumbPath }) {
    String favicon = row['favicon']?.toString() ?? '';

    if (thumbPath != null && favicon.isNotEmpty && !p.isAbsolute(favicon)) favicon = p.join(thumbPath, favicon);

    return RadioStation(
      id: row['id'],
      changeId: row['changeid'],
      uuid: row['uuid'] as String,
      name: row['name']?.toString() ?? 'Unknown Station',
      url: row['url']?.toString() ?? '',
      favicon: favicon,
      country: row['country']?.toString() ?? 'Unknown',
      countryCode: row['country_code']?.toString() ?? '',
      state: row['state']?.toString() ?? '',
      language: row['language']?.toString() ?? '',
      tags: row['tags']?.toString() ?? '',
      favorite: (row['favorite'] as int) == 0 ? false : true,
      // votes: row['votes'] is int ? row['votes'] : int.tryParse(row['votes']?.toString() ?? '0') ?? 0,
    );
  }

  @override
  Map<String, dynamic> toMap({ Map<String, dynamic> overwrites = const {} }) => {
      'id': id,
      'changeid': changeId,
      'uuid': uuid,
      'name': name,
      'url': url,
      'country': country,
      'country_code': countryCode,
      'favicon': favicon,
      'state': state,
      'language': language,
      'tags': tags,
      'favorite': favorite ? 1 : 0,
  };

  // @override
  // Map<String, dynamic> toUpdate() => {
  //   'name': name,
  // };

  RadioStation copyWith({
    String? favicon,
    int? changeId,
    String? url,
    bool? favorite,
  }) {
    return RadioStation(
      id: id,
      changeId: changeId ?? this.changeId,
      uuid: uuid,
      name: name,
      url: url ?? this.url,
      favicon: favicon ?? this.favicon,
      country: country,
			countryCode: countryCode,
      state: state,
      language: language,
      tags: tags,
      favorite: favorite ?? this.favorite
    );
  }
}

class RadioStationModel extends Model<RadioStation> {
  @override
  String get table => RadioStation.tableName;

  @override
  RadioStation fromSql(Map<String, dynamic> row) => RadioStation.fromSqlite(row);
}

class RadioStationFavoriteModel extends RadioStationModel {
  @override
  String get view => 'favorites';
}