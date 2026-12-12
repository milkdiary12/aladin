import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'i18n.dart';

// ---------- small helpers ----------
String pad(int n) => n.toString().padLeft(2, '0');
String fmtD(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
DateTime today0() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String todayS() => fmtD(DateTime.now());
String mkKey(int y, int m) => '$y-${pad(m)}';
String curM() => mkKey(DateTime.now().year, DateTime.now().month);
String addM(String k, int n) {
  final p = k.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]) + n, 1);
  return mkKey(d.year, d.month);
}

int daysIn(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]) + 1, 0).day;
}

List<String> monthsBetween(String a, String b) {
  final r = <String>[];
  var k = a;
  while (k.compareTo(b) <= 0 && r.length < 120) {
    r.add(k);
    k = addM(k, 1);
  }
  return r;
}

DateTime parseD(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

int dleft(String s) => parseD(s).difference(today0()).inDays;
double nd(dynamic v) => v == null ? 0.0 : (v as num).toDouble();
int ni(dynamic v) => v == null ? 0 : (v as num).toInt();
String sv(dynamic v) => v == null ? '' : v.toString();

String inr(num n) {
  final neg = n < 0;
  final s = n.abs().round().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '${neg ? '-' : ''}₹$out';
}

String num2(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

const _mEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _mHi = ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'];
String mLabel(String k) {
  final p = k.split('-');
  final m = int.parse(p[1]) - 1;
  return '${(gLang == 'hi' ? _mHi : _mEn)[m]} ${p[0]}';
}

String dLabel(String s) {
  if (s.isEmpty) return '-';
  final d = parseD(s);
  final name = gLang == 'hi' ? _mHi[d.month - 1] : _mEn[d.month - 1].substring(0, 3);
  return '${d.day} $name ${d.year}';
}

// ---------- loan schedule helpers ----------
DateTime addMonthsClamped(DateTime d, int n) {
  final first = DateTime(d.year, d.month + n, 1);
  final dim = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, d.day > dim ? dim : d.day);
}

Map<String, dynamic> marksOf(Map<String, dynamic> l) {
  l['marks'] ??= <String, dynamic>{};
  return l['marks'] as Map<String, dynamic>;
}

int loanTotal(Map<String, dynamic> l) => ni(l['total']);
String emiDateOf(Map<String, dynamic> l, int i) => sv(l['first']).isEmpty ? todayS() : fmtD(addMonthsClamped(parseD(sv(l['first'])), i));
String lastEmiDate(Map<String, dynamic> l) => loanTotal(l) == 0 ? '' : emiDateOf(l, loanTotal(l) - 1);

int loanPaid(Map<String, dynamic> l) {
  var n = 0;
  marksOf(l).forEach((k, v) {
    if (v == 'paid') n++;
  });
  return n;
}

bool loanComplete(Map<String, dynamic> l) => loanTotal(l) > 0 && loanPaid(l) >= loanTotal(l);

/// paid, notyet, lapsed (user marked) or forgot (date passed, never marked), dueToday, future.
String instStatus(Map<String, dynamic> l, int i) {
  final m = marksOf(l)['$i'];
  if (m != null) return m as String;
  final d = dleft(emiDateOf(l, i));
  if (d < 0) return 'forgot';
  if (d == 0) return 'dueToday';
  return 'future';
}

/// Installments that need the user's attention: due today, forgotten, or marked "not yet paid".
List<int> promptIdx(Map<String, dynamic> l) {
  final out = <int>[];
  for (var i = 0; i < loanTotal(l); i++) {
    final st = instStatus(l, i);
    if (st == 'dueToday' || st == 'forgot' || st == 'notyet') out.add(i);
    if (st == 'future') break;
  }
  return out;
}

String payInfo(Map<String, dynamic> e) {
  if (nd(e['paid']) <= 0) return '';
  final p = <String>[];
  if (sv(e['date']).isNotEmpty) p.add(dLabel(sv(e['date'])));
  p.add(e['mode'] == 'cash' ? tr('cash') : tr('online'));
  if (e['mode'] != 'cash' && sv(e['utr']).isNotEmpty) p.add('UTR ${e['utr']}');
  return ' (${p.join(', ')})';
}

// ---------- computed value classes ----------
class Chain {
  final double open, amt, paid, close, litres, price;
  final int days;
  Chain(this.open, this.amt, this.paid, this.close, this.litres, this.days, this.price);
}

class Bal {
  final Map<String, dynamic> e;
  final double open, amt, close;
  Bal(this.e, this.open, this.amt, this.close);
}

class BillItem {
  final int nav;
  final String title, sub, status;
  final double amt;
  BillItem(this.nav, this.title, this.sub, this.amt, this.status);
}

double bijliAmt(Map<String, dynamic> e) => (nd(e['cur']) - nd(e['last'])) * nd(e['rate']) + nd(e['adj']);
double rentAmt(Map<String, dynamic> e) => nd(e['rent']);

// ---------- app data ----------
class AppData extends ChangeNotifier {
  Map<String, dynamic> db = _defaults();
  bool loaded = false;
  final _secure = const FlutterSecureStorage();
  enc.Key? _key;

  static Map<String, dynamic> _defaults() => {
        'profile': {'name': 'Aditya', 'lang': 'en', 'theme': 'system', 'lat': 28.6139, 'lon': 77.2090},
        'services': [],
        'svN': 0,
        'milk': <String, dynamic>{},
        'rent': [],
        'rentBase': 0,
        'bijli': [],
        'groc': [],
        'more': [],
        'cyl': {'booked': false, 'last': todayS(), 'cycle': 44, 'pay': '', 'hist': []},
        'loans': [],
        'loanId': 1,
        'loanArch': [],
        'todos': [],
        'study': {'hours': <String, dynamic>{}, 'strategy': '', 'plan': [], 'chap': [], 'vac': [], 'ex': [], 'nid': 1},
        'others': [],
        'sec': {'on': false, 'method': 'password', 'salt': '', 'h': '', 'q': 'q1', 'a': '', 'rec': ''},
      };

  // ---- persistence (AES encrypted; key lives in Android Keystore via secure storage) ----
  Future<enc.Key> _getKey() async {
    if (_key != null) return _key!;
    var s = await _secure.read(key: 'aladin_key');
    if (s == null) {
      final r = Random.secure();
      s = base64Encode(List<int>.generate(32, (_) => r.nextInt(256)));
      await _secure.write(key: 'aladin_key', value: s);
    }
    _key = enc.Key(base64Decode(s));
    return _key!;
  }

  Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final blob = sp.getString('aladin_db');
      if (blob != null) {
        final raw = base64Decode(blob);
        final iv = enc.IV(raw.sublist(0, 16));
        final e = enc.Encrypter(enc.AES(await _getKey()));
        final plain = e.decrypt(enc.Encrypted(raw.sublist(16)), iv: iv);
        _merge(jsonDecode(plain) as Map<String, dynamic>);
      }
    } catch (_) {
      // unreadable data: start fresh rather than crash
    }
    _migrate();
    gLang = sv(profile['lang']) == 'hi' ? 'hi' : 'en';
    loaded = true;
  }


  /// Older versions stored loans as a simple counter. Convert them to a dated EMI schedule.
  void _migrate() {
    for (final l in L('loans')) {
      if (sv(l['first']).isNotEmpty) continue;
      final paidN = ni(l['paidN']);
      final due = ni(l['due']) < 1 ? 1 : ni(l['due']);
      final offset = l['paidMonth'] == curM() ? paidN - 1 : paidN;
      final now = DateTime.now();
      l['first'] = fmtD(addMonthsClamped(DateTime(now.year, now.month, due > 28 ? 28 : due), -offset));
      final marks = <String, dynamic>{};
      for (var i = 0; i < paidN; i++) {
        marks['$i'] = 'paid';
      }
      l['marks'] = marks;
      l['amount'] ??= 0;
    }
  }

  void _merge(Map<String, dynamic> saved) {
    final d = _defaults();
    saved.forEach((k, v) => d[k] = v);
    db = d;
  }

  Future<void> _persist() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final iv = enc.IV.fromSecureRandom(16);
      final e = enc.Encrypter(enc.AES(await _getKey()));
      final c = e.encrypt(jsonEncode(db), iv: iv);
      await sp.setString('aladin_db', base64Encode([...iv.bytes, ...c.bytes]));
    } catch (_) {}
  }

  void changed() {
    notifyListeners();
    _persist();
  }

  // ---- accessors ----
  Map<String, dynamic> get profile => db['profile'] as Map<String, dynamic>;
  Map<String, dynamic> get study => db['study'] as Map<String, dynamic>;
  Map<String, dynamic> get sec => db['sec'] as Map<String, dynamic>;
  Map<String, dynamic> get cyl => db['cyl'] as Map<String, dynamic>;
  Map<String, dynamic> get milkAll => db['milk'] as Map<String, dynamic>;
  List<Map<String, dynamic>> L(String k) => (db[k] as List).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> SL(String k) => (study[k] as List).cast<Map<String, dynamic>>();
  String get userName => sv(profile['name']).trim().isEmpty ? 'Aditya' : sv(profile['name']).trim();
  bool get secOn => sec['on'] == true;

  ThemeMode get themeMode {
    switch (sv(profile['theme'])) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  void setLang(String l) {
    gLang = l;
    profile['lang'] = l;
    changed();
  }

  String svcName(String type) {
    for (final s in L('services')) {
      if (s['type'] == type) return sv(s['name']);
    }
    return '-';
  }

  String nextSvcId() {
    db['svN'] = ni(db['svN']) + 1;
    return 'SVC-${ni(db['svN']).toString().padLeft(3, '0')}';
  }

  // ---- milk ----
  Map<String, dynamic>? milkMonth(String k) => milkAll[k] as Map<String, dynamic>?;
  Map<String, dynamic> ensureMilk(String k, double price) {
    return milkAll.putIfAbsent(k, () => {'d': <String, dynamic>{}, 'price': price, 'paid': 0, 'date': '', 'mode': 'online', 'utr': '', 'note': ''})
        as Map<String, dynamic>;
  }

  Chain milkChain(String k) {
    final keys = milkAll.keys.toList()..sort();
    if (keys.isEmpty || k.compareTo(keys.first) < 0) return Chain(0, 0, 0, 0, 0, 0, 60);
    double bal = 0;
    late Chain res;
    for (final m in monthsBetween(keys.first, k)) {
      final s = milkMonth(m);
      double l = 0;
      int days = 0;
      if (s != null) {
        for (final v in (s['d'] as Map<String, dynamic>).values) {
          l += nd(v);
          if (nd(v) > 0) days++;
        }
      }
      final price = s == null ? 60.0 : nd(s['price']);
      final amt = l * price;
      final paid = s == null ? 0.0 : nd(s['paid']);
      final open = bal;
      bal = open + amt - paid;
      res = Chain(open, amt, paid, bal, l, days, price);
    }
    return res;
  }

  // ---- generic month-wise ledger with carry forward ----
  List<Bal> withBal(List<Map<String, dynamic>> rows, double Function(Map<String, dynamic>) amtF) {
    final l = [...rows]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    double bal = 0;
    final out = <Bal>[];
    for (final e in l) {
      final open = bal;
      final amt = amtF(e);
      bal = open + amt - nd(e['paid']);
      out.add(Bal(e, open, amt, bal));
    }
    return out;
  }

  // ---- loans ----
  String loanStatus(Map<String, dynamic> l) {
    if (loanComplete(l)) return 'paid';
    final p = promptIdx(l);
    if (p.any((i) => instStatus(l, i) != 'dueToday')) return 'missed';
    if (p.isNotEmpty) return 'upcoming';
    for (var i = 0; i < loanTotal(l); i++) {
      if (emiDateOf(l, i).startsWith(curM())) return instStatus(l, i) == 'paid' ? 'paid' : 'upcoming';
    }
    return 'upcoming';
  }

  List<Map<String, dynamic>> get activeLoans => L('loans').where((l) => !loanComplete(l)).toList();

  // ---- home bills (nav indexes: 1 milk, 2 rent, 3 bijli, 5 loan) ----
  List<BillItem> homeBills() {
    final out = <BillItem>[];
    final cm = curM();
    if (milkMonth(cm) != null) {
      final c = milkChain(cm);
      out.add(BillItem(1, '${tr('milk')} · ${svcName('milk')}', '${c.days} ${tr('days')} · ${num2(c.litres)} L', c.close > 0 ? c.close : c.amt, c.close > 0 ? 'upcoming' : 'paid'));
    }
    for (final x in withBal(L('rent'), rentAmt)) {
      if (x.e['m'] == cm) {
        out.add(BillItem(2, '${tr('rent')} · ${svcName('rent')}', '${tr('paidL')} ${inr(nd(x.e['paid']))} / ${inr(nd(x.e['rent']))}', x.close > 0 ? x.close : x.amt, x.close > 0 ? 'upcoming' : 'paid'));
      }
    }
    for (final x in withBal(L('bijli'), bijliAmt)) {
      if (x.e['m'] == cm) {
        out.add(BillItem(3, tr('bijli'), '${num2(nd(x.e['cur']) - nd(x.e['last']))} ${tr('units')}', x.close > 0 ? x.close : x.amt, x.close > 0 ? 'upcoming' : 'paid'));
      }
    }
    for (final l in L('loans')) {
      if (loanComplete(l)) continue;
      final name = sv(l['name']);
      final title = RegExp('emi', caseSensitive: false).hasMatch(name) ? name : '$name EMI';
      final over = promptIdx(l).where((i) => instStatus(l, i) != 'dueToday').toList();
      if (over.isNotEmpty) {
        out.add(BillItem(5, title, '${over.length} ${tr('emisPending')} · ${dLabel(emiDateOf(l, over.first))}', nd(l['emi']) * over.length, 'missed'));
        continue;
      }
      for (var i = 0; i < loanTotal(l); i++) {
        if (emiDateOf(l, i).startsWith(cm)) {
          final paid = instStatus(l, i) == 'paid';
          out.add(BillItem(5, title, '${tr('due')} ${dLabel(emiDateOf(l, i))} · ${loanTotal(l) - loanPaid(l)} ${tr('emiLeft')}', nd(l['emi']), paid ? 'paid' : 'upcoming'));
          break;
        }
      }
    }
    return out;
  }

  // ---- study ----
  double get studySpent {
    double s = 0;
    for (final e in SL('ex')) {
      s += nd(e['fee']);
    }
    for (final v in SL('vac')) {
      if (v['paid'] == true) s += nd(v['fee']);
    }
    return s;
  }

  int newStudyId() {
    final n = ni(study['nid']);
    study['nid'] = n + 1;
    return n;
  }

  // ---- app lock ----
  String _hash(String salt, String s) => sha256.convert(utf8.encode('$salt|$s')).toString();
  void setLock(String method, String secret, String q, String answer) {
    final r = Random.secure();
    final salt = base64Encode(List<int>.generate(12, (_) => r.nextInt(256)));
    sec['on'] = true;
    sec['method'] = method;
    sec['salt'] = salt;
    sec['h'] = _hash(salt, secret);
    sec['q'] = q;
    sec['a'] = _hash(salt, answer.trim().toLowerCase());
  }

  String newRecoveryCode() {
    const ch = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    String part() => List.generate(4, (_) => ch[r.nextInt(ch.length)]).join();
    final code = 'ALDN-${part()}-${part()}';
    sec['rec'] = _hash(sv(sec['salt']), code);
    return code;
  }

  bool checkSecret(String s) => _hash(sv(sec['salt']), s) == sv(sec['h']);
  bool checkAnswer(String s) => _hash(sv(sec['salt']), s.trim().toLowerCase()) == sv(sec['a']);
  bool checkRecovery(String s) => _hash(sv(sec['salt']), s.trim().toUpperCase()) == sv(sec['rec']);
  void resetSecret(String s) => sec['h'] = _hash(sv(sec['salt']), s);
  void disableLock() {
    db['sec'] = _defaults()['sec'];
  }

  // ---- backup ----
  String backupJson() => jsonEncode({'app': 'ALADIN+', 'version': 1, 'saved': DateTime.now().toIso8601String(), 'data': db});
  bool restoreJson(String s) {
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      if (m['app'] != 'ALADIN+') return false;
      _merge(m['data'] as Map<String, dynamic>);
      gLang = sv(profile['lang']) == 'hi' ? 'hi' : 'en';
      changed();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final AppData app = AppData();
