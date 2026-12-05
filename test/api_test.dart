// Integration test for ApiClient against a LIVE backend server.
//
// Run the backend first (fresh throwaway DB):
//   DB_PATH=/tmp/patti-flutter-test.db PORT=3101 node server.js
// from ~/workspace/patti-dealer-mvp-step1, then:
//   TEST_SERVER_URL=http://127.0.0.1:3101 flutter test
// If the server is not reachable the tests are SKIPPED (exit 0), not failed,
// so CI can still build the APK without a live backend.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:patti_circle/api.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
}
