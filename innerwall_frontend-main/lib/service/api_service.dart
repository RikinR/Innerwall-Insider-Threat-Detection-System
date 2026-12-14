// ignore_for_file: avoid_print

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:innerwall_frontend/models/employee_model.dart';

class ApiService {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static String? token;
  static String? _currentUserEmail;

  static Future<bool> login(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'username': email,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        token = data['access_token'];
        _currentUserEmail = email;
        return true;
      }
      return false;
    } catch (e) {
      print('Login error: $e');
      return false;
    }
  }

  static Future<bool> register(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('Register error: $e');
      return false;
    }
  }

  static Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<List<Employee>> getAllEmployeesWithAggregatedData() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/employees/aggregated'),
        headers: _getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> employeesData = data['aggregated_data'] ?? [];
        
        // Also fetch prediction history for all employees
        Map<String, List<dynamic>> predictionHistory = {};
        try {
          final predictionResponse = await http.get(
            Uri.parse('$baseUrl/employees/history-all'),
            headers: _getHeaders(),
          );

          if (predictionResponse.statusCode == 200) {
            final predData = jsonDecode(predictionResponse.body);
            predictionHistory = Map<String, List<dynamic>>.from(
              predData['prediction_history_all'] ?? {},
            );
          }
        } catch (e) {
          print('Error fetching prediction history: $e');
        }

        // Transform to Employee objects
        final employees = <Employee>[];
        for (var emp in employeesData) {
          try {
            final userId = emp['user_id']?.toString() ?? 'unknown_${employees.length}';
            
            // Use user_id as name if no name field exists
            final name = emp['name']?.toString() ?? userId;
            final email = emp['email']?.toString() ?? '$userId@company.com';
            
            // Extract role from organization structure if available
            String role = 'Employee';
            if (emp['unique_roles'] != null) {
              role = emp['unique_roles'] == 1 ? 'Employee' : 'Multiple Roles';
            }
            
            String organization = 'Organization';
            if (emp['unique_business_units'] != null) {
              organization = 'Unit ${emp['unique_business_units']}';
            }

            // Parse start date safely
            DateTime employedDate;
            try {
              employedDate = DateTime.parse(emp['start_date']?.toString() ?? DateTime.now().toString());
            } catch (e) {
              employedDate = DateTime.now();
            }

            employees.add(Employee(
              userId: userId,
              name: name,
              email: email,
              role: role,
              organization: organization,
              status: 'active',
              employedDate: employedDate,
              avatarUrl: Employee.generateAvatarUrl(userId),
              aggregatedData: emp,
              predictionHistory: predictionHistory[userId] ?? [],
            ));
          } catch (e) {
            print('Error creating employee from data: $e');
          }
        }

        return employees;
      } else {
        print('Failed to fetch employees: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error fetching employees: $e');
      return [];
    }
  }

  static Future<Employee> getEmployeeDetails(String userId) async {
    try {
      Map<String, dynamic> aggregatedData = {};
      List<dynamic> predictionHistory = [];
      Map<String, dynamic> logonData = {};

      // Get aggregated data
      try {
        final aggResponse = await http.get(
          Uri.parse('$baseUrl/employee/$userId/aggregated'),
          headers: _getHeaders(),
        );

        if (aggResponse.statusCode == 200) {
          aggregatedData = jsonDecode(aggResponse.body);
        }
      } catch (e) {
        print('Error fetching aggregated data: $e');
      }

      // Get prediction history
      try {
        final historyResponse = await http.get(
          Uri.parse('$baseUrl/employee/$userId/history'),
          headers: _getHeaders(),
        );

        if (historyResponse.statusCode == 200) {
          final historyData = jsonDecode(historyResponse.body);
          predictionHistory = historyData['prediction_history'] ?? [];
        }
      } catch (e) {
        print('Error fetching prediction history: $e');
      }

      // Get logon data
      try {
        final logonResponse = await http.get(
          Uri.parse('$baseUrl/employee/$userId/logon'),
          headers: _getHeaders(),
        );

        if (logonResponse.statusCode == 200) {
          logonData = jsonDecode(logonResponse.body);
        }
      } catch (e) {
        print('Error fetching logon data: $e');
      }

      // Parse start date safely
      DateTime employedDate;
      try {
        final startDate = aggregatedData['start_date']?.toString();
        employedDate = startDate != null 
            ? DateTime.parse(startDate)
            : DateTime.now();
      } catch (e) {
        employedDate = DateTime.now();
      }

      // Use user_id as name if no name field exists
      final name = aggregatedData['name']?.toString() ?? userId;
      final email = aggregatedData['email']?.toString() ?? '$userId@company.com';
      
      // Extract role from organization structure if available
      String role = 'Employee';
      if (aggregatedData['unique_roles'] != null) {
        role = aggregatedData['unique_roles'] == 1 ? 'Employee' : 'Multiple Roles';
      }
      
      String organization = 'Organization';
      if (aggregatedData['unique_business_units'] != null) {
        organization = 'Unit ${aggregatedData['unique_business_units']}';
      }

      return Employee(
        userId: userId,
        name: name,
        email: email,
        role: role,
        organization: organization,
        status: 'active',
        employedDate: employedDate,
        avatarUrl: Employee.generateAvatarUrl(userId),
        aggregatedData: aggregatedData,
        predictionHistory: predictionHistory,
        logonData: logonData,
      );
    } catch (e) {
      print('Error fetching employee details: $e');
      return Employee(
        userId: userId,
        name: 'Unknown',
        email: '',
        role: '',
        organization: '',
        status: 'unknown',
        employedDate: DateTime.now(),
        avatarUrl: Employee.generateAvatarUrl(userId),
      );
    }
  }

  static String? get currentUserEmail => _currentUserEmail;

  static void clearAuth() {
    token = null;
    _currentUserEmail = null;
  }
}