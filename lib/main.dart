// lib/main.dart

import 'package:flutter/material.dart';
import 'expense.dart';
import 'expense_api.dart';
import 'expense_item.dart';
import 'new_expense.dart';

final ColorScheme kColorScheme = ColorScheme.fromSeed(
  seedColor: const Color.fromARGB(255, 96, 59, 181),
);

final ColorScheme kDarkColorScheme = ColorScheme.fromSeed(
  brightness: Brightness.dark,
  seedColor: const Color.fromARGB(255, 5, 99, 125),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      darkTheme: ThemeData.dark().copyWith(
        colorScheme: kDarkColorScheme,
        cardTheme: const CardThemeData(
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
      ),
      theme: ThemeData().copyWith(
        colorScheme: kColorScheme,
        appBarTheme: const AppBarTheme().copyWith(
          backgroundColor: kColorScheme.primary,
          foregroundColor: kColorScheme.onPrimary,
        ),
        cardTheme: const CardThemeData(
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kColorScheme.primaryContainer,
          ),
        ),
        textTheme: ThemeData().textTheme.copyWith(
          titleLarge: TextStyle(
            fontWeight: FontWeight.bold,
            color: kColorScheme.onSecondaryContainer,
            fontSize: 16,
          ),
        ),
      ),
      themeMode: ThemeMode.system,
      home: const ExpensesScreen(),
    ),
  );
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final ExpenseApi _api = ExpenseApi();
  List<Expense> _registeredExpenses = [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  // Loads expenses from the server
  Future<void> _loadExpenses() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final expenses = await _api.fetchAll();
      if (!mounted) return;
      setState(() {
        _registeredExpenses = expenses;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not reach the server at ${_api.baseUrl}.';
        _isLoading = false;
      });
    }
  }

  // Updates the list right away (newest first), then sends the change to the
  // server. If the server call fails, the change is rolled back.
  Future<void> _updateExpenses(
    void Function(List<Expense>) change,
    void Function(List<Expense>) undo,
    Future<void> Function() sync,
  ) async {
    setState(() {
      change(_registeredExpenses);
      _registeredExpenses.sort((a, b) => b.date.compareTo(a.date));
    });
    try {
      await sync();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        undo(_registeredExpenses);
        _registeredExpenses.sort((a, b) => b.date.compareTo(a.date));
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Check the server.')),
      );
    }
  }

  // Function to open the bottom sheet modal for adding a new expense
  void _openAddExpenseOverlay() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return NewExpense(onAddExpense: _addExpense);
      },
    );
  }

  // Function that adds the new expense and saves it on the server
  void _addExpense(Expense expense) {
    _updateExpenses(
      (list) => list.add(expense),
      (list) => list.remove(expense),
      () => _api.save(expense),
    );
  }

  void _removeExpense(Expense expense) {
    _updateExpenses(
      (list) => list.remove(expense),
      (list) => list.add(expense),
      () => _api.delete(expense),
    );

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: const Text('Expense deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _addExpense(expense),
        ),
      ),
    );
  }

  double _categoryTotal(Category category) => _registeredExpenses
      .where((e) => e.category == category)
      .fold(0.0, (sum, e) => sum + e.amount);

  double get _maxCategoryTotal => Category.values
      .map(_categoryTotal)
      .fold(0.0, (max, total) => total > max ? total : max);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter ExpenseTracker'),
        actions: [
          IconButton(
            onPressed: _openAddExpenseOverlay, // Opens the add expense form
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            width: double.infinity,
            height: 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                ],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
            child: Row(
              children: [
                for (final category in Category.values)
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: ChartBar(
                            fill: _maxCategoryTotal == 0
                                ? 0
                                : _categoryTotal(category) / _maxCategoryTotal,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Icon(iconForCategory(category)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadExpenses,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _registeredExpenses.isEmpty
                ? const Center(
                    child: Text('No expenses found. Start adding some!'),
                  )
                : ListView.builder(
                    itemCount: _registeredExpenses.length,
                    itemBuilder: (ctx, index) => Dismissible(
                      key: ValueKey(_registeredExpenses[index].id),
                      background: Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.error.withValues(alpha: 0.75),
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onDismissed: (direction) {
                        _removeExpense(_registeredExpenses[index]);
                      },
                      child: ExpenseItem(_registeredExpenses[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class ChartBar extends StatelessWidget {
  const ChartBar({super.key, required this.fill});

  final double fill;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: FractionallySizedBox(
        alignment: Alignment.bottomCenter,
        // Without widthFactor the bar may shrink to 0 width (an empty
        // DecoratedBox takes the smallest size it's allowed)
        widthFactor: 1,
        heightFactor: fill,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.rectangle,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.65),
          ),
        ),
      ),
    );
  }
}
