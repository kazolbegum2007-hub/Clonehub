import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import 'multiplayer_room_screen.dart';

/// Board selection — the FIRST screen after tapping Teen Patti in the
/// lobby. Never goes straight to a table.
///
/// Tier chips (Green boot 10 / Gold boot 50 / VIP boot 100), then the
/// selected tier's board list, live-polled every 2 s. Each row shows the
/// board name/number + board fee (boot) beside it, seats taken, free
/// seats, live pot, and a FULL badge when full. Tapping a board joins
/// it (full → toast + fall back to Auto). Auto joins the emptiest board
/// in the tier (server auto-picks; if all are full the server creates
/// a new board). On join success, navigates to the multiplayer room
/// with that roomId. Back from a table returns here.
class BoardSelectionScreen extends StatefulWidget {
  const BoardSelectionScreen({super.key});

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
  String _tier = 'green';
  List<Map<String, dynamic>> _boards = [];
  bool _loadingTiers = true;
  bool _loadingBoards = true;
  bool _joining = false;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadTiers();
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

  String _boardName(Map<String, dynamic> b) {
    final name = b['name']?.toString();
    if (name != null && name.isNotEmpty) return name;
    final num = b['number'] ?? b['boardNumber'] ?? b['boardNo'];
    if (num != null) return tr('board', {'n': fmtNum(_intOf(num))});
    final id = b['id']?.toString() ?? '';
    return id.isNotEmpty ? '${tr('teen_patti')} $id' : tr('board', {'n': '?'});
  }

  int _seatsTaken(Map<String, dynamic> b) {
    if (b['seatsTaken'] != null) return _intOf(b['seatsTaken']);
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

  Future<void> _joinBoard(Map<String, dynamic> board) async {
    if (_joining) return;
    if (_isFull(board)) {
      _snack(tr('board_full_toast'));
      await _joinAuto();
      return;
    }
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
          boardNumber: board != null
              ? _intOf(board['number'] ?? board['boardNumber'] ?? 0)
              : null,
          boot: _boot,
        ),
      ),
    ).then((_) => _refreshBoards());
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
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LangToggle()),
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
                return ChoiceChip(
                  label: Text(
                    '${_tierLabel(id)} · ${tr('boot', {'n': fmtNum(boot)})}',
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
                  Text(
                    _boardName(board),
                    style: const TextStyle(
                      color: AppTheme.cream,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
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
                    tr('live_pot', {'n': fmtNum(pot)}),
                    style: const TextStyle(
                        color: AppTheme.gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ],
              ),
            ),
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
              const Icon(Icons.chevron_right, color: AppTheme.gold),
          ],
        ),
      ),
    );
  }
}
