import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class User {
  final String id;
  final String username;
  final String email;
  final String? role;
  final String token;

  User({
    required this.id,
    required this.username,
    required this.email,
    this.role,
    required this.token,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['_id'] ?? '',
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      role: json['role'],
      token: json['token'] ?? '',
    );
  }
}

class AuthProvider with ChangeNotifier {
  User? _user;
  String? _token;
  
  User? get user => _user;
  String? get token => _token;
  bool get isAuth => _token != null;
  bool get isAdmin => _user?.role == 'admin';
  bool get isGuide => _user?.role == 'guide';

  // Load token from shared preferences
  Future<bool> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey('userData')) {
      return false;
    }

    try {
      final userData = prefs.getString('userData');
      if (userData == null) return false;
      
      final extractedUserData = User.fromJson(json.decode(userData));
      
      _user = extractedUserData;
      _token = extractedUserData.token;
      notifyListeners();
      return true;
    } catch (error) {
      return false;
    }
  }

  // Login
  Future<void> login(String email, String password) async {
    // This would be your API call to login
    // For now, we'll just create a dummy user
    _user = User(
      id: '1',
      username: email.split('@')[0],
      email: email,
      role: email.contains('admin') ? 'admin' : 'user',
      token: 'dummy_token_${DateTime.now().millisecondsSinceEpoch}',
    );
    _token = _user!.token;
    
    // Save to shared preferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userData', json.encode({
      '_id': _user!.id,
      'username': _user!.username,
      'email': _user!.email,
      'role': _user!.role,
      'token': _user!.token,
    }));
    
    notifyListeners();
  }

  // Logout
  Future<void> logout() async {
    _user = null;
    _token = null;
    
    // Clear shared preferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    
    notifyListeners();
  }
}
