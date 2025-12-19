// lib/features/groups/group_detail_screen.dart

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../models/group.dart';
import '../../models/member.dart';
import '../../models/expense.dart';

import '../../services/contacts_service.dart'; // for loadDeviceContacts()
import 'package:flutter_contacts/flutter_contacts.dart' as fc;

class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({super.key, required this.group});

  final Group group;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late Box<Expense> _expensesBox;
  late Box<Member> _membersBox;
  StreamSubscription<QuerySnapshot>? _membersSub;
  StreamSubscription<QuerySnapshot>? _expensesSub;

  final List<Expense> _expenses = [];
  final List<Member> _members = [];

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _memberNameController = TextEditingController();

  Member? _selectedPayer;
  bool _isMembersLoading = true;
  bool _isExpensesLoading = true;

  Map<Member, double> get _memberBalances {
    final Map<String, double> balancesById = {};

    for (final member in _members) {
      balancesById[member.id] = 0.0;
    }

    for (final expense in _expenses) {
      if (expense.payerMemberId == null) continue;

      final payerId = expense.payerMemberId!;
      final total = expense.amount;

      // Use participants if present, else all members
      final List<Member> participants;
      if (expense.participantMemberIds != null &&
          expense.participantMemberIds!.isNotEmpty) {
        final ids = expense.participantMemberIds!;
        participants = _members.where((m) => ids.contains(m.id)).toList();
      } else {
        participants = List<Member>.from(_members);
      }

      final count = participants.length;
      if (count == 0) continue;

      final share = total / count;

      // payer: pays total, owes share → net + (total - share)
      balancesById[payerId] = (balancesById[payerId] ?? 0) + total - share;

      // others: owe share each
      for (final member in participants) {
        if (member.id == payerId) continue;
        balancesById[member.id] = (balancesById[member.id] ?? 0) - share;
      }
    }

    final Map<Member, double> result = {};
    for (final member in _members) {
      result[member] = balancesById[member.id] ?? 0.0;
    }
    return result;
  }

  /// Returns a list of human-readable settlements like "Alice owes Bob ₹500".
  List<String> get _settlementSuggestions {
    final balances = _memberBalances;
    final entries = balances.entries.toList();

    final debtors = <Member, double>{};
    final creditors = <Member, double>{};

    for (final e in entries) {
      if (e.value < -0.5) {
        debtors[e.key] = e.value; // negative
      } else if (e.value > 0.5) {
        creditors[e.key] = e.value; // positive
      }
    }

    final List<String> result = [];

    while (debtors.isNotEmpty && creditors.isNotEmpty) {
      final debtorEntry = debtors.entries.first;
      final creditorEntry = creditors.entries.first;

      final debtor = debtorEntry.key;
      final creditor = creditorEntry.key;
      final debtorAmt = debtorEntry.value; // negative
      final creditorAmt = creditorEntry.value; // positive

      final payAmount = debtorAmt.abs().clamp(0, creditorAmt);

      if (payAmount <= 0.5) {
        break;
      }

      result.add(
        '${debtor.name} owes ${creditor.name} '
        '₹${payAmount.toStringAsFixed(0)}',
      );

      final newDebtorAmt = debtorAmt + payAmount; // toward 0
      final newCreditorAmt = creditorAmt - payAmount;

      if (newDebtorAmt.abs() <= 0.5) {
        debtors.remove(debtor);
      } else {
        debtors[debtor] = newDebtorAmt;
      }

      if (newCreditorAmt.abs() <= 0.5) {
        creditors.remove(creditor);
      } else {
        creditors[creditor] = newCreditorAmt;
      }
    }

    return result;
  }

  @override
  void initState() {
    super.initState();
    _expensesBox = Hive.box<Expense>('expenses_box');
    _membersBox = Hive.box<Member>('members_box');

    _startExpensesListener();
    _startMembersListener();
  }

  void _startMembersListener() {
    _isMembersLoading = true;

    // 1) Clear existing members for this group in Hive and memory
    final toDeleteKeys = _membersBox.keys.where((key) {
      final m = _membersBox.get(key);
      return m?.groupId == widget.group.id;
    }).toList();

    for (final key in toDeleteKeys) {
      _membersBox.delete(key);
    }

    _members.clear();

    // 2) Listen to this group's members in Firestore
    _membersSub = FirebaseFirestore.instance
        .collection('groups')
        .doc(widget.group.id)
        .collection('members')
        .orderBy('createdAt')
        .snapshots()
        .listen((snapshot) {
          final List<Member> freshMembers = [];
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final member = Member(
              id: doc.id,
              name: (data['name'] ?? '') as String,
              groupId: widget.group.id,
            );
            freshMembers.add(member);
          }

          // Update Hive for this group
          final keysToRemove = _membersBox.keys.where((key) {
            final m = _membersBox.get(key);
            return m?.groupId == widget.group.id;
          }).toList();
          for (final key in keysToRemove) {
            _membersBox.delete(key);
          }
          for (final m in freshMembers) {
            _membersBox.add(m);
          }

          // Update in-memory + UI
          setState(() {
            _isMembersLoading = false;
            _members
              ..clear()
              ..addAll(freshMembers);
          });
        });
  }

  void _startExpensesListener() {
    _isExpensesLoading = true;

    final toDeleteKeys = _expensesBox.keys.where((key) {
      final e = _expensesBox.get(key);
      return e?.groupId == widget.group.id;
    }).toList();

    for (final key in toDeleteKeys) {
      _expensesBox.delete(key);
    }

    _expenses.clear();

    _expensesSub = FirebaseFirestore.instance
        .collection('groups')
        .doc(widget.group.id)
        .collection('expenses')
        .orderBy('createdAt')
        .snapshots()
        .listen((snapshot) {
          final List<Expense> freshExpenses = [];
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final expense = Expense(
              id: doc.id,
              title: (data['title'] ?? '') as String,
              amount: (data['amount'] ?? 0).toDouble(),
              createdAt:
                  (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
              groupId: widget.group.id,
              payerMemberId: data['payerMemberId'] as String?,
              participantMemberIds:
                  (data['participantMemberIds'] as List<dynamic>?)
                      ?.map((e) => e as String)
                      .toList(),
            );
            freshExpenses.add(expense);
          }

          final keysToRemove = _expensesBox.keys.where((key) {
            final e = _expensesBox.get(key);
            return e?.groupId == widget.group.id;
          }).toList();
          for (final key in keysToRemove) {
            _expensesBox.delete(key);
          }
          for (final e in freshExpenses) {
            _expensesBox.add(e);
          }

          setState(() {
            _isExpensesLoading = false;
            _expenses
              ..clear()
              ..addAll(freshExpenses);
          });
        });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _memberNameController.dispose();
    _membersSub?.cancel();
    _expensesSub?.cancel();
    super.dispose();
  }

  Future<void> _showAddExpenseDialog() async {
    _titleController.clear();
    _amountController.clear();
    _selectedPayer = null;
    String? errorText;

    // By default, all members participate
    final Set<String> selectedParticipantIds = _members
        .map((m) => m.id)
        .toSet();

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              title: const Text('Add expense'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'e.g. Dinner',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountController,
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        hintText: 'e.g. 1200',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<Member>(
                      initialValue: _selectedPayer,
                      decoration: const InputDecoration(labelText: 'Paid by'),
                      items: _members.map((m) {
                        return DropdownMenuItem<Member>(
                          value: m,
                          child: Text(m.name),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setStateDialog(() {
                          _selectedPayer = value;
                          errorText = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Participants',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (_members.isEmpty)
                      const Text(
                        'Add at least one member first.',
                        style: TextStyle(color: Colors.red),
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _members.map((member) {
                          final isSelected = selectedParticipantIds.contains(
                            member.id,
                          );
                          return CheckboxListTile(
                            value: isSelected,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(member.name),
                            onChanged: (checked) {
                              setStateDialog(() {
                                if (checked == true) {
                                  selectedParticipantIds.add(member.id);
                                } else {
                                  selectedParticipantIds.remove(member.id);
                                }
                                errorText = null;
                              });
                            },
                          );
                        }).toList(),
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
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final title = _titleController.text.trim();
                    final rawAmount = _amountController.text.trim();
                    final payer = _selectedPayer;

                    if (title.isEmpty || rawAmount.isEmpty || payer == null) {
                      setStateDialog(() {
                        errorText =
                            'Please enter title, amount, and select who paid.';
                      });
                      return;
                    }

                    if (selectedParticipantIds.isEmpty) {
                      setStateDialog(() {
                        errorText =
                            'Select at least one participant for this expense.';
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

                    try {
                      // 1) Write to Firestore
                      final docRef = await FirebaseFirestore.instance
                          .collection('groups')
                          .doc(widget.group.id)
                          .collection('expenses')
                          .add({
                            'title': title,
                            'amount': amount,
                            'createdAt': FieldValue.serverTimestamp(),
                            'groupId': widget.group.id,
                            'payerMemberId': payer.id,
                            'participantMemberIds': selectedParticipantIds
                                .toList(),
                          });

                      // 2) Create local Expense (id = Firestore doc id)
                      final expense = Expense(
                        id: docRef.id,
                        title: title,
                        amount: amount,
                        createdAt: DateTime.now(),
                        groupId: widget.group.id,
                        payerMemberId: payer.id,
                        participantMemberIds: selectedParticipantIds.toList(),
                      );

                      // 3) Optimistic local update (listener will also sync)
                      _expensesBox.add(expense);
                      setState(() {
                        _expenses.add(expense);
                      });

                      Navigator.of(ctx).pop();

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Expense added')),
                      );
                    } catch (e) {
                      setStateDialog(() {
                        errorText = 'Failed to add expense. Please try again.';
                      });
                    }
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

  Future<void> _showAddMemberDialog() async {
    _memberNameController.clear();
    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            Future<void> pickFromContacts() async {
              final List<fc.Contact> contacts = await loadDeviceContacts();
              if (contacts.isEmpty) {
                setStateDialog(() {
                  errorText = 'No contacts available or permission denied.';
                });
                return;
              }

              // bottom sheet:
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                builder: (sheetCtx) {
                  return SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 8),
                        const Text(
                          'Pick from contacts',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const Divider(),
                        Expanded(
                          child: ListView.builder(
                            itemCount: contacts.length,
                            itemBuilder: (context, index) {
                              final fc.Contact contact = contacts[index];
                              final displayName = contact.displayName;
                              return ListTile(
                                title: Text(displayName),
                                onTap: () {
                                  Navigator.of(sheetCtx).pop();
                                  setStateDialog(() {
                                    _memberNameController.text = displayName;
                                    errorText = null;
                                  });
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }

            return AlertDialog(
              title: const Text('Add member'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _memberNameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Enter member name',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: pickFromContacts,
                      icon: const Icon(Icons.contacts),
                      label: const Text('From contacts'),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(errorText!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = _memberNameController.text.trim();
                    if (name.isEmpty) {
                      setStateDialog(() {
                        errorText = 'Please enter a member name.';
                      });
                      return;
                    }

                    try {
                      // 1) Write to Firestore
                      final docRef = await FirebaseFirestore.instance
                          .collection('groups')
                          .doc(widget.group.id)
                          .collection('members')
                          .add({
                            'name': name,
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                      // 2) Create local Member (id = Firestore doc id)
                      final newMember = Member(
                        id: docRef.id,
                        name: name,
                        groupId: widget.group.id,
                      );

                      // 3) Optimistic local update (listener will also sync)
                      _membersBox.add(newMember);
                      setState(() {
                        _members.add(newMember);
                      });

                      Navigator.of(ctx).pop();

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Member added')),
                      );
                    } catch (e) {
                      setStateDialog(() {
                        errorText = 'Failed to add member. Please try again.';
                      });
                    }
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balances = _memberBalances;

    return Scaffold(
      appBar: AppBar(title: Text(widget.group.name)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.group.name,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Members & expenses for this group.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Members',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: _showAddMemberDialog,
                  icon: const Icon(Icons.person_add),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_isMembersLoading)
              const Center(child: CircularProgressIndicator(strokeWidth: 2))
            else if (_members.isEmpty)
              Text(
                'No members yet. Add at least one member.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.black54,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _members.map((m) {
                  return Chip(label: Text(m.name));
                }).toList(),
              ),

            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Expenses',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: _showAddExpenseDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _isExpensesLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : _expenses.isEmpty
                  ? const Center(
                      child: Text('No expenses yet. Add one to get started.'),
                    )
                  : ListView.separated(
                      itemCount: _expenses.length,
                      separatorBuilder: (ctx, index) => const Divider(),
                      itemBuilder: (ctx, index) {
                        final expense = _expenses[index];
                        final payerName = _members
                            .firstWhere(
                              (m) => m.id == expense.payerMemberId,
                              orElse: () => Member(
                                id: 'unknown',
                                name: 'Unknown',
                                groupId: widget.group.id,
                              ),
                            )
                            .name;

                        return ListTile(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                              ),
                              builder: (ctx) {
                                final participants = _members.where((m) {
                                  final ids =
                                      expense.participantMemberIds ?? [];
                                  return ids.contains(m.id);
                                }).toList();

                                return Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        expense.title,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Amount: ₹${expense.amount.toStringAsFixed(0)}',
                                      ),
                                      const SizedBox(height: 4),
                                      Text('Paid by: $payerName'),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Split between: '
                                        '${participants.isEmpty ? '—' : participants.map((m) => m.name).join(', ')}',
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                          onLongPress: () async {
                            final shouldDelete = await showDialog<bool>(
                              context: context,
                              builder: (ctx) {
                                return AlertDialog(
                                  title: const Text('Delete expense?'),
                                  content: Text(
                                    'Delete “${expense.title}” for '
                                    '₹${expense.amount.toStringAsFixed(0)}?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                );
                              },
                            );

                            if (shouldDelete == true) {
                              try {
                                // 1) Delete from Firestore
                                await FirebaseFirestore.instance
                                    .collection('groups')
                                    .doc(widget.group.id)
                                    .collection('expenses')
                                    .doc(expense.id)
                                    .delete();

                                // 2) Delete from Hive (local cache)
                                final key = _expensesBox.keys.firstWhere(
                                  (k) => _expensesBox.get(k)?.id == expense.id,
                                  orElse: () => null,
                                );
                                if (key != null) {
                                  await _expensesBox.delete(key);
                                }

                                // 3) Update in-memory list
                                setState(() {
                                  _expenses.removeAt(index);
                                });

                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Expense deleted'),
                                  ),
                                );
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Failed to delete expense. Please try again.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          title: Text(expense.title),
                          subtitle: Text(
                            '₹${expense.amount.toStringAsFixed(0)} - $payerName',
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 8),
            if (balances.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // per-person balances
                  ...balances.entries.map((entry) {
                    final member = entry.key;
                    final balance = entry.value;
                    final isPositive = balance >= 0;
                    final text = isPositive
                        ? '${member.name} should receive '
                              '₹${balance.abs().toStringAsFixed(0)}'
                        : '${member.name} should pay '
                              '₹${balance.abs().toStringAsFixed(0)}';

                    return Text(
                      text,
                      style: TextStyle(
                        color: isPositive ? Colors.green : Colors.red,
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  // suggested settlements
                  Builder(
                    builder: (context) {
                      final suggestions = _settlementSuggestions;
                      if (suggestions.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Suggested settlements',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...suggestions.map(
                            (s) => Text(
                              s,
                              style: const TextStyle(color: Colors.black87),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
