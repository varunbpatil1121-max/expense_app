// lib/expense_item.dart

import 'package:flutter/material.dart';
import 'expense.dart';

IconData iconForCategory(Category category) {
  switch (category) {
    case Category.food:
      return Icons.fastfood;
    case Category.travel:
      return Icons.flight_takeoff;
    case Category.leisure:
      return Icons.movie;
    case Category.work:
      return Icons.work;
  }
}

class ExpenseItem extends StatelessWidget {
  const ExpenseItem(this.expense, {super.key});

  final Expense expense;

  IconData get categoryIcon => iconForCategory(expense.category);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              expense.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text('\$${expense.amount.toStringAsFixed(2)}'),
                const Spacer(),
                Row(
                  children: [
                    Icon(categoryIcon),
                    const SizedBox(width: 8),
                    Text(expense.formattedDate),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}