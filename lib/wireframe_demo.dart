import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import 'models/expense.dart';
import 'models/group.dart';
import 'models/member.dart';

// --- TABIT BRAND COLORS ---
const Color tabitBg = Color(0xFFF8F9FA);
const Color tabitWhite = Colors.white;
const Color tabitGreen = Color(0xFF27AE60);
const Color tabitOrange = Color(0xFFE67E22);
const Color tabitTextPrimary = Color(0xFF2D3436);
const Color tabitTextSecondary = Color(0xFF636E72);

// --- 1. GROUPS LIST SCREEN ---
class GroupsWireframe extends StatelessWidget {
  const GroupsWireframe({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: tabitBg,
      appBar: AppBar(
        title: const Text('Tabit', 
          style: TextStyle(color: tabitTextPrimary, fontWeight: FontWeight.w900, fontSize: 24)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () {
              Hive.box<Expense>('expenses_box').clear();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All expenses cleared!')),
              );
            },
            icon: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
          ),
          IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none, color: tabitTextPrimary)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.search, color: tabitTextPrimary)),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        itemCount: 1, // Focus on one group for this demo
        itemBuilder: (context, index) {
          return const GroupCard();
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        backgroundColor: tabitTextPrimary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Group', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class GroupCard extends StatelessWidget {
  const GroupCard({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupDetailWireframe())),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tabitWhite,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Row(
          children: [
            Container(
              width: 50, height: 50,
              decoration: BoxDecoration(color: tabitGreen.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.beach_access_outlined, color: tabitGreen),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Trip to Goa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, letterSpacing: -0.5)),
                  SizedBox(height: 4),
                  Text('Active just now', style: TextStyle(color: tabitTextSecondary, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

// --- 2. GROUP DETAIL SCREEN ---
class GroupDetailWireframe extends StatelessWidget {
  const GroupDetailWireframe({super.key});

  @override
  Widget build(BuildContext context) {
    const String demoGroupId = 'demo_group_1';

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: tabitBg,
        appBar: AppBar(
          backgroundColor: tabitWhite,
          elevation: 0,
          title: const Text('Trip to Goa', style: TextStyle(color: tabitTextPrimary, fontWeight: FontWeight.bold)),
          iconTheme: const IconThemeData(color: tabitTextPrimary),
          bottom: const TabBar(
            labelColor: tabitTextPrimary,
            unselectedLabelColor: tabitTextSecondary,
            indicatorColor: tabitTextPrimary,
            indicatorWeight: 3,
            tabs: [Tab(text: 'Expenses'), Tab(text: 'Balances')],
          ),
        ),
        body: TabBarView(
          children: [
            // --- TAB 1: EXPENSES LIST ---
            ValueListenableBuilder(
              valueListenable: Hive.box<Expense>('expenses_box').listenable(),
              builder: (context, Box<Expense> box, _) {
                final expenses = box.values.where((e) => e.groupId == demoGroupId).toList().reversed.toList();
                if (expenses.isEmpty) return const Center(child: Text("No expenses yet. Tap + to add one!"));

                return ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: expenses.length,
                  itemBuilder: (context, index) {
                    final exp = expenses[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: tabitWhite, borderRadius: BorderRadius.circular(16)),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(backgroundColor: tabitBg, child: Icon(Icons.receipt_outlined, color: tabitTextPrimary)),
                        title: Text(exp.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Paid by ${exp.payerMemberId}'),
                        trailing: Text('₹${exp.amount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      ),
                    );
                  },
                );
              },
            ),
            
            // --- TAB 2: DYNAMIC BALANCES ENGINE ---
            ValueListenableBuilder(
              valueListenable: Hive.box<Expense>('expenses_box').listenable(),
              builder: (context, Box<Expense> box, _) {
                // 1. Get Expenses and Members
                final expenses = box.values.where((e) => e.groupId == demoGroupId).toList();
                final members = ['Anand', 'Rahul', 'Sunil', 'Neha']; // Mock members for demo
                
                if (expenses.isEmpty) return const Center(child: Text("No data to calculate balances."));

                // 2. Calculate Totals
                double totalSpent = expenses.fold(0, (sum, e) => sum + e.amount);
                double sharePerPerson = totalSpent / members.length;

                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Text('Group Summary', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -1)),
                    const SizedBox(height: 8),
                    Text('Total: ₹${totalSpent.toStringAsFixed(0)} • Share: ₹${sharePerPerson.toStringAsFixed(0)}', 
                      style: const TextStyle(color: tabitTextSecondary, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    
                    ...members.map((name) {
                      // Calculate what THIS person paid
                      double paidByMe = expenses
                          .where((e) => e.payerMemberId == name)
                          .fold(0, (sum, e) => sum + e.amount);
                      
                      double balance = paidByMe - sharePerPerson;
                      bool isOwed = balance >= 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: tabitWhite, borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          children: [
                            CircleAvatar(backgroundColor: tabitBg, child: Text(name[0])),
                            const SizedBox(width: 12),
                            Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(isOwed ? 'is owed' : 'owes', 
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isOwed ? tabitGreen : tabitOrange)),
                                Text('₹${balance.abs().toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                              ],
                            )
                          ],
                        ),
                      );
                    }).toList(),
                    
                    const SizedBox(height: 30),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tabitTextPrimary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Settle Up', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    )
                  ],
                );
              },
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showAddExpenseSheet(context),
          backgroundColor: tabitTextPrimary,
          icon: const Icon(Icons.receipt_long, color: Colors.white),
          label: const Text('Add Expense', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  void _showAddExpenseSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddExpenseSheet(),
    );
  }
}

// --- 3. FUNCTIONAL ADD EXPENSE SHEET ---
class AddExpenseSheet extends StatefulWidget {
  const AddExpenseSheet({super.key});

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  String _selectedPayer = 'Anand'; // Using one of the mock names

  void _saveExpense() {
    final amount = double.tryParse(_amountController.text) ?? 0.0;
    final title = _titleController.text.trim();

    if (amount <= 0 || title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid amount and title')));
      return;
    }

    final newExpense = Expense(
      id: const Uuid().v4(),
      title: title,
      amount: amount,
      createdAt: DateTime.now(),
      groupId: 'demo_group_1',
      payerMemberId: _selectedPayer,
      participantMemberIds: [], 
    );

    Hive.box<Expense>('expenses_box').add(newExpense);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: tabitWhite, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      padding: EdgeInsets.only(top: 24, left: 24, right: 24, bottom: MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Add Expense', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -1)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                const Text('Amount', style: TextStyle(color: tabitTextSecondary, fontWeight: FontWeight.bold, fontSize: 12)),
                TextField(
                  controller: _amountController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: tabitTextPrimary),
                  decoration: const InputDecoration(prefixText: '₹', border: InputBorder.none, hintText: '0'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'What was this for?',
              prefixIcon: const Icon(Icons.edit_note),
              filled: true,
              fillColor: tabitBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Paid by', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: ['Anand', 'Rahul', 'Sunil', 'Neha'].map((name) {
                bool isSelected = _selectedPayer == name;
                return GestureDetector(
                  onTap: () => setState(() => _selectedPayer = name),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: isSelected ? tabitTextPrimary : tabitBg, borderRadius: BorderRadius.circular(20)),
                    alignment: Alignment.center,
                    child: Text(name, style: TextStyle(color: isSelected ? Colors.white : tabitTextSecondary, fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity, height: 56,
            child: ElevatedButton(
              onPressed: _saveExpense,
              style: ElevatedButton.styleFrom(backgroundColor: tabitGreen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
              child: const Text('Save Expense', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}
