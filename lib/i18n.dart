import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

/// Bengali + English strings for the whole app.
///
/// Default language is Bengali (`bn`) — the user speaks Bengali.
/// Persisted in SharedPreferences under key `lang`.
/// [langNotifier] is the single source of truth; [PattiApp] rebuilds the
/// whole [MaterialApp] when it changes, so every screen re-renders on
/// toggle. Screens read strings with [I18n.t] / [tr] inside `build`.
final ValueNotifier<String> langNotifier = ValueNotifier<String>('bn');

Future<void> loadLang() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('lang');
  if (saved == 'en' || saved == 'bn') langNotifier.value = saved!;
}

Future<void> setLang(String lang) async {
  if (lang != 'en' && lang != 'bn') return;
  langNotifier.value = lang;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('lang', lang);
}

bool get isBn => langNotifier.value == 'bn';

/// Bengali digits ০-৯ for bn, Western digits for en.
String fmtNum(num n) {
  final s = n.toString();
  if (!isBn) return s;
  const bnDigits = '০১২৩৪৫৬৭৮৯';
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    final d = ch.codeUnitAt(0) - 48;
    if (d >= 0 && d <= 9) {
      buf.write(bnDigits[d]);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

/// Format an amount with the ৳/coin mark, Bengali digits when bn.
String fmtCoins(num n) => '৳${fmtNum(n)}';

class I18n {
  static String t(String key, [Map<String, String>? args]) {
    final table = isBn ? _bn : _en;
    var s = table[key] ?? _en[key] ?? key;
    if (args != null) {
      args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    }
    return s;
  }
}

/// Shorthand so call sites read `tr('lobby_title')`.
String tr(String key, [Map<String, String>? args]) => I18n.t(key, args);

/// EN | বাং segmented toggle for app bars and profile.
class LangToggle extends StatelessWidget {
  const LangToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: langNotifier,
      builder: (context, lang, _) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.goldDark),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _langBtn('EN', lang == 'en'),
              _langBtn('বাং', lang == 'bn'),
            ],
          ),
        );
      },
    );
  }

  Widget _langBtn(String label, bool active) {
    return GestureDetector(
      onTap: () => setLang(label == 'EN' ? 'en' : 'bn'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppTheme.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.black : AppTheme.cream,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

const Map<String, String> _en = {
  'app_title': 'PATTI CIRCLE',
  'lobby_title': 'PATTI CIRCLE',
  'games': 'Games',
  'play': '▶ Play',
  'coming_soon': 'Coming Soon',
  'daily_bonus': '🎁 Daily Bonus',
  'promo': '🎉  Registration bonus 1000',
  'lobby': 'Lobby',
  'wallet': 'Wallet',
  'profile_referral': 'Referral/Profile',
  'email': 'E-mail',
  'support': 'Support',
  'setting': 'Setting',
  'rules': 'Rules',
  'refer_earn': 'Refer & Earn',
  'get_chips': 'Get Chips',
  'daily_bonus_got': 'Daily bonus +{bonus}! Streak: {streak} days 🎉',
  'support_soon': 'Support: coming soon',
  'rules_hint': 'Rules: see the rules inside each game',
  'email_value': 'E-mail: support@patticircle.example',
  'balance': 'Balance',
  'transferable': 'Transferable',
  'bonus': 'Bonus',
  'total': 'Total',
  // auth
  'login': 'Login',
  'register': 'Register',
  'guest': 'Guest',
  'username': 'Username',
  'password': 'Password',
  'phone': 'Phone',
  'referral_code': 'Referral Code',
  'logout': 'Logout',
  // profile
  'profile': 'Profile',
  'daily_streak': 'Daily Streak',
  'referred': 'Referred',
  'refer_earn_title': 'Refer & Earn',
  'no_referrals': 'Nobody has joined with your code yet.',
  'server': 'Server',
  'server_url': 'Server URL',
  'save_server_url': 'Save Server URL',
  'saving': 'Saving…',
  'server_ok': 'Server OK: {info}',
  'server_fail': 'Could not reach server: {err}',
  'enter_server_url': 'Enter the Server URL',
  'dev_seed': 'Dev only — seed logins:\nadmin / admin123 (super_admin)\ndealer1 / dealer123 (dealer)\nplayer1 / player123 (player)',
  // board selection
  'choose_board': 'Choose a Board',
  'choose_board_sub': 'Pick a board to sit at — the boot is the board fee',
  'auto_note': 'If every board is full, tap “Auto” — a new board will open',
  'auto': 'Auto',
  'green_table': 'Green Table',
  'gold_table': 'Gold Table',
  'vip_table': 'VIP Table',
  'boot': 'Boot ৳{n}',
  'board': 'Board {n}',
  'seats_free': '{n} seats free',
  'seats_taken': '{taken}/6 seated',
  'live_pot': 'Pot ৳{n}',
  'full': 'FULL',
  'loading_boards': 'Loading boards…',
  'no_boards': 'No boards yet — tap Auto to open one.',
  'board_full_toast': 'That board is full — joining another board…',
  'join_failed': 'Could not join: {err}',
  'tiers_failed': 'Could not load tiers: {err}',
  // teen patti room
  'teen_patti': 'Teen Patti',
  'change_board': 'বোর্ড বদলান / Change Board',
  'changing_board': 'Changing board…',
  'board_changed': 'Moved to Board {n}',
  'waiting_spectator': 'Waiting — you join the next hand',
  'waiting_spectator_sub':
      'You joined mid-hand. Your cards stay hidden until the next hand starts — no need to tap anything.',
  'waiting_players': 'Waiting for players…',
  'in_room': 'In room: {names}',
  'alone_room': 'You are alone in this room.',
  'hand_starts_soon':
      'The hand starts shortly after a 2nd player joins. If nobody comes, bots join after 10s.',
  'leave': 'Leave',
  'try_again': 'Try Again',
  'back_to_lobby': 'Back to Lobby',
  'could_not_join': 'Could not join the room',
  'your_turn': '⏱ Your turn — {s} s',
  'turn_seconds': '⏱ {s} s',
  'hand_finished': 'Hand finished',
  'you_packed': 'You packed — waiting for the hand to finish',
  'waiting_turn': 'Waiting for your turn…',
  'waiting': 'Waiting…',
  'chaal': 'Chaal {n}',
  'pack': 'Pack',
  'show': 'Show',
  'see_cards': '👁 See Cards (2× chaal)',
  'see_cards_seen': '👁 See Cards',
  'hide_cards': '🙈 Hide Cards',
  'pot': 'POT {n}',
  'pot_fee_note': 'Pot {pot}    Fee: {fee}    Payout: {payout}',
  'new_hand': 'New Hand',
  'you_won': 'You won {n}!',
  'won': '{name} won',
  'polling': 'Polling…',
  'offline': 'Offline',
  'winner': 'WINNER',
  'packed': 'Packed',
  'seen': 'Seen',
  'blind': 'Blind',
  'empty': 'Empty',
  'bot': '🤖 Bot',
  // dragon tiger
  'dragon_tiger': 'Dragon vs Tiger',
  'dragon': 'DRAGON',
  'tiger': 'TIGER',
  'tie': 'TIE',
  'tie_odds': '8:1',
  'one_to_one': '1:1',
  'bet_deal': 'BET / DEAL — {n}',
  'dealing': 'Dealing…',
  'bet': 'Bet: {n}',
  'betting_closed': 'Betting closed — wait for the next round',
  'waiting_next_round': 'Waiting for the next round — bets open soon',
  'choose_side': 'First pick Dragon, Tiger or Tie',
  'bet_too_small': 'Bet must be at least 1',
  'insufficient': 'Not enough balance (Transferable: {n})',
  'bet_placed': 'Bet placed: {choice} ৳{n} — good luck!',
  'round': 'Round {n}',
  'phase_betting': 'Betting open',
  'phase_dealing': 'Dealing…',
  'phase_result': 'Result',
  'phase_waiting': 'Waiting',
  'table': 'Table {id}',
  'history': 'History: no rounds played yet',
  'road': 'Last {n} results',
  'wins': 'Wins: D {d} · T {t} · Tie {tie}',
  'bot_bets': 'Live bets: 🐉 {d} · 🐯 {t} · 🤝 {tie}',
  'dragon_won': 'Dragon won',
  'tiger_won': 'Tiger won',
  'tie_result': 'Tie!',
  'you_won_amt': '{winner}! +{n}',
  'you_lost_amt': 'You lost -{n}',
  'tie_half_back': 'Tie! Half your stake back: +{n}',
  'fee': 'Fee: {n}',
  'cards_dealt': 'Cards dealt: {n}',
  // andar bahar
  'andar_bahar': 'Andar Bahar',
  'andar': 'ANDAR',
  'bahar': 'BAHAR',
  'middle_card': 'Middle Card',
  'joker': 'Joker',
  'dealing_cards': 'Dealing cards…',
  'choose_andar_bahar': 'First pick Andar or Bahar',
  'bet_btn': 'BET — {n}',
  'payout_note': 'First-card match pays 0.9:1, later match pays 1:1',
  'andar_won': 'Andar won',
  'bahar_won': 'Bahar won',
  'you_won_ab': '{side} won — you won +{n}',
  'you_lost_ab': '{side} won — you lost -{n}',
  'no_history': 'No rounds yet',
  // errors / generic
  'error': 'Error: {err}',
  'loading': 'Loading…',
  'back': 'Back',
  'retry': 'Retry',
  // demo parity (every key exists in bn too)
  'raise': 'Raise x2',
  'sit': 'Sit',
  'waiting_for_next_hand': 'Waiting for next hand',
  'no_coins_dealer':
      'Not enough playable coins — get coins from your dealer (Wallet)',
  'tournament': 'Tournament',
  'spin_title': 'Lucky Spin',
  'spin_tap': 'Tap Spin to try your luck!',
  'spin': 'Spin',
  'cat_all': 'All Games',
  'cat_card': 'Card Games',
  'cat_casino': 'Casino',
  'cat_fun': 'Fun Games',
  'play_now': 'Play Now',
  'banner_sub': 'Play Teen Patti with real players — win big pots!',
  'live_players': '{n} playing',
  'boards_live': '{n} boards',
  'live': 'LIVE',
  'la_chaal': 'Chaal',
  'la_pack': 'Pack',
  'la_show': 'Show',
  'la_see': 'Seen',
  'la_raise': 'Raise',
  'thinking': 'thinking…',
  'you_won_label': 'You won!',
  'fee_pill': 'Fee ৳{n}',
  // v2 cyan table (every key exists in bn too)
  'invite': 'INVITE',
  'buy': 'Buy',
  'tip': 'TIP',
  'good_luck_cards': 'GOOD LUCK WITH YOUR CARDS',
  'boot_value': 'Boot Value',
  'current_chaal': 'Current Chaal',
  'pot_label': 'Pot',
  'table_info': 'Table Info',
  'seated': 'Players Seated',
  'camera_soon': 'Camera: coming soon',
  'chat_soon': 'Chat: coming soon',
  'see': 'SEE',
  'blind_amt': 'Blind {n}',
  'show_amt': 'Show {n}',
};

const Map<String, String> _bn = {
  'app_title': 'পাত্তি সার্কেল',
  'lobby_title': 'পাত্তি সার্কেল',
  'games': 'গেমস / Games',
  'play': '▶ খেলুন',
  'coming_soon': 'শীঘ্রই আসছে',
  'daily_bonus': '🎁 ডেইলি বোনাস',
  'promo': '🎉  রেজিস্ট্রেশন বোনাস ১০০০',
  'lobby': 'লবি',
  'wallet': 'ওয়ালেট',
  'profile_referral': 'রেফারেল/প্রোফাইল',
  'email': 'ই-মেইল',
  'support': 'সাপোর্ট',
  'setting': 'সেটিং',
  'rules': 'নিয়ম',
  'refer_earn': 'রেফার ও আয়',
  'get_chips': 'চিপস নিন',
  'daily_bonus_got': 'ডেইলি বোনাস +{bonus}! স্ট্রিক: {streak} দিন 🎉',
  'support_soon': 'সাপোর্ট: শীঘ্রই আসছে',
  'rules_hint': 'নিয়ম: প্রতিটি গেমের নিয়ম গেমের ভেতরে দেখুন',
  'email_value': 'ই-মেইল: support@patticircle.example',
  'balance': 'ব্যালেন্স',
  'transferable': 'ট্রান্সফারেবল',
  'bonus': 'বোনাস',
  'total': 'মোট',
  // auth
  'login': 'লগইন',
  'register': 'রেজিস্টার',
  'guest': 'গেস্ট',
  'username': 'ইউজারনেম',
  'password': 'পাসওয়ার্ড',
  'phone': 'ফোন',
  'referral_code': 'রেফারেল কোড',
  'logout': 'লগআউট',
  // profile
  'profile': 'প্রোফাইল',
  'daily_streak': 'ডেইলি স্ট্রিক',
  'referred': 'রেফার্ড',
  'refer_earn_title': 'রেফার ও আয়',
  'no_referrals': 'এখনো কেউ আপনার কোডে জয়েন করেনি।',
  'server': 'সার্ভার',
  'server_url': 'সার্ভার URL',
  'save_server_url': 'সার্ভার URL সেভ করুন',
  'saving': 'সেভ হচ্ছে…',
  'server_ok': 'সার্ভার OK: {info}',
  'server_fail': 'সার্ভারে সংযোগ হয়নি: {err}',
  'enter_server_url': 'Server URL দিন',
  'dev_seed': 'শুধু ডেভ — সিড লগইন:\nadmin / admin123 (super_admin)\ndealer1 / dealer123 (dealer)\nplayer1 / player123 (player)',
  // board selection
  'choose_board': 'বোর্ড বেছে নিন',
  'choose_board_sub': 'কোন বোর্ডে বসবেন — বুটই বোর্ড ফি',
  'auto_note': 'সব বোর্ড ভর্তি হলে “অটো” চাপুন — নতুন বোর্ড খুলে যাবে',
  'auto': 'অটো',
  'green_table': 'সবুজ টেবিল',
  'gold_table': 'সোনালি টেবিল',
  'vip_table': 'VIP টেবিল',
  'boot': 'বুট ৳{n}',
  'board': 'বোর্ড {n}',
  'seats_free': '{n}টি সিট খালি',
  'seats_taken': '{taken}/৬ জন বসে আছে',
  'live_pot': 'পট ৳{n}',
  'full': 'ভর্তি',
  'loading_boards': 'বোর্ড লোড হচ্ছে…',
  'no_boards': 'এখনো কোনো বোর্ড নেই — অটো চাপলে নতুন বোর্ড খুলবে।',
  'board_full_toast': 'এই বোর্ড ভর্তি — অন্য বোর্ডে বসানো হচ্ছে…',
  'join_failed': 'বসা গেল না: {err}',
  'tiers_failed': 'টায়ার লোড হলো না: {err}',
  // teen patti room
  'teen_patti': 'তিন পাত্তি',
  'change_board': 'বোর্ড বদলান / Change Board',
  'changing_board': 'বোর্ড বদলানো হচ্ছে…',
  'board_changed': 'বোর্ড {n}-এ গেলেন',
  'waiting_spectator': 'অপেক্ষা — পরের হাতে যোগ দেবেন',
  'waiting_spectator_sub':
      'হাতের মাঝখানে যোগ দিয়েছেন। পরের হাত শুরু না হওয়া পর্যন্ত আপনার কার্ড লুকানো থাকবে — কিছু চাপতে হবে না।',
  'waiting_players': 'খেলোয়াড়ের অপেক্ষায়…',
  'in_room': 'রুমে: {names}',
  'alone_room': 'এই রুমে আপনি একা।',
  'hand_starts_soon':
      '২য় খেলোয়াড় যোগ দেওয়ার কিছুক্ষণ পর হাত শুরু হবে। কেউ না এলে ১০ সেকেন্ড পর ২টি বট যোগ দেবে।',
  'leave': 'ছেড়ে যান',
  'try_again': 'আবার চেষ্টা করুন',
  'back_to_lobby': 'লবিতে ফিরুন',
  'could_not_join': 'রুমে যোগ দেওয়া গেল না',
  'your_turn': '⏱ আপনার পালা — {s} সেকেন্ড',
  'turn_seconds': '⏱ {s} সেকেন্ড',
  'hand_finished': 'হাত শেষ',
  'you_packed': 'আপনি প্যাক করেছেন — হাত শেষ হওয়ার অপেক্ষায়',
  'waiting_turn': 'আপনার পালার অপেক্ষায়…',
  'waiting': 'অপেক্ষা…',
  'chaal': 'চাল {n}',
  'pack': 'প্যাক',
  'show': 'শো',
  'see_cards': '👁 কার্ড দেখুন (২× চাল)',
  'see_cards_seen': '👁 কার্ড দেখুন',
  'hide_cards': '🙈 কার্ড লুকান',
  'pot': 'পট {n}',
  'pot_fee_note': 'পট: {pot}    ফি: {fee}    পেআউট: {payout}',
  'new_hand': 'নতুন হাত',
  'you_won': 'আপনি জিতলেন {n}!',
  'won': '{name} জিতেছে',
  'polling': 'পোলিং…',
  'offline': 'অফলাইন',
  'winner': 'বিজয়ী',
  'packed': 'প্যাকড',
  'seen': 'দেখা',
  'blind': 'ব্লাইন্ড',
  'empty': 'খালি',
  'bot': '🤖 বট',
  // dragon tiger
  'dragon_tiger': 'ড্রাগন বনাম টাইগার',
  'dragon': 'ড্রাগন',
  'tiger': 'টাইগার',
  'tie': 'টাই',
  'tie_odds': '৮:১',
  'one_to_one': '১:১',
  'bet_deal': 'বেট / ডিল — {n}',
  'dealing': 'ডিল হচ্ছে…',
  'bet': 'বেট: {n}',
  'betting_closed': 'বেট বন্ধ — পরের রাউন্ডের অপেক্ষা করুন',
  'waiting_next_round': 'পরের রাউন্ডের অপেক্ষায় — শীঘ্রই বেট খুলবে',
  'choose_side': 'প্রথমে Dragon, Tiger বা Tie বেছে নিন',
  'bet_too_small': 'বেটের পরিমাণ ১ এর কম হতে পারবে না',
  'insufficient': 'ব্যালেন্স যথেষ্ট নয় (Transferable: {n})',
  'bet_placed': 'বেট বসেছে: {choice} ৳{n} — শুভকামনা!',
  'round': 'রাউন্ড {n}',
  'phase_betting': 'বেট খোলা',
  'phase_dealing': 'ডিল হচ্ছে…',
  'phase_result': 'ফলাফল',
  'phase_waiting': 'অপেক্ষা',
  'table': 'টেবিল {id}',
  'history': 'ইতিহাস: এখনো কোনো রাউন্ড খেলা হয়নি',
  'road': 'শেষ {n}টি ফলাফল',
  'wins': 'জয়: ড্রাগন {d} · টাইগার {t} · টাই {tie}',
  'bot_bets': 'লাইভ বেট: 🐉 {d} · 🐯 {t} · 🤝 {tie}',
  'dragon_won': 'Dragon জিতেছে',
  'tiger_won': 'Tiger জিতেছে',
  'tie_result': 'টাই!',
  'you_won_amt': '{winner}! +{n}',
  'you_lost_amt': 'হারলেন -{n}',
  'tie_half_back': 'টাই! অর্ধেক বেট ফেরত: +{n}',
  'fee': 'ফি: {n}',
  'cards_dealt': 'কার্ড বিলি: {n}টি',
  // andar bahar
  'andar_bahar': 'আন্দার বাহার',
  'andar': 'আন্দার',
  'bahar': 'বাহার',
  'middle_card': 'মাঝের কার্ড',
  'joker': 'জোকার',
  'dealing_cards': 'কার্ড বিলি হচ্ছে…',
  'choose_andar_bahar': 'প্রথমে Andar বা Bahar বেছে নিন',
  'bet_btn': 'বেট — {n}',
  'payout_note': 'প্রথম কার্ড মিললে ০.৯:১, পরে মিললে ১:১ পেআউট',
  'andar_won': 'Andar জিতেছে',
  'bahar_won': 'Bahar জিতেছে',
  'you_won_ab': '{side} জিতেছে — আপনি জিতলেন +{n}',
  'you_lost_ab': '{side} জিতেছে — হারলেন -{n}',
  'no_history': 'এখনো কোনো রাউন্ড হয়নি',
  // errors / generic
  'error': 'ত্রুটি: {err}',
  'loading': 'লোড হচ্ছে…',
  'back': 'ফিরুন',
  'retry': 'আবার চেষ্টা করুন',
  // demo parity (every key exists in en too)
  'raise': 'রেইজ ×২',
  'sit': 'বসুন',
  'waiting_for_next_hand': 'পরের হাতের অপেক্ষায়',
  'no_coins_dealer':
      'খেলার কয়েন যথেষ্ট নয় — ডিলারের কাছ থেকে কয়েন নিন (ওয়ালেট)',
  'tournament': 'টুর্নামেন্ট',
  'spin_title': 'লাকি স্পিন',
  'spin_tap': 'স্পিন চাপুন — ভাগ্য পরীক্ষা করুন!',
  'spin': 'স্পিন',
  'cat_all': 'সব গেম',
  'cat_card': 'কার্ড গেম',
  'cat_casino': 'ক্যাসিনো',
  'cat_fun': 'মজার গেম',
  'play_now': 'এখনই খেলুন',
  'banner_sub': 'আসল খেলোয়াড়দের সঙ্গে তিন পাত্তি খেলুন — বড় পট জিতুন!',
  'live_players': '{n} জন খেলছে',
  'boards_live': '{n}টি বোর্ড',
  'live': 'লাইভ',
  'la_chaal': 'চাল',
  'la_pack': 'প্যাক',
  'la_show': 'শো',
  'la_see': 'দেখা',
  'la_raise': 'রেইজ',
  'thinking': 'ভাবছে…',
  'you_won_label': 'আপনি জিতলেন!',
  'fee_pill': 'ফি ৳{n}',
  // v2 cyan table (every key exists in en too)
  'invite': 'ইনভাইট',
  'buy': 'কিনুন',
  'tip': 'টিপ',
  'good_luck_cards': 'আপনার কার্ডের জন্য শুভকামনা',
  'boot_value': 'বুট ভ্যালু',
  'current_chaal': 'বর্তমান চাল',
  'pot_label': 'পট',
  'table_info': 'টেবিল তথ্য',
  'seated': 'বসা খেলোয়াড়',
  'camera_soon': 'ক্যামেরা: শীঘ্রই আসছে',
  'chat_soon': 'চ্যাট: শীঘ্রই আসছে',
  'see': 'দেখুন',
  'blind_amt': 'ব্লাইন্ড {n}',
  'show_amt': 'শো {n}',
};
