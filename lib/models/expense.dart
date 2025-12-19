import 'package:hive/hive.dart';

part 'expense.g.dart';

@HiveType(typeId: 2)
class Expense {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final double amount;

  @HiveField(3)
  final DateTime createdAt;

  @HiveField(4)
  final String groupId;

  @HiveField(5)
  final String? payerMemberId;

  @HiveField(6)
  final List<String>? participantMemberIds;

  Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.createdAt,
    required this.groupId,
    this.payerMemberId,
    this.participantMemberIds,
  });
}
