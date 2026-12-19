
import '../../core/database/entity.dart';


abstract class Collection extends Entity {
  final String name;
  final String genre;
  final int trackCount;
  final int duration;

  const Collection({
    required super.id,
    required this.name,
    required this.genre,
    required this.trackCount,
    required this.duration,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Collection && other.id == id;

  @override
  int get hashCode => id;


}