import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../models/group.dart';
import '../../models/member.dart';
import '../../models/expense.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late final Box<Group> _groupsBox;
  late final Box<Member> _membersBox;
  late final Box<Expense> _expensesBox;

  final TextEditingController _groupNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _groupsBox = Hive.box<Group>('groups_box');
    _membersBox = Hive.box<Member>('members_box');
    _expensesBox = Hive.box<Expense>('expenses_box');
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  double get _totalOwedToYou {
    // positive = others owe you; negative = you owe
    double total = 0;
    for (final group in _groupsBox.values) {
      final balances = _computeGroupBalances(group);
      for (final entry in balances.entries) {
        // Replace this check with "if entry.key is current user"
        // For now, just sum positives to simulate "you are owed"
        if (entry.value > 0) {
          total += entry.value;
        }
      }
    }
    return total;
  }

  double get _totalYouOwe {
    double total = 0;
    for (final group in _groupsBox.values) {
      final balances = _computeGroupBalances(group);
      for (final entry in balances.entries) {
        if (entry.value < 0) {
          total += entry.value.abs();
        }
      }
    }
    return total;
  }

  Map<Member, double> _computeGroupBalances(Group group) {
    final members = _membersBox.values
        .where((m) => m.groupId == group.id)
        .toList();
    final expenses = _expensesBox.values
        .where((e) => e.groupId == group.id)
        .toList();

    if (members.isEmpty || expenses.isEmpty) {
      return {};
    }

    final total = expenses.fold<double>(0, (sum, e) => sum + e.amount);
    final perHead = total / members.length;

    final Map<Member, double> balances = {
      for (final m in members) m: -perHead,
    };

    for (final e in expenses) {
      final payer =
          members.firstWhere((m) => m.id == e.payerMemberId, orElse: () => members.first);
      balances[payer] = (balances[payer] ?? 0) + e.amount;
    }

    return balances;
  }

  Future<void> _showAddGroupDialog() async {
    _groupNameController.clear();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('New group'),
          content: TextField(
            controller: _groupNameController,
            decoration: const InputDecoration(
              labelText: 'Group name',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = _groupNameController.text.trim();
                if (name.isEmpty) return;

                final id = DateTime.now().millisecondsSinceEpoch.toString();
                final group = Group(id: id, name: name);
                await _groupsBox.put(id, group);

                if (mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ValueListenableBuilder(
      valueListenable: _groupsBox.listenable(),
      builder: (context, Box<Group> box, _) {
        final groups = box.values.toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Groups'),
          ),
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Overview',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildSummaryCard(theme),
                        const SizedBox(height: 16),
                        Text(
                          'Your groups',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),

                if (groups.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              height: 72,
                              width: 72,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.group,
                                color: theme.colorScheme.onPrimaryContainer,
                                size: 36,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No groups yet',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Create your first group to start splitting bills with friends.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.builder(
                      itemCount: groups.length,
                      itemBuilder: (context, index) {
                        final group = groups[index];

                        final members = _membersBox.values
                            .where((m) => m.groupId == group.id)
                            .toList();
                        final expenses = _expensesBox.values
                            .where((e) => e.groupId == group.id)
                            .toList();

                        final memberCount = members.length;
                        final expenseCount = expenses.length;

                        double totalAmount = 0;
                        DateTime? lastUpdated;
                        for (final e in expenses) {
                          totalAmount += e.amount;
                          if (lastUpdated == null ||
                              e.createdAt.isAfter(lastUpdated!)) {
                            lastUpdated = e.createdAt;
                          }
                        }

                        String updatedLabel;
                        if (lastUpdated == null) {
                          updatedLabel = 'No expenses yet';
                        } else {
                          final now = DateTime.now();
                          final difference =
                              now.difference(lastUpdated!).inDays;
                          if (difference == 0) {
                            updatedLabel = 'Updated today';
                          } else if (difference == 1) {
                            updatedLabel = 'Updated yesterday';
                          } else {
                            updatedLabel = 'Updated $difference days ago';
                          }
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        GroupDetailScreen(group: group),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            group.name,
                                            style: theme
                                                .textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '₹${totalAmount.toStringAsFixed(0)}',
                                          style: theme
                                              .textTheme.titleMedium
                                              ?.copyWith(
                                            color:
                                                theme.colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.people_alt_outlined,
                                          size: 16,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$memberCount member${memberCount == 1 ? '' : 's'}',
                                          style: theme
                                              .textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Icon(
                                          Icons.receipt_long_outlined,
                                          size: 16,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$expenseCount expense${expenseCount == 1 ? '' : 's'}',
                                          style: theme
                                              .textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      updatedLabel,
                                      style: theme
                                          .textTheme.bodySmall
                                          ?.copyWith(
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _showAddGroupDialog,
            icon: const Icon(Icons.group_add),
            label: const Text('New group'),
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(ThemeData theme) {
    final owedToYou = _totalOwedToYou;
    final youOwe = _totalYouOwe;
    final net = owedToYou - youOwe;

    final netLabel =
        net >= 0 ? 'You are in credit' : 'You owe overall';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance summary',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SummaryNumber(
                    label: 'You are owed',
                    amount: owedToYou,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _SummaryNumber(
                    label: 'You owe',
                    amount: youOwe,
                    color: theme.colorScheme.onPrimaryContainer
                        .withOpacity(0.9),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$netLabel • Net: ₹${net.abs().toStringAsFixed(0)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer
                    .withOpacity(0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryNumber extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _SummaryNumber({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: color.withOpacity(0.9),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '₹${amount.toStringAsFixed(0)}',
          style: theme.textTheme.titleLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
