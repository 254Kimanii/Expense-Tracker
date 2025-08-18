import 'package:expense_tracker_app/expense.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final expenseController = TextEditingController();
  final incomeController = TextEditingController();
  final List<String> categories = [
    'Food',
    'Transport',
    'Entertainment',
    'Other',
  ];
  String _selectedCategory = 'Food';
  String? _activeInput; // 'expense', 'income', or null

  late Box<Expense> expenseBox;

  @override
  void initState() {
    super.initState();
    expenseBox = Hive.box<Expense>('MyExpense');
  }

  double totalIncome() {
    return expenseBox.values
        .where((e) => e.amount > 0)
        .fold(0, (sum, e) => sum + e.amount);
  }

  String formatDate(DateTime date) {
    return DateFormat('dd MMM yyyy').format(date);
  }

  double totalExpenses() {
    return expenseBox.values
        .where((e) => e.amount < 0)
        .fold(0, (sum, e) => sum + e.amount.abs());
  }

  double totalBalance() {
    return expenseBox.values.fold(0, (sum, e) => sum + e.amount);
  }

  void addExpense(String category, double amount) {
    if (amount <= 0) return;
    final expense = Expense()
      ..createdDate = DateTime.now()
      ..category = category
      ..amount = -amount.abs();
    expenseBox.add(expense);
    setState(() {});
  }

  void addIncome(double amount, DateTime date) {
    if (amount <= 0) return;
    final income = Expense()
      ..createdDate = date
      ..category = 'Income'
      ..amount = amount.abs();
    expenseBox.add(income);
    setState(() {});
  }

  Widget summaryBox(String label, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 16)),
          Text(
            'KSH.${value.toStringAsFixed(2)}',
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildAddTransactionField({
    required String hint,
    required TextEditingController controller,
    required void Function(double) onSubmit,
    List<String>? categories,
    String? selectedCategory,
    void Function(String)? onCategoryChanged,
  }) {
    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: hint,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () {
                        final value = double.tryParse(controller.text.trim());
                        if (value != null && value > 0) {
                          onSubmit(value);
                          controller.clear();
                          setState(() => _activeInput = null);
                        }
                      },
                      icon: const Icon(Icons.check, color: Colors.green),
                    ),
                    IconButton(
                      onPressed: () {
                        controller.clear();
                        setState(() => _activeInput = null);
                      },
                      icon: const Icon(Icons.clear, color: Colors.red),
                    ),
                    if (categories != null && selectedCategory != null)
                      DropdownButton<String>(
                        value: selectedCategory,
                        items: categories
                            .map(
                              (cat) =>
                                  DropdownMenuItem(value: cat, child: Text(cat)),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) onCategoryChanged?.call(value);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildExpenseTile(int index) {
    final expense = expenseBox.getAt(index)!;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Slidable(
        endActionPane: ActionPane(
          motion: const BehindMotion(),
          children: [
            SlidableAction(
              onPressed: (context) {
                final deletedExpense = expense;
                final deletedIndex = index;

                expenseBox.deleteAt(index);
                setState(() {});

                final messenger = ScaffoldMessenger.of(context);
                final controller = messenger.showSnackBar(
                  SnackBar(
                    content: const Text('Amount deleted'),
                    duration: const Duration(seconds: 5),
                    behavior: SnackBarBehavior.floating,
                    action: SnackBarAction(
                      label: 'Undo',
                      onPressed: () {
                        final tempList = expenseBox.values.toList();
                        tempList.insert(deletedIndex, deletedExpense);
                        expenseBox.clear();
                        expenseBox.addAll(tempList);
                        setState(() {});
                      },
                    ),
                  ),
                );

                Future.delayed(const Duration(seconds: 5), () {
                  if (mounted) controller.close();
                });
              },
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              icon: Icons.delete,
              label: 'Delete',
            ),
          ],
        ),
        child: ListTile(
          title: Text(expense.category),
          subtitle: Text(formatDate(expense.createdDate)),
          trailing: Text(
            'Ksh${expense.amount.toStringAsFixed(2)}',
            style: TextStyle(
              color: expense.amount < 0 ? Colors.red : Colors.green,
            ),
          ),
        ),
      ),
    );
  }

  List<PieChartSectionData> getExpensePieSections() {
    final categoryTotals = <String, double>{};
    for (var cat in categories) {
      categoryTotals[cat] = 0;
    }

    for (var e in expenseBox.values.where((e) => e.amount < 0)) {
      categoryTotals[e.category] =
          (categoryTotals[e.category] ?? 0) + e.amount.abs();
    }

    final total = totalExpenses();
    if (total == 0) return [];

    final colors = [Colors.orange, Colors.blue, Colors.purple, Colors.brown];

    return categories.asMap().entries.map((entry) {
      final idx = entry.key;
      final cat = entry.value;
      final value = categoryTotals[cat] ?? 0;
      final percentage = (value / total) * 100;

      return PieChartSectionData(
        color: colors[idx],
        value: value,
        title: '${percentage.toStringAsFixed(1)}%',
        radius: 50,
        titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
      );
    }).toList();
  }

  Widget buildLegend() {
    final colors = [Colors.orange, Colors.blue, Colors.purple, Colors.brown];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: categories.asMap().entries.map((entry) {
        final idx = entry.key;
        final cat = entry.value;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                color: colors[idx],
              ),
              const SizedBox(width: 6),
              Text(cat),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              // Summary Cards
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Column(
                    children: [
                      summaryBox("Total Income", totalIncome(), Colors.green),
                      summaryBox("Total Expenses", totalExpenses(), Colors.red),
                      summaryBox(
                        'Balance',
                        totalBalance(),
                        totalBalance() >= 0 ? Colors.blue : Colors.orange,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Charts Section
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: [
                      const Text(
                        'Expense Analysis',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 220,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              // Bar Chart
                              SizedBox(
                                width: 300,
                                child: BarChart(
                                  BarChartData(
                                    barGroups: [
                                      BarChartGroupData(
                                        x: 0,
                                        barRods: [
                                          BarChartRodData(
                                            toY: totalIncome(),
                                            color: Colors.green,
                                            width: 20,
                                          ),
                                          BarChartRodData(
                                            toY: totalExpenses(),
                                            color: Colors.red,
                                            width: 20,
                                          ),
                                        ],
                                      ),
                                    ],
                                    titlesData: FlTitlesData(
                                      bottomTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          getTitlesWidget: (value, meta) {
                                            if (value == 0) {
                                              return const Padding(
                                                padding: EdgeInsets.only(top: 8.0),
                                                child: Text('Income vs Expenses'),
                                              );
                                            }
                                            return const SizedBox();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 16),

                              // Pie Chart with Legend
                              SizedBox(
                                width: 300,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: PieChart(
                                        PieChartData(
                                          sections: getExpensePieSections(),
                                          centerSpaceRadius: 40,
                                          sectionsSpace: 2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    buildLegend(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Transactions List
              Card(
                elevation: 2,
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text(
                        'Recent Transactions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        itemCount: expenseBox.length,
                        itemBuilder: (context, index) => buildExpenseTile(index),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Input Section
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: [
                      const Text(
                        'Add Transaction',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        value: _selectedCategory,
                        items: categories.map((cat) {
                          return DropdownMenuItem<String>(
                            value: cat,
                            child: Text(cat),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedCategory = value);
                          }
                        },
                      ),

                      if (_activeInput == 'expense')
                        buildAddTransactionField(
                          hint: 'Enter expense amount',
                          controller: expenseController,
                          onSubmit: (amount) => addExpense(_selectedCategory, amount),
                          categories: categories,
                          selectedCategory: _selectedCategory,
                          onCategoryChanged: (val) =>
                              setState(() => _selectedCategory = val),
                        ),

                      if (_activeInput == 'income')
                        buildAddTransactionField(
                          hint: 'Enter income amount',
                          controller: incomeController,
                          onSubmit: (income) => addIncome(income, DateTime.now()),
                        ),

                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            ),
                            onPressed: () => setState(() => _activeInput = 'expense'),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.remove, color: Colors.white),
                                SizedBox(width: 4),
                                Text('Expense', style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            ),
                            onPressed: () => setState(() => _activeInput = 'income'),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add, color: Colors.white),
                                SizedBox(width: 4),
                                Text('Income', style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
