import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../../models/expense.dart';
import '../../models/group.dart';

class RecentExpensesHomeScreen extends StatefulWidget {
  const RecentExpensesHomeScreen({super.key});

  @override
  State<RecentExpensesHomeScreen> createState() =>
      _RecentExpensesHomeScreenState();
}

class _RecentExpensesHomeScreenState extends State<RecentExpensesHomeScreen> {
  late Box<Expense> _expensesBox;
  late Box<Group> _groupsBox;

  final List<String> _currencyCodes = ['INR', 'USD', 'EUR'];
  String _selectedCurrency = 'INR';

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  String _formatAmount(double amount) {
    final format = NumberFormat.currency(
      locale: 'en_IN',
      name: _selectedCurrency,
    );
    return format.format(amount);
  }

  @override
  void initState() {
    super.initState();
    _expensesBox = Hive.box<Expense>('expenses_box');
    _groupsBox = Hive.box<Group>('groups_box');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _showAddExpenseDialog() async {
    _titleController.clear();
    _amountController.clear();

    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              title: const Text('Add quick expense'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _titleController,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Dinner',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountController,
                    decoration: InputDecoration(
                      labelText: 'Amount',
                      hintText: 'e.g. 1200',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = _titleController.text.trim();
                    final rawAmount = _amountController.text.trim();

                    if (title.isEmpty || rawAmount.isEmpty) {
                      setStateDialog(() {
                        errorText = 'Please enter a title and amount.';
                      });
                      return;
                    }

                    final amount = double.tryParse(rawAmount);
                    if (amount == null || amount <= 0) {
                      setStateDialog(() {
                        errorText = 'Please enter a valid amount.';
                      });
                      return;
                    }

                    final expense = Expense(
                      id: DateTime.now()
                          .millisecondsSinceEpoch
                          .toString(),
                      title: title,
                      amount: amount,
                      createdAt: DateTime.now(),
                      groupId: '',
                      payerMemberId: null,
                    );

                    _expensesBox.add(expense);
                    Navigator.of(ctx).pop();

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Expense added'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _buildSubtitle(Expense expense) {
    // Friendly date/time
    final dateFormatter = DateFormat('MMM d, yyyy • HH:mm');
    final dateText = dateFormatter.format(expense.createdAt.toLocal());

    if (expense.groupId.isEmpty) {
      // Quick expense with no group
      return dateText;
    }

    final group = _groupsBox.values.firstWhere(
      (g) => g.id == expense.groupId,
      orElse: () => Group(id: '', name: ''),
    );

    if (group.id.isEmpty) {
      // Group not found in box
      return dateText;
    }

    // Show date + group name, similar to Splitwise recent feed
    return '$dateText · ${group.name}';
  }

  void _confirmDelete(dynamic key, Expense expense) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete expense?',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${expense.title} (${_formatAmount(expense.amount)})',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text(
                    'Delete',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _expensesBox.delete(key);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Expense deleted'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('Cancel'),
                  onTap: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recent expenses'),
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCurrency,
                  icon: const Icon(Icons.arrow_drop_down),
                  style: const TextStyle(color: Colors.white),
                  dropdownColor: Colors.grey[800],
                  items: _currencyCodes.map((code) {
                    return DropdownMenuItem<String>(
                      value: code,
                      child: Text(code),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedCurrency = value;
                    });
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: _expensesBox.listenable(),
        builder: (context, Box<Expense> box, _) {
          if (box.isEmpty) {
            return SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.receipt_long,
                        size: 64,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'No expenses yet',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add an expense to get started',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // Build a list of (key, expense) entries and sort newest-first
          final entries = box.toMap().entries.toList()
            ..sort(
              (a, b) => b.value.createdAt.compareTo(a.value.createdAt),
            );

          return SafeArea(
            child: CustomScrollView(
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent',
                          style:
                              theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${box.length} expense${box.length != 1 ? 's' : ''}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Expenses list
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final key = entry.key;
                      final expense = entry.value;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onLongPress: () => _confirmDelete(key, expense),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                border: Border.all(
                                  color: theme.colorScheme.outline
                                      .withOpacity(0.3),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme
                                          .primaryContainer,
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.receipt,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          expense.title,
                                          style: theme
                                              .textTheme.titleMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _buildSubtitle(expense),
                                          style: theme
                                              .textTheme.bodySmall
                                              ?.copyWith(
                                            color: Colors.black54,
                                          ),
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    _formatAmount(expense.amount),
                                    style: theme
                                        .textTheme.titleMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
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
                // Bottom spacing
                const SliverToBoxAdapter(
                  child: SizedBox(height: 24),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddExpenseDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
    );
  }
}
