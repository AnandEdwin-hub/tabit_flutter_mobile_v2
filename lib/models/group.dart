import 'package:hive/hive.dart';

part 'group.g.dart';

@HiveType(typeId: 0)
class Group {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  Group({
    required this.id,
    required this.name,
  });
}
