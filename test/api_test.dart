// Integration test for ApiClient against a LIVE backend server.
//
// Run the backend first (fresh throwaway DB):
//   DB_PATH=/tmp/patti-flutter-test.db PORT=3101 node server.js
// from ~/workspace/patti-dealer-mvp-step1, then:
//   TEST_SERVER_URL=http://127.0.0.1:3101 flutter test
// If the server is not reachable the tests are SKIPPED (exit 0), not failed,
// so CI can still build the APK without a live backend.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:patti_circle/api.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Raw HTTP helpers for the multiplayer test. ApiClient is a singleton
/// holding one token, so two simultaneous players need raw calls.
Future<Map<String, dynamic>> _getRaw(
    String base, String path, String token) async {
  final res = await http.get(Uri.parse('$base$path'), headers: <String, String>{
    'Authorization': 'Bearer $token',
  });
  final decoded = jsonDecode(res.body) as Map<String, dynamic>;
  if (res.statusCode >= 400) {
    throw Exception(decoded['error'] ?? 'HTTP ${res.statusCode}');
  }
  return decoded;
}

Future<Map<String, dynamic>> _postRaw(String base, String path,
    String? token, Map<String, dynamic> body) async {
  final headers = <String, String>{'Content-Type': 'application/json'};
  if (token != null) headers['Authorization'] = 'Bearer $token';
  final res = await http.post(Uri.parse('$base$path'),
      headers: headers, body: jsonEncode(body));
  final decoded = jsonDecode(res.body) as Map<String, dynamic>;
  if (res.statusCode >= 400) {
    throw Exception(decoded['error'] ?? 'HTTP ${res.statusCode}');
  }
  return decoded;
}

Future<Map<String, dynamic>> _loginRaw(
    String base, String username, String password) async {
  final data = await _postRaw(base, '/api/auth/login', null,
      <String, dynamic>{'username': username, 'password': password});
  return <String, dynamic>{
    'token': data['token'] as String,
    'id': (data['user'] as Map<String, dynamic>)['id'],
  };
}

Future<void> main() async {
  final serverUrl =
      Platform.environment['TEST_SERVER_URL'] ?? 'http://127.0.0.1:3101';
  var serverUp = false;

  // Probe the backend BEFORE registering tests, so skip works correctly.
  SharedPreferences.setMockInitialValues(<String, Object>{});
  try {
    final api = ApiClient.instance;
    await api.setBaseUrl(serverUrl);
    final h = await api.health().timeout(const Duration(seconds: 5));
    serverUp = h['ok'] == true;
  } catch (_) {
    serverUp = false;
  }

  final skipReason =
      serverUp ? null : 'backend not reachable at $serverUrl — skipped';

  test('health + login player1 + wallet', () async {
    final api = ApiClient.instance;
    final login = await api.login('player1', 'player123');
    expect(login['token'], isNotNull);
    expect(login['user']['username'], 'player1');
    final wallet = await api.wallet();
    expect(wallet['transferable'], isA<int>());
    expect(wallet['bonus'], isA<int>());
    expect(wallet['total'], wallet['transferable'] + wallet['bonus']);
  }, skip: skipReason);

  test('levels + teen patti hand start/show', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final lv = await api.levels();
    expect((lv['levels'] as List).length, 8);
    final start = await api.tpStart(1);
    final game = start['game'] as Map<String, dynamic>;
    expect(game['status'], 'active');
    expect(game['pot'], 4);
    expect((game['players'] as List).length, 4);
    expect((game['players'][0]['cards'] as List).length, 3);
    final done = await api.tpAction('show');
    final finished = done['game'] as Map<String, dynamic>;
    expect(finished['status'], 'finished');
    expect(finished['result'], isNotNull);
  }, skip: skipReason);

  test('dragon tiger + andar bahar bets settle', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final dt = await api.dtBet('dragon', 10);
    expect(dt['dragon'], isNotNull);
    expect(dt['tiger'], isNotNull);
    expect(dt['result'], isIn(<String>['dragon', 'tiger', 'tie']));
    expect(dt['payout'], isA<int>());
    final ab = await api.abBet('andar', 10);
    expect(ab['middle'], isNotNull);
    expect((ab['sequence'] as List).isNotEmpty, true);
    expect(ab['result'], isIn(<String>['andar', 'bahar']));
  }, skip: skipReason);

  test('transfer limits + guest cannot bet with bonus only', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final limits = await api.transferLimits();
    expect(limits['maxPerDay'], 2);
    expect(limits['maxAmount'], 500);
    await api.guest();
    expect(
      () async => api.dtBet('dragon', 10),
      throwsA(isA<Exception>()),
    );
  }, skip: skipReason);

  test('multiplayer rooms: two humans form a room and finish a hand',
      () async {
    // Two logins via raw http — ApiClient holds a single token.
    final p1 = await _loginRaw(serverUrl, 'player1', 'player123');
    final p2 = await _loginRaw(serverUrl, 'player2', 'player123');
    final token1 = p1['token'] as String;
    final token2 = p2['token'] as String;
    final id2 = p2['id'];

    // Player 1 joins level 1: a waiting room is created.
    final join1 = await _postRaw(serverUrl, '/api/game/rooms/join', token1,
        <String, dynamic>{'level': 1});
    var room = join1['room'] as Map<String, dynamic>;
    expect(room['status'], 'waiting');
    final roomId = room['id'].toString();

    // Player 2 joins the same level: same room, still waiting — the
    // server holds an 8 s gather window (MP_GATHER_MS) after the 2nd
    // human joins so a 3rd-6th player can still sit down.
    final join2 = await _postRaw(serverUrl, '/api/game/rooms/join', token2,
        <String, dynamic>{'level': 1});
    room = join2['room'] as Map<String, dynamic>;
    expect(room['id'].toString(), roomId);
    expect(room['status'], 'waiting');
    final players = room['players'] as List;
    expect(players.where((p) => p['isBot'] == false).length, 2);
    expect(players.where((p) => p['isBot'] == true).length, 0);

    // Poll the room list until the gather window ends and the hand starts.
    var waited = 0;
    while (room['status'] != 'active' && waited < 20) {
      await Future.delayed(const Duration(seconds: 1));
      waited++;
      final list = await _getRaw(
          serverUrl, '/api/game/rooms?level=1', token1);
      final rooms = list['rooms'] as List;
      final summary = rooms.firstWhere(
          (r) => r['id'].toString() == roomId,
          orElse: () => <String, dynamic>{});
      if (summary.isNotEmpty) {
        room = Map<String, dynamic>.from(room)
          ..['status'] = summary['status'];
      }
    }
    expect(room['status'], 'active');

    // Alternate chaals on whoever's turn it is until the hand finishes
    // (server forces a showdown after 20 rounds at the latest).
    var guard = 0;
    while (room['status'] != 'finished' && guard < 120) {
      guard++;
      final turn = room['currentTurnUserId'];
      final firstToken = turn == id2 ? token2 : token1;
      final otherToken = turn == id2 ? token1 : token2;
      try {
        final res = await _postRaw(serverUrl, '/api/game/rooms/action',
            firstToken, <String, dynamic>{'roomId': roomId, 'action': 'chaal'});
        room = res['room'] as Map<String, dynamic>;
      } catch (_) {
        // Stale turn info — try the other player, then wait a beat.
        await Future.delayed(const Duration(milliseconds: 300));
        try {
          final res = await _postRaw(serverUrl, '/api/game/rooms/action',
              otherToken,
              <String, dynamic>{'roomId': roomId, 'action': 'chaal'});
          room = res['room'] as Map<String, dynamic>;
        } catch (_) {
          await Future.delayed(const Duration(milliseconds: 300));
        }
      }
    }
    expect(room['status'], 'finished');
    final result = room['result'] as Map<String, dynamic>;
    expect(result, isNotNull);
    expect(result['pot'], isA<int>());
    expect(result['fee'], isA<int>());
    expect(result['payout'], isA<int>());
    expect((result['hands'] as List).isNotEmpty, true);
  }, skip: skipReason);
}
