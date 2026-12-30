import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/dashboard_data.dart';
import '../services/api_client.dart';

class AppProvider extends ChangeNotifier {
  AppProvider(
    this.api, {
    FlutterSecureStorage? storage,
    bool restoreSession = true,
  }) : _storage = storage ?? const FlutterSecureStorage() {
    if (restoreSession) _restoreSession();
  }

  final ApiClient api;
  final FlutterSecureStorage _storage;
  bool _isAuthenticated = false;
  bool _hasStarted = false;
  bool _isBusy = false;
  bool _isPreview = false;  
  String _contractorName = 'Contractor';
  String _contractorMobile = '';
  String? _error;
  ThemeMode _themeMode = ThemeMode.light;
  DashboardData? _dashboard;
  List<MonthlyAnalytics> _analytics = const [];
  bool _isLoadingAnalytics = false;
  List<Site> _sites = const [];
  Site? _selectedSite;

  bool get isAuthenticated => _isAuthenticated;
  bool get hasStarted => _hasStarted;
  bool get isBusy => _isBusy;
  bool get isPreview => _isPreview;
  String get contractorName => _contractorName;
  String get contractorMobile => _contractorMobile;
  String? get error => _error;
  ThemeMode get themeMode => _themeMode;
  DashboardData? get dashboard => _dashboard;
  List<MonthlyAnalytics> get analytics => _analytics;
  bool get isLoadingAnalytics => _isLoadingAnalytics;
  List<Site> get sites => _sites;
  Site? get selectedSite => _selectedSite;

  Future<void> _restoreSession() async {
    try {
      await api.restoreToken();
      final token = await _storage.read(key: 'buildpro_access_token');
      if (token != null) {
        _isAuthenticated = true;
        _hasStarted = true;
        _contractorName =
            await _storage.read(key: 'buildpro_contractor_name') ??
            'Contractor';
        _contractorMobile =
            await _storage.read(key: 'buildpro_contractor_mobile') ?? '';
        notifyListeners();
        await loadDashboard();
      }
    } catch (error) {
      _error = 'Unable to restore your saved session: $error';
      notifyListeners();
    }
  }

  void begin() {
    _hasStarted = true;
    _isPreview = false;
    _error = null;
    notifyListeners();
  }

  void openPreview() {
    _hasStarted = true;
    _isPreview = true;
    _isAuthenticated = false;
    _contractorName = 'Contractor';
    _contractorMobile = '';
    _sites = const [
      Site(
        id: 'preview-1',
        name: 'Riverside Residency',
        location: 'Sector 21, Noida',
        status: 'In Progress',
        progress: 0.68,
        budget: '₹45,00,000',
        deadline: '2027-04-15',
        client: 'Mehta Developers',
        latitude: 28.5844,
        longitude: 77.3340,
      ),
      Site(
        id: 'preview-2',
        name: 'Greenfield Villa',
        location: 'Greater Noida',
        status: 'In Progress',
        progress: 0.42,
        budget: '₹28,50,000',
        deadline: '2027-06-30',
        client: 'R.K. Estates',
        latitude: 28.4744,
        longitude: 77.5040,
      ),
      Site(
        id: 'preview-3',
        name: 'Central Market Complex',
        location: 'Ghaziabad',
        status: 'In Progress',
        progress: 0.85,
        budget: '₹72,00,000',
        deadline: '2027-02-20',
        client: 'Metro Retail Corp',
        latitude: 28.6692,
        longitude: 77.4538,
      ),
    ];
    _selectedSite = _sites.first;
    _error = null;
    notifyListeners();
  }

  Future<bool> signIn(String mobile, String password) async {
    return _authenticate('/api/auth/login', {
      'mobile': mobile,
      'password': password,
    });
  }

  Future<bool> register(String name, String mobile, String password) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await api.post(
        '/api/auth/register',
        body: {'name': name, 'mobile': mobile, 'password': password},
        authenticated: false,
      );
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Registration failed: $error';
    }
    _isBusy = false;
    notifyListeners();
    return false;
  }

  Future<bool> _authenticate(String path, Map<String, dynamic> body) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final response = await api.post(path, body: body, authenticated: false);
      final token = response['token'] as String?;
      if (token == null || token.isEmpty) {
        throw const ApiException('The server did not return an access token.');
      }
      final user = response['user'];
      _contractorName = user is Map<String, dynamic>
          ? (user['name'] as String? ?? body['name'] as String? ?? 'Contractor')
          : (body['name'] as String? ?? 'Contractor');
      _contractorMobile = user is Map<String, dynamic>
          ? (user['mobile'] as String? ?? body['mobile'] as String? ?? '')
          : (body['mobile'] as String? ?? '');
      await api.saveToken(token);
      await _storage.write(
        key: 'buildpro_contractor_name',
        value: _contractorName,
      );
      await _storage.write(
        key: 'buildpro_contractor_mobile',
        value: _contractorMobile,
      );
      _isAuthenticated = true;
      _isPreview = false;
      _hasStarted = true;
      _isBusy = false;
      notifyListeners();
      await loadDashboard();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Sign in failed: $error';
    }
    _isBusy = false;
    notifyListeners();
    return false;
  }

  Future<bool> requestPasswordReset(String mobile) async {
    _error = null;
    try {
      await api.post(
        '/api/auth/forgot-password',
        body: {'mobile': mobile},
        authenticated: false,
      );
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<void> signOut() async {
    await api.clearToken();
    await _storage.delete(key: 'buildpro_contractor_name');
    await _storage.delete(key: 'buildpro_contractor_mobile');
    _isAuthenticated = false;
    _isPreview = false;
    _hasStarted = true;
    _contractorMobile = '';
    _dashboard = null;
    _analytics = const [];
    _sites = const [];
    _selectedSite = null;
    _error = null;
    notifyListeners();
  }

  Future<void> loadDashboard() async {
    if (!_isAuthenticated) return;
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final response = await api.get('/api/dashboard');
      final data = (response['data'] as Map<String, dynamic>?) ?? response;
      _dashboard = DashboardData.fromJson(data);
      final sites = (data['sites'] as List<dynamic>?) ?? [];
      _sites = sites
          .whereType<Map<String, dynamic>>()
          .map(Site.fromJson)
          .toList();
      if (_sites.isEmpty) {
        _selectedSite = null;
      } else if (_selectedSite == null ||
          !_sites.any((site) => site.id == _selectedSite!.id)) {
        _selectedSite = _sites.first;
      } else {
        _selectedSite = _sites.firstWhere(
          (site) => site.id == _selectedSite!.id,
        );
      }
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Could not load dashboard: $error';
    }
    _isBusy = false;
    notifyListeners();
  }

  Future<void> loadAnalytics() async {
    if (!_isAuthenticated) return;
    _isLoadingAnalytics = true;
    _error = null;
    notifyListeners();
    try {
      final response = await api.get('/api/analytics');
      final data = (response['data'] as Map<String, dynamic>?) ?? response;
      final months = data['months'] as List<dynamic>? ?? [];
      _analytics = months
          .whereType<Map<String, dynamic>>()
          .map(MonthlyAnalytics.fromJson)
          .toList();
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Could not load analytics: $error';
    }
    _isLoadingAnalytics = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> loadModule(String slug) async {
    try {
      return await api.get('/api/modules/$slug');
    } on ApiException catch (error) {
      _error = error.message;
    }
    notifyListeners();
    return null;
  }

  Future<bool> createModuleRecord(
    String slug,
    Map<String, dynamic> record,
  ) async {
    _error = null;
    try {
      await api.post('/api/modules/$slug', body: record);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<bool> updateModuleRecord(
    String slug,
    Object id,
    Map<String, dynamic> record,
  ) async {
    _error = null;
    try {
      await api.put('/api/modules/$slug/$id', body: record);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<bool> deleteModuleRecord(String slug, Object id) async {
    _error = null;
    try {
      await api.delete('/api/modules/$slug/$id');
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    }
    notifyListeners();
    return false;
  }

  void updateDisplayName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _contractorName = trimmed;
    notifyListeners();
  }

  void selectSite(Site? site) {
    _selectedSite = site;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
