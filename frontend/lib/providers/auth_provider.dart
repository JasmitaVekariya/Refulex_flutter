import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider with ChangeNotifier {
  User? _user;
  String? _token;
  bool _isLoading = false;

  User? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _user != null && _token != null;
  bool get isLoading => _isLoading;

  final AuthService _authService = AuthService();

  Future<void> checkAuthStatus() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      
      if (token != null) {
        _token = token;
        
        // Verify token with backend
        final isValid = await _verifyToken(token);
        
        if (isValid) {
          // Load user data from stored preferences
          _user = User.fromJson({
            'id': prefs.getString('user_id') ?? '',
            'name': prefs.getString('user_name') ?? '',
            'email': prefs.getString('user_email') ?? '',
            'role': prefs.getString('user_role') ?? 'customer',
            'lat': prefs.getDouble('user_lat') ?? 0.0,
            'lng': prefs.getDouble('user_lng') ?? 0.0,
          });
          print('AuthProvider: Auto-login successful for ${_user?.email}');
        } else {
          // Token is invalid, clear stored data
          print('AuthProvider: Token invalid, clearing stored data');
          await _clearStoredData();
        }
      }
    } catch (e) {
      print('Error checking auth status: $e');
      await _clearStoredData();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> _verifyToken(String token) async {
    try {
      final response = await _authService.verifyToken(token);
      return response['success'] ?? false;
    } catch (e) {
      print('Error verifying token: $e');
      return false;
    }
  }

  Future<void> _clearStoredData() async {
    _user = null;
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();

    try {
      print('AuthProvider: Starting login for $email');
      final response = await _authService.login(email, password);
      print('AuthProvider: Login response: $response');
      
      if (response['success']) {
        print('AuthProvider: Login successful, saving user data');
        _user = User.fromJson(response['user']);
        _token = response['token'];
        
        // Save to shared preferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', _token!);
        await prefs.setString('user_id', _user!.id);
        await prefs.setString('user_name', _user!.name);
        await prefs.setString('user_email', _user!.email);
        await prefs.setString('user_role', _user!.role);
        await prefs.setDouble('user_lat', _user!.lat);
        await prefs.setDouble('user_lng', _user!.lng);
        
        print('AuthProvider: User data saved successfully');
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        print('AuthProvider: Login failed: ${response['message']}');
      }
    } catch (e) {
      print('AuthProvider: Login error: $e');
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> register(String name, String email, String password, String role) async {
    _isLoading = true;
    notifyListeners();

    try {
      print('AuthProvider: Starting registration for $email');
      final response = await _authService.register(name, email, password, role);
      print('AuthProvider: Registration response: $response');
      
      if (response['success']) {
        print('AuthProvider: Registration successful, saving user data');
        _user = User.fromJson(response['user']);
        _token = response['token'];
        
        // Save to shared preferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', _token!);
        await prefs.setString('user_id', _user!.id);
        await prefs.setString('user_name', _user!.name);
        await prefs.setString('user_email', _user!.email);
        await prefs.setString('user_role', _user!.role);
        await prefs.setDouble('user_lat', _user!.lat);
        await prefs.setDouble('user_lng', _user!.lng);
        
        print('AuthProvider: User data saved successfully');
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        print('AuthProvider: Registration failed: ${response['message']}');
      }
    } catch (e) {
      print('AuthProvider: Register error: $e');
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> logout() async {
    _user = null;
    _token = null;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    
    notifyListeners();
  }

  void updateUser(Map<String, dynamic> userData) {
    _user = User.fromJson(userData);
    
    // Update shared preferences
    SharedPreferences.getInstance().then((prefs) async {
      await prefs.setString('user_name', _user!.name);
      await prefs.setString('user_email', _user!.email);
      await prefs.setDouble('user_lat', _user!.lat);
      await prefs.setDouble('user_lng', _user!.lng);
    });
    
    notifyListeners();
  }

  void updateUserLocation(double lat, double lng) {
    if (_user != null) {
      _user = User(
        id: _user!.id,
        name: _user!.name,
        email: _user!.email,
        role: _user!.role,
        lat: lat,
        lng: lng,
      );
      
      // Update shared preferences
      SharedPreferences.getInstance().then((prefs) async {
        await prefs.setDouble('user_lat', lat);
        await prefs.setDouble('user_lng', lng);
      });
      
      notifyListeners();
    }
  }

  Future<void> refreshUserData() async {
    if (_token == null) return;
    
    try {
      print('AuthProvider: Refreshing user data from backend');
      final response = await _authService.getUserProfile(_token!);
      
      if (response['success']) {
        _user = User.fromJson(response['user']);
        
        // Update shared preferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_name', _user!.name);
        await prefs.setString('user_email', _user!.email);
        await prefs.setDouble('user_lat', _user!.lat);
        await prefs.setDouble('user_lng', _user!.lng);
        
        print('AuthProvider: User data refreshed successfully');
        notifyListeners();
      }
    } catch (e) {
      print('AuthProvider: Error refreshing user data: $e');
    }
  }
}
