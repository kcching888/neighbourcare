import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores per-user personalized settings across NeighbourCare.
///
/// Settings are only persisted for signed-in users (synced to Supabase's
/// `user_preferences` table and cached locally in `SharedPreferences` for fast
/// startup). Signed-out users see clean defaults.
class UserPreferencesService extends ChangeNotifier {
  static const String _cachePrefix = 'user_prefs_v1_';

  StreamSubscription<AuthState>? _authSub;
  String? _loadedUserId;
  bool _isLoading = false;

  Map<String, dynamic> _global = {};
  Map<String, dynamic> _groceries = {};
  Map<String, dynamic> _weather = {};
  Map<String, dynamic> _traffic = {};
  Map<String, dynamic> _dining = {};
  Map<String, dynamic> _jobs = {};
  Map<String, dynamic> _housing = {};
  Map<String, dynamic> _community = {};

  UserPreferencesService() {
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final user = data.session?.user;
      if (user == null) {
        _clearMemory();
      } else if (user.id != _loadedUserId) {
        _loadForUser(user.id);
      }
    });

    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser != null) {
      _loadForUser(currentUser.id);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  bool get isSignedIn => Supabase.instance.client.auth.currentUser != null;
  bool get isLoading => _isLoading;

  // --- Groceries getters ---
  List<String> get favoriteStores => _stringList(_groceries['favoriteStores']);
  List<String> get watchlistKeywords =>
      _stringList(_groceries['watchlistKeywords']);
  List<String> get bookmarkedDealKeys =>
      _stringList(_groceries['bookmarkedDealKeys']);
  bool get groceriesVerifiedOnly => _groceries['verifiedOnly'] == true;
  bool get groceriesHideExpired => _groceries['hideExpired'] != false;
  bool get groceriesGroupByStore => _groceries['groupByStore'] == true;
  String get groceriesDefaultSort =>
      (_groceries['defaultSort'] as String?) ?? 'best';
  double? get groceriesMaxPrice {
    final val = _groceries['maxPrice'];
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '');
  }

  // --- Weather getters ---
  bool get weatherUseFahrenheit => _weather['useFahrenheit'] == true;
  bool get weatherUseMph => _weather['useMph'] == true;

  // --- Traffic getters ---
  String get trafficDefaultViewMode =>
      (_traffic['defaultViewMode'] as String?) ?? 'list';
  bool get trafficShowRoadConditions => _traffic['showRoadConditions'] != false;
  String get trafficDefaultQuadrant =>
      (_traffic['defaultQuadrant'] as String?) ?? 'All';
  List<String> get trafficFavoriteRoads =>
      _stringList(_traffic['favoriteRoads']);
  List<String> get trafficPinnedCameraIds =>
      _stringList(_traffic['pinnedCameraIds']);

  // --- Dining getters ---
  List<String> get diningKeywords => _stringList(_dining['keywords']);
  List<String> get diningSavedLinks => _stringList(_dining['savedLinks']);

  // --- Community getters ---
  int get defaultForumTab => (_community['defaultForumTab'] as int?) ?? 0;

  static String dealKey(String store, String item, String units) {
    return '${store.trim().toLowerCase()}|${item.trim().toLowerCase()}|${units.trim().toLowerCase()}';
  }

  List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  void _clearMemory() {
    _loadedUserId = null;
    _global = {};
    _groceries = {};
    _weather = {};
    _traffic = {};
    _dining = {};
    _jobs = {};
    _housing = {};
    _community = {};
    notifyListeners();
  }

  Future<void> _loadForUser(String userId) async {
    _loadedUserId = userId;
    _isLoading = true;
    notifyListeners();

    // 1. Instant local cache load.
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('$_cachePrefix$userId');
      if (cached != null && cached.isNotEmpty) {
        final map = jsonDecode(cached);
        if (map is Map<String, dynamic>) {
          _applyMap(map);
          notifyListeners();
        }
      }
    } catch (_) {
      // Ignore cache read failures.
    }

    // 2. Refresh from Supabase.
    try {
      final row = await Supabase.instance.client
          .from('user_preferences')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (row != null && _loadedUserId == userId) {
        _applyMap(row);
        await _saveLocalCache(userId);
      }
    } catch (e) {
      if (kDebugMode) {
        print('UserPreferencesService load error: $e');
      }
    } finally {
      if (_loadedUserId == userId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void _applyMap(Map<String, dynamic> map) {
    Map<String, dynamic> asMap(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

    _global = asMap(map['global']);
    _groceries = asMap(map['groceries']);
    _weather = asMap(map['weather']);
    _traffic = asMap(map['traffic']);
    _dining = asMap(map['dining']);
    _jobs = asMap(map['jobs']);
    _housing = asMap(map['housing']);
    _community = asMap(map['community']);
  }

  Future<void> _saveLocalCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_cachePrefix$userId',
        jsonEncode({
          'global': _global,
          'groceries': _groceries,
          'weather': _weather,
          'traffic': _traffic,
          'dining': _dining,
          'jobs': _jobs,
          'housing': _housing,
          'community': _community,
        }),
      );
    } catch (_) {
      // Ignore cache write failures.
    }
  }

  Future<void> _persist() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    notifyListeners();
    await _saveLocalCache(user.id);

    try {
      await Supabase.instance.client.from('user_preferences').upsert({
        'user_id': user.id,
        'global': _global,
        'groceries': _groceries,
        'weather': _weather,
        'traffic': _traffic,
        'dining': _dining,
        'jobs': _jobs,
        'housing': _housing,
        'community': _community,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      if (kDebugMode) {
        print('UserPreferencesService save error: $e');
      }
    }
  }

  // --- Groceries mutators ---
  Future<void> updateGroceries(Map<String, dynamic> patch) async {
    if (!isSignedIn) return;
    _groceries = {..._groceries, ...patch};
    await _persist();
  }

  Future<void> toggleFavoriteStore(String store) async {
    if (!isSignedIn) return;
    final list = List<String>.of(favoriteStores);
    if (list.contains(store)) {
      list.remove(store);
    } else {
      list.add(store);
    }
    await updateGroceries({'favoriteStores': list});
  }

  Future<void> addWatchlistKeyword(String keyword) async {
    if (!isSignedIn) return;
    final clean = keyword.trim();
    if (clean.isEmpty) return;
    final list = List<String>.of(watchlistKeywords);
    if (!list.any((k) => k.toLowerCase() == clean.toLowerCase())) {
      list.add(clean);
      await updateGroceries({'watchlistKeywords': list});
    }
  }

  Future<void> removeWatchlistKeyword(String keyword) async {
    if (!isSignedIn) return;
    final list = List<String>.of(watchlistKeywords)
      ..removeWhere((k) => k.toLowerCase() == keyword.toLowerCase());
    await updateGroceries({'watchlistKeywords': list});
  }

  Future<void> toggleBookmarkedDeal(String key) async {
    if (!isSignedIn) return;
    final list = List<String>.of(bookmarkedDealKeys);
    if (list.contains(key)) {
      list.remove(key);
    } else {
      list.add(key);
    }
    await updateGroceries({'bookmarkedDealKeys': list});
  }

  // --- Weather / Traffic / Dining / Community mutators ---
  Future<void> updateWeather(Map<String, dynamic> patch) async {
    if (!isSignedIn) return;
    _weather = {..._weather, ...patch};
    await _persist();
  }

  Future<void> updateTraffic(Map<String, dynamic> patch) async {
    if (!isSignedIn) return;
    _traffic = {..._traffic, ...patch};
    await _persist();
  }

  Future<void> updateDining(Map<String, dynamic> patch) async {
    if (!isSignedIn) return;
    _dining = {..._dining, ...patch};
    await _persist();
  }

  Future<void> updateCommunity(Map<String, dynamic> patch) async {
    if (!isSignedIn) return;
    _community = {..._community, ...patch};
    await _persist();
  }
}
