import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'multiplayer_room_screen.dart';
import 'wallet_screen.dart';
import 'modern_three_card_preview.dart';

/// Board selection — the FIRST screen after tapping Teen Patti in the
/// lobby. Never goes straight to a table.
///
/// Tier chips (Green boot 10 / Gold boot 50 / VIP boot 100), then the
/// selected tier's board list, live-polled every 2 s. Each row shows the
/// board name + gold fee pill (boot) beside it, seats taken, free
/// seats, live pot while the board is betting (else "Waiting for next
/// hand"), and a green Sit button (red FULL badge when full). Tapping
/// a board joins it (full → toast + fall back to Auto). Auto joins the
/// emptiest board in the tier (server auto-picks; if all are full the
/// server creates a new board). On join success, navigates to the
/// multiplayer room with that roomId. Back from a table returns here.
class BoardSelectionScreen extends StatefulWidget {
  const BoardSelectionScreen({super.key, this.initialTier});

  /// Tier to open on (lobby banner passes 'green'); default 'green'.
  final String? initialTier;

  @override
  State<BoardSelectionScreen> createState() => _BoardSelectionScreenState();
}

class _BoardSelectionScreenState extends State<BoardSelectionScreen> {
  static const List<Map<String, dynamic>> _fallbackTiers = [
    {'id': 'green', 'boot': 10},
    {'id': 'gold', 'boot': 50},
    {'id': 'vip', 'boot': 100},
  ];

  List<Map<String, dynamic>> _tiers = _fallbackTiers;
  late String _tier;
  List<Map<String, dynamic>> _boards = [];
  bool _loadingTiers = true;
  bool _loadingBoards = true;
  bool _joining = false;
  String? _error;
  Timer? _pollTimer;

  /// Transferable (playable) balance; null until the wallet loads.
  int? _walletTransferable;

  @override
  void initState() {
    super.initState();
    _tier = widget.initialTier ?? 'green';
    _loadTiers();
    _refreshWallet();
    _pollTimer = Timer.periodic(
        const Duration(milliseconds: 2000), (_) => _refreshBoards());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  int _intOf(dynamic v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }

  int? _intOrNull(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  Map<String, dynamic> get _selectedTier {
    for (final t in _tiers) {
      if (t['id']?.toString() == _tier) return t;
    }
    return _tiers.first;
  }

  int get _boot => _intOf(_selectedTier['boot'], 10);

  String _tierLabel(String id) {
    switch (id) {
      case 'green':
        return tr('green_table');
      case 'gold':
        return tr('gold_table');
      case 'vip':
        return tr('vip_table');
      default:
        return id;
    }
  }

  Future<void> _refreshWallet() async {
    try {
      final data = await ApiClient.instance.wallet();
      if (mounted) {
        setState(() => _walletTransferable =
            (data['transferable'] as num?)?.toInt());
      }
    } catch (_) {
      // Balance pill hides on failure; the join check just skips.
    }
  }

  Future<void> _loadTiers() async {
    try {
      final data = await ApiClient.instance.listTiers();
      final raw = data['tiers'];
      if (!mounted) return;
      setState(() {
        if (raw is List && raw.isNotEmpty) {
          _tiers = raw
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
          if (!_tiers.any((t) => t['id']?.toString() == _tier)) {
            _tier = _tiers.first['id']?.toString() ?? 'green';
          }
        }
        _loadingTiers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // Tiers endpoint missing/unreachable: keep the hardcoded
        // Green 10 / Gold 50 / VIP 100 tiers so the screen still works.
        _loadingTiers = false;
        _error = tr('tiers_failed', {'err': _cleanErr(e)});
      });
    }
    await _refreshBoards();
  }

  Future<void> _refreshBoards() async {
    if (_joining) return;
    try {
      final data = await ApiClient.instance.listTierBoards(_tier);
      if (!mounted) return;
      final raw = data['boards'];
      setState(() {
        _boards = raw is List
            ? raw
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList()
            : [];
        _loadingBoards = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBoards = false);
    }
  }

  String _cleanErr(Object e) => e.toString().replaceFirst('Exception: ', '');

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// "green-1" -> (tier 'green', number 1). Used when the server sends
  /// no explicit name/number (old server).
  ({String tier, int number})? _parseBoardId(String id) {
    final m = RegExp(r'^([a-zA-Z]+)-(\d+)$').firstMatch(id.trim());
    if (m == null) return null;
    return (tier: m.group(1)!, number: int.parse(m.group(2)!));
  }

  String _boardName(Map<String, dynamic> b) {
    final name = b['name']?.toString();
    if (name != null && name.isNotEmpty) return name;
    final num = _boardNumberOf(b);
    if (num != null) return tr('board', {'n': fmtNum(num)});
    final id = b['id']?.toString() ?? '';
    return id.isNotEmpty ? '${tr('teen_patti')} $id' : tr('board', {'n': '?'});
  }

  int? _boardNumberOf(Map<String, dynamic> b) {
    final num = _intOrNull(
        b['number'] ?? b['boardNumber'] ?? b['boardNo']);
    if (num != null) return num;
    final id = b['id']?.toString() ?? '';
    return _parseBoardId(id)?.number;
  }

  int _seatsTaken(Map<String, dynamic> b) {
    if (b['seatsTaken'] != null) return _intOf(b['seatsTaken']);
    // New server sends playerCount, not seatsTaken.
    if (b['playerCount'] != null) return _intOf(b['playerCount']);
    final players = b['players'];
    if (players is List) return players.length;
    if (b['seated'] != null) return _intOf(b['seated']);
    return 0;
  }

  int _freeSeats(Map<String, dynamic> b) {
    if (b['freeSeats'] != null) return _intOf(b['freeSeats']);
    final total = _intOf(b['seats'] ?? b['maxSeats'] ?? b['capacity'], 6);
    return (total - _seatsTaken(b)).clamp(0, total);
  }

  bool _isFull(Map<String, dynamic> b) {
    if (b['full'] == true) return true;
    return _freeSeats(b) <= 0;
  }

  /// True while the board is mid-hand (live pot shown in gold).
  /// Missing status (old server): treat a non-zero pot as live.
  bool _isBetting(Map<String, dynamic> b) {
    final status = b['status']?.toString().toLowerCase();
    if (status == null || status.isEmpty) return _intOf(b['pot']) > 0;
    return status == 'active' ||
        status == 'betting' ||
        status == 'playing' ||
        status == 'inprogress' ||
        status == 'in_progress';
  }

  /// Blocks the join with a plain message + Wallet offer when the
  /// playable balance is known and below the tier boot.
  bool _checkCoins() {
    final have = _walletTransferable;
    if (have != null && have < _boot) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('no_coins_dealer')),
          action: SnackBarAction(
            label: tr('wallet'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WalletScreen()),
              ).then((_) => _refreshWallet());
            },
          ),
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _joinBoard(Map<String, dynamic> board) async {
    if (_joining) return;
    if (_isFull(board)) {
      _snack(tr('board_full_toast'));
      await _joinAuto();
      return;
    }
    if (!_checkCoins()) return;
    setState(() => _joining = true);
    try {
      final boardId = board['id']?.toString() ?? '';
      final res = await ApiClient.instance.joinTierBoard(_tier, boardId);
      _openRoom(res, board);
    } catch (e) {
      if (mounted) _snack(tr('join_failed', {'err': _cleanErr(e)}));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _joinAuto() async {
    if (_joining) return;
    if (!_checkCoins()) return;
    setState(() => _joining = true);
    try {
      final res = await ApiClient.instance.joinTier(_tier, auto: true);
      _openRoom(res, null);
    } catch (e) {
      if (mounted) _snack(tr('join_failed', {'err': _cleanErr(e)}));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  void _openRoom(
      Map<String, dynamic> res, Map<String, dynamic>? pickedBoard) {
    final roomId = (res['roomId'] ?? res['room']?['id'])?.toString();
    if (roomId == null || roomId.isEmpty) {
      _snack(tr('join_failed', {'err': 'no roomId in response'}));
      return;
    }
    final room = res['room'];
    final roomMap = room is Map<String, dynamic>
        ? room
        : (room is Map ? Map<String, dynamic>.from(room) : null);
    final board = pickedBoard ?? roomMap;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MultiplayerRoomScreen(
          roomId: roomId,
          initialRoom: roomMap,
          tier: _tier,
          boardName: board != null ? _boardName(board) : null,
          boardNumber:
              board != null ? _boardNumberOf(board) : null,
          boot: _boot,
        ),
      ),
    ).then((_) {
      _refreshBoards();
      _refreshWallet();
    });
  }

  void _selectTier(String id) {
    if (id == _tier) return;
    setState(() {
      _tier = id;
      _boards = [];
      _loadingBoards = true;
    });
    _refreshBoards();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: Text(tr('choose_board')),
        actions: [
          IconButton(
            tooltip: 'Preview modern card table',
            icon: const Icon(Icons.preview_rounded, color: AppTheme.gold),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ModernThreeCardPreview()),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Center(child: LangToggle()),
          ),
          if (_walletTransferable != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WalletScreen()),
                  ).then((_) => _refreshWallet());
                },
                child: Center(
                    child: CoinPill(amount: _walletTransferable!)),
              ),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              tr('choose_board_sub'),
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 10),
          // Tier chips.
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _tiers.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final t = _tiers[i];
                final id = t['id']?.toString() ?? '';
                final selected = id == _tier;
                final boot = _intOf(t['boot'], 10);
                final players = _intOrNull(t['players'] ??
                    t['playerCount'] ??
                    t['livePlayers'] ??
                    t['playing']);
                final boards = _intOrNull(
                    t['boards'] ?? t['boardCount'] ?? t['liveBoards']);
                var label =
                    '${_tierLabel(id)} · ${tr('boot', {'n': fmtNum(boot)})}';
                if (players != null) {
                  label +=
                      ' · ${tr('live_players', {'n': fmtNum(players)})}';
                }
                if (boards != null) {
                  label += ' · ${tr('boards_live', {'n': fmtNum(boards)})}';
                }
                return ChoiceChip(
                  label: Text(
                    label,
                    style: TextStyle(
                      color: selected ? Colors.black : AppTheme.cream,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppTheme.gold,
                  backgroundColor: AppTheme.cardBg,
                  side: BorderSide(
                      color: selected ? AppTheme.gold : AppTheme.goldDark),
                  onSelected: (_) => _selectTier(id),
                );
              },
            ),
          ),
          if (_loadingTiers)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Center(
                  child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(_error!,
                  style: const TextStyle(color: AppTheme.red, fontSize: 12)),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: _loadingBoards
                ? const Center(child: CircularProgressIndicator())
                : _boards.isEmpty
                    ? Center(
                        child: Text(tr('no_boards'),
                            style:
                                const TextStyle(color: AppTheme.muted)),
                      )
                    : RefreshIndicator(
                        onRefresh: _refreshBoards,
                        color: AppTheme.gold,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _boards.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => _boardRow(_boards[i]),
                        ),
                      ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Text(
              tr('auto_note'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: ElevatedButton(
              onPressed: _joining ? null : _joinAuto,
              child: Text(_joining
                  ? tr('loading')
                  : '⚡ ${tr('auto')} — ${_tierLabel(_tier)} · ${tr('boot', {'n': fmtNum(_boot)})}'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _boardRow(Map<String, dynamic> board) {
    final full = _isFull(board);
    final taken = _seatsTaken(board);
    final free = _freeSeats(board);
    final pot = _intOf(board['pot']);
    final boot = _intOf(board['boot'], _boot);
    final betting = _isBetting(board);
    return InkWell(
      onTap: _joining ? null : () => _joinBoard(board),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: full ? AppTheme.red : AppTheme.goldDark, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Board name + GOLD FEE PILL on the same line.
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _boardName(board),
                          style: const TextStyle(
                            color: AppTheme.cream,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.gold,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          fmtCoins(boot),
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${tr('boot', {'n': fmtNum(boot)})} · '
                    '${tr('seats_taken', {'taken': fmtNum(taken)})} · '
                    '${tr('seats_free', {'n': fmtNum(free)})}',
                    style: const TextStyle(
                        color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    betting
                        ? tr('live_pot', {'n': fmtNum(pot)})
                        : tr('waiting_for_next_hand'),
                    style: TextStyle(
                      color: betting ? AppTheme.gold : AppTheme.muted,
                      fontWeight:
                          betting ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (full)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  tr('full'),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
              )
            else
              ElevatedButton(
                onPressed: _joining ? null : () => _joinBoard(board),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(tr('sit'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      ),
    );
  }
}
