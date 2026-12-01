// lib/expense_api.dart

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'expense.dart';

// Talks to the Express server in server/, which stores expenses in MongoDB.
//
// Override the address with:
//   flutter run --dart-define=API_URL=http://192.168.1.20:3000
class ExpenseApi {
  ExpenseApi({String? baseUrl}) : baseUrl = baseUrl ?? _defaultBaseUrl();

  final String baseUrl;

  static String _defaultBaseUrl() {
    const fromEnv = String.fromEnvironment('API_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    // The Android emulator reaches the host computer at 10.0.2.2
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static const _timeout = Duration(seconds: 10);
  static const _jsonHeaders = {'Content-Type': 'application/json'};

  // A relative baseUrl such as "/api" (used on Kubernetes, where nginx
  // forwards /api to the server) is resolved against the page's address.
  // Absolute URLs like http://localhost:3000 are returned unchanged.
  Uri _expenseUri([String? id]) => Uri.base.resolve(
        id == null ? '$baseUrl/expenses' : '$baseUrl/expenses/$id',
      );

  Future<List<Expense>> fetchAll() async {
    await _uploadOldLocalExpenses();
    final response = await http.get(_expenseUri()).timeout(_timeout);
    _check(response);
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((item) => Expense.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  // Creates the expense, or replaces it if the id already exists
  Future<void> save(Expense expense) async {
    final response = await http
        .put(
          _expenseUri(expense.id),
          headers: _jsonHeaders,
          body: jsonEncode(expense.toMap()),
        )
        .timeout(_timeout);
    _check(response);
  }

  Future<void> delete(Expense expense) async {
    final response = await http
        .delete(_expenseUri(expense.id))
        .timeout(_timeout);
    // 404 means it's already gone, which is what we wanted
    if (response.statusCode == 404) return;
    _check(response);
  }

  // Earlier versions saved expenses on the device. Send them to the
  // server once, then clear them, so nothing is lost after updating.
  Future<void> _uploadOldLocalExpenses() async {
    const key = 'expenses';
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(key);
    if (json == null) return;

    final list = jsonDecode(json) as List<dynamic>;
    for (final item in list) {
      await save(Expense.fromMap(item as Map<String, dynamic>));
    }
    await prefs.remove(key);
  }

  void _check(http.Response response) {
    if (response.statusCode >= 400) {
      throw ExpenseApiException(
        'Server returned ${response.statusCode}: ${response.body}',
      );
    }
  }
}

class ExpenseApiException implements Exception {
  ExpenseApiException(this.message);
  final String message;

  @override
  String toString() => message;
}
