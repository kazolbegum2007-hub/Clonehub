import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// HTTP/JSON client for the Patti Circle Node.js backend.
///
/// Singleton: [ApiClient.instance]. All wrappers return the decoded JSON
/// map and throw [Exception] with the server's `error` string on non-2xx.
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  // Real phone: the Node server runs in Termux on the SAME phone, so
  // localhost is correct. 10.0.2.2 is Android-emulator-only and fails
  // on a real device with "Software caused connection abort (errno 103)".
  String baseUrl = 'http://127.0.0.1:3000';
  String? token;
  Map<String, dynamic>? currentUser;

  bool get isLoggedIn => token != null && currentUser != null;

  /// Loads saved base URL + token, then restores the user via GET /api/me.
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('base_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      baseUrl = savedUrl;
    }
    token = prefs.getString('token');
    if (token != null) {
      try {
        final data = await me();
        currentUser = data['user'] as Map<String, dynamic>?;
      } catch (_) {
        // Saved token is stale/invalid — clear it so the user lands on auth.
        token = null;
        currentUser = null;
        await prefs.remove('token');
      }
    }
  }

  Future<void> setBaseUrl(String url) async {
    baseUrl = url.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('base_url', baseUrl);
  }

  Future<void> saveToken(String t) async {
    token = t;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', t);
  }

  Future<void> logout() async {
    token = null;
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  dynamic _decode(http.Response res) {
    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      decoded = <String, dynamic>{};
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = decoded is Map<String, dynamic>
          ? (decoded['error']?.toString() ?? 'HTTP ${res.statusCode}')
          : 'HTTP ${res.statusCode}';
      throw Exception(msg);
    }
    return decoded;
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final res = await http.get(Uri.parse('$baseUrl$path'), headers: _headers);
    final decoded = _decode(res);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }

  Future<Map<String, dynamic>> postJson(
      String path, Map<String, dynamic> body) async {
    final res = await http.post(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    final decoded = _decode(res);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }

  void _storeAuth(Map<String, dynamic> data) {
    final t = data['token']?.toString();
    if (t != null) {
      // saveToken is async; fire and forget is fine here — token is also
      // set synchronously below via the field assignment.
      token = t;
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString('token', t));
    }
    final user = data['user'];
    if (user is Map<String, dynamic>) {
      currentUser = user;
    }
  }

  // ---------------------------------------------------------------- auth

  Future<Map<String, dynamic>> health() => getJson('/api/health');

  Future<Map<String, dynamic>> login(String id, String pw) async {
    final data = await postJson(
        '/api/auth/login', <String, dynamic>{'username': id, 'password': pw});
    _storeAuth(data);
    return data;
  }

  Future<Map<String, dynamic>> register(String u, String pw,
      {String? phone, String? code}) async {
    final body = <String, dynamic>{'username': u, 'password': pw};
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    if (code != null && code.isNotEmpty) body['referralCode'] = code;
    final data = await postJson('/api/auth/register', body);
    _storeAuth(data);
    return data;
  }

  Future<Map<String, dynamic>> guest() async {
    final data = await postJson('/api/auth/guest', <String, dynamic>{});
    _storeAuth(data);
    return data;
  }

  Future<Map<String, dynamic>> bind(String u, String pw,
      {String? phone}) async {
    final body = <String, dynamic>{'username': u, 'password': pw};
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    final data = await postJson('/api/auth/bind', body);
    final user = data['user'];
    if (user is Map<String, dynamic>) {
      currentUser = user;
    }
    return data;
  }

  Future<Map<String, dynamic>> me() async {
    final data = await getJson('/api/me');
    final user = data['user'];
    if (user is Map<String, dynamic>) {
      currentUser = user;
    }
    return data;
  }

  // -------------------------------------------------------------- wallet

  Future<Map<String, dynamic>> wallet() => getJson('/api/wallet');

  Future<Map<String, dynamic>> walletHistory() =>
      getJson('/api/wallet/history');

  Future<Map<String, dynamic>> dailyBonus() =>
      postJson('/api/wallet/daily-bonus', <String, dynamic>{});

  Future<Map<String, dynamic>> transferLimits() =>
      getJson('/api/transfer/limits');

  Future<Map<String, dynamic>> transfer(
      {String? toUsername, int? toUserId, required int amount}) async {
    final body = <String, dynamic>{'amount': amount};
    if (toUsername != null && toUsername.isNotEmpty) {
      body['toUsername'] = toUsername;
    }
    if (toUserId != null) body['toUserId'] = toUserId;
    return postJson('/api/transfer', body);
  }

  Future<Map<String, dynamic>> referral() => getJson('/api/referral/me');

  // --------------------------------------------------------------- games

  Future<Map<String, dynamic>> levels() => getJson('/api/game/levels');

  Future<Map<String, dynamic>> tpStart(int level) =>
      postJson('/api/game/teenpatti/start', <String, dynamic>{'level': level});

  Future<Map<String, dynamic>> tpAction(String action) => postJson(
      '/api/game/teenpatti/action', <String, dynamic>{'action': action});

  Future<Map<String, dynamic>> tpState() =>
      getJson('/api/game/teenpatti/state');

  Future<Map<String, dynamic>> dtBet(String choice, int amount) =>
      postJson('/api/game/dragon-tiger/bet',
          <String, dynamic>{'choice': choice, 'amount': amount});

  Future<Map<String, dynamic>> abBet(String choice, int amount) =>
      postJson('/api/game/andar-bahar/bet',
          <String, dynamic>{'choice': choice, 'amount': amount});

  // ------------------------------------------------- multiplayer rooms

  Future<Map<String, dynamic>> listRooms([int? level]) => getJson(
      level == null ? '/api/game/rooms' : '/api/game/rooms?level=$level');

  /// Single-room fetch (new server): GET /api/game/rooms/:roomId,
  /// returns {'room': ...} for a seated player, 400 otherwise.
  /// Old servers 404 — callers must fall back to the list summary.
  Future<Map<String, dynamic>> roomById(String roomId) =>
      getJson('/api/game/rooms/$roomId');

  Future<Map<String, dynamic>> joinRoom(int level) =>
      postJson('/api/game/rooms/join', <String, dynamic>{'level': level});

  Future<Map<String, dynamic>> leaveRoom(String roomId) =>
      postJson('/api/game/rooms/leave', <String, dynamic>{'roomId': roomId});

  Future<Map<String, dynamic>> roomAction(String roomId, String action) =>
      postJson('/api/game/rooms/action',
          <String, dynamic>{'roomId': roomId, 'action': action});

  // ------------------------------------------------- tiers / boards
  // Contract implemented by the server worker (tiers + live tables).
  // Shapes: listTiers -> {tiers: [{id:'green', boot:10, ...}, ...]};
  // boards -> {boards: [{id, name/number, boot, seatsTaken, freeSeats,
  //   seats, pot, full, ...}]}; join/change -> {roomId, room}.

  Future<Map<String, dynamic>> listTiers() =>
      getJson('/api/game/tiers');

  Future<Map<String, dynamic>> listTierBoards(String tier) =>
      getJson('/api/game/tiers/$tier/boards');

  Future<Map<String, dynamic>> joinTier(String tier, {bool auto = true}) =>
      postJson('/api/game/tiers/$tier/join', <String, dynamic>{'auto': auto});

  Future<Map<String, dynamic>> joinTierBoard(String tier, String boardId) =>
      postJson('/api/game/tiers/$tier/boards/$boardId/join',
          <String, dynamic>{});

  Future<Map<String, dynamic>> changeBoard(String roomId) =>
      postJson('/api/game/rooms/change-board',
          <String, dynamic>{'roomId': roomId});

  // ------------------------------------------------- live dragon tiger

  Future<Map<String, dynamic>> dtLive() =>
      getJson('/api/game/live/dragon-tiger');

  Future<Map<String, dynamic>> dtLiveJoin() =>
      postJson('/api/game/live/dragon-tiger/join', <String, dynamic>{});

  Future<Map<String, dynamic>> dtLiveLeave() =>
      postJson('/api/game/live/dragon-tiger/leave', <String, dynamic>{});

  Future<Map<String, dynamic>> dtLiveBet(String choice, int amount) =>
      postJson('/api/game/live/dragon-tiger/bet',
          <String, dynamic>{'choice': choice, 'amount': amount});

  // ------------------------------------------------- live andar bahar

  Future<Map<String, dynamic>> abLive() =>
      getJson('/api/game/live/andar-bahar');

  Future<Map<String, dynamic>> abLiveJoin() =>
      postJson('/api/game/live/andar-bahar/join', <String, dynamic>{});

  Future<Map<String, dynamic>> abLiveLeave() =>
      postJson('/api/game/live/andar-bahar/leave', <String, dynamic>{});

  Future<Map<String, dynamic>> abLiveBet(String choice, int amount) =>
      postJson('/api/game/live/andar-bahar/bet',
          <String, dynamic>{'choice': choice, 'amount': amount});
}
