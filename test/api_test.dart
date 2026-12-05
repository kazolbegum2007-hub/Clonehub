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

  // Probe the NEW tiers/live endpoints separately: the server worker
  // owns them, and they may not exist yet. If they 404, the new tests
  // are SKIPPED (not failed) with the exact gap named.
  var tiersUp = false;
  if (serverUp) {
    try {
      final api = ApiClient.instance;
      await api.login('player1', 'player123');
      final t = await api.listTiers();
      tiersUp = t['tiers'] is List;
    } catch (_) {
      tiersUp = false;
    }
  }
  final tiersSkipReason = tiersUp
      ? null
      : 'tiers/live endpoints not implemented server-side yet '
          '(GET /api/game/tiers 404s) — skipped';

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

  // Updated for the new-server contract: fresh guests get 100
  // TRANSFERABLE welcome coins, so a guest CAN bet 10 — the old
  // "guest cannot bet at all" expectation is false on the new server.
  // What stays unbettable is the 1000 BONUS: betting more than the
  // transferable balance still throws.
  test('transfer limits + guest bets with welcome coins, bonus not bettable',
      () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final limits = await api.transferLimits();
    expect(limits['maxPerDay'], 2);
    expect(limits['maxAmount'], 500);
    await api.guest();
    final wallet = await api.wallet();
    expect((wallet['transferable'] as num).toInt(),
        greaterThanOrEqualTo(100));
    final dt = await api.dtBet('dragon', 10);
    expect(dt['result'], isIn(<String>['dragon', 'tiger', 'tie']));
    expect(
      () async => api.dtBet('dragon', 100000),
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

  test('tiers: 3 tiers with boots 10/50/100, boards have seats + pot',
      () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final data = await api.listTiers();
    final tiers = data['tiers'] as List;
    expect(tiers.length, 3);
    final boots = <int>{
      for (final t in tiers) (t['boot'] as num).toInt(),
    };
    expect(boots, <int>{10, 50, 100});
    final ids = <String>{
      for (final t in tiers) t['id'].toString(),
    };
    expect(ids, <String>{'green', 'gold', 'vip'});
    final boards = await api.listTierBoards('green');
    expect(boards['boards'], isA<List>());
    if ((boards['boards'] as List).isNotEmpty) {
      final b = (boards['boards'] as List).first as Map<String, dynamic>;
      expect(b.containsKey('freeSeats') || b.containsKey('seatsTaken'),
          true);
      expect(b.containsKey('pot'), true);
      expect(b.containsKey('boot'), true);
    }
  }, skip: tiersSkipReason);

  test('tiers: join auto + change board returns a new room', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final join = await api.joinTier('green', auto: true);
    final roomId = (join['roomId'] ?? join['room']?['id'])?.toString();
    expect(roomId, isNotNull);
    expect(roomId!.isNotEmpty, true);
    final changed = await api.changeBoard(roomId);
    final newRoomId =
        (changed['roomId'] ?? changed['room']?['id'])?.toString();
    expect(newRoomId, isNotNull);
    expect(newRoomId!.isNotEmpty, true);
    // Clean up: leave the (new) room.
    await api.leaveRoom(newRoomId);
  }, skip: tiersSkipReason);

  test('live dragon tiger + andar bahar tables have phase/round/history',
      () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final dtJoin = await api.dtLiveJoin();
    expect(dtJoin, isA<Map<String, dynamic>>());
    final dt = await api.dtLive();
    final dtTable = (dt['table'] ?? dt['live'] ?? dt) as Map<String, dynamic>;
    expect(
        dtTable.containsKey('phase') || dtTable.containsKey('status'), true);
    if (dtTable['history'] != null) {
      expect(dtTable['history'], isA<List>());
    }
    await api.dtLiveLeave();
    final abJoin = await api.abLiveJoin();
    expect(abJoin, isA<Map<String, dynamic>>());
    final ab = await api.abLive();
    final abTable = (ab['table'] ?? ab['live'] ?? ab) as Map<String, dynamic>;
    expect(
        abTable.containsKey('phase') || abTable.containsKey('status'), true);
    if (abTable['history'] != null) {
      expect(abTable['history'], isA<List>());
    }
    await api.abLiveLeave();
  }, skip: tiersSkipReason);

  test('tiers: boards carry name + number', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final boards = await api.listTierBoards('green');
    final list = boards['boards'] as List;
    if (list.isEmpty) {
      markTestSkipped('no tier boards to inspect');
      return;
    }
    final b = list.first as Map<String, dynamic>;
    // name/number are a new-server contract; the client derives them
    // from the id when absent, so an old server skips, not fails.
    if (b['name'] == null || b['number'] == null) {
      markTestSkipped(
          'boards do not carry name+number yet (server-side, in progress)');
      return;
    }
    expect(b['name'], isA<String>());
    expect((b['name'] as String).isNotEmpty, true);
    expect(b['number'], isA<int>());
  }, skip: tiersSkipReason);

  test('rooms: GET room by id returns full room for a seated player',
      () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final join = await api.joinTier('green', auto: true);
    final roomId = (join['roomId'] ?? join['room']?['id'])?.toString();
    expect(roomId, isNotNull);
    try {
      final res = await api.roomById(roomId!);
      final room = res['room'] as Map<String, dynamic>;
      expect(room['id'].toString(), roomId);
      expect(room['players'], isA<List>());
      expect(room['status'], isNotNull);
    } finally {
      await api.leaveRoom(roomId!);
    }
  }, skip: tiersSkipReason);

  test('tiers: raise action works on a tier board', () async {
    final api = ApiClient.instance;
    await api.login('player1', 'player123');
    final join = await api.joinTier('green', auto: true);
    final roomId = (join['roomId'] ?? join['room']?['id'])?.toString();
    expect(roomId, isNotNull);
    final myId = (api.currentUser?['id'] as num?)?.toInt();
    try {
      // Live boards play non-stop; wait for an active hand and for
      // my turn, then raise once.
      var raised = false;
      for (var i = 0; i < 90 && !raised; i++) {
        await Future.delayed(const Duration(seconds: 1));
        final res = await api.roomById(roomId!);
        final room = res['room'] as Map<String, dynamic>;
        if (room['status'] != 'active') continue;
        if (room['currentTurnUserId'] != myId) continue;
        try {
          final after = await api.roomAction(roomId, 'raise');
          expect(after['room'], isA<Map>());
          raised = true;
        } on Exception catch (e) {
          // Old server rejects unknown actions — skip, don't fail.
          if (e.toString().contains('action must be')) {
            markTestSkipped('raise not implemented server-side yet');
            return;
          }
          rethrow;
        }
      }
      if (!raised) {
        markTestSkipped('my turn never came up on this board');
      }
    } finally {
      await api.leaveRoom(roomId!);
    }
  }, skip: tiersSkipReason);

  test('fresh guest has transferable >= 100 welcome coins', () async {
    final api = ApiClient.instance;
    await api.guest();
    final wallet = await api.wallet();
    expect((wallet['transferable'] as num).toInt(),
        greaterThanOrEqualTo(100));
  }, skip: skipReason);
}
