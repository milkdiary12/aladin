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

/// Parses 'yyyy-MM-dd'. Bad or empty input gives today instead of crashing a screen.
DateTime parseD(String s) {
  try {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  } catch (_) {
    return today0();
  }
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

bool isCredit(Map<String, dynamic> l) => l['type'] == 'credit';
int loanTotal(Map<String, dynamic> l) => ni(l['total']);
List<dynamic> cyclesOf(Map<String, dynamic> l) {
  l['cycles'] ??= <dynamic>[];
  return l['cycles'] as List<dynamic>;
}

/// Number of dated payments: EMIs for a loan, billing cycles for a credit line.
int instCount(Map<String, dynamic> l) => isCredit(l) ? cyclesOf(l).length : loanTotal(l);
String emiDateOf(Map<String, dynamic> l, int i) => sv(l['first']).isEmpty ? todayS() : fmtD(addMonthsClamped(parseD(sv(l['first'])), i));
String instDate(Map<String, dynamic> l, int i) => isCredit(l) ? sv((cyclesOf(l)[i] as Map)['due']) : emiDateOf(l, i);

/// Amount of one payment. The first EMI carries the one-time extra charges.
double instAmt(Map<String, dynamic> l, int i) {
  if (isCredit(l)) return nd((cyclesOf(l)[i] as Map)['amt']);
  return nd(l['emi']) + (i == 0 ? nd(l['extra']) : 0);
}

String lastEmiDate(Map<String, dynamic> l) => instCount(l) == 0 ? '' : instDate(l, instCount(l) - 1);

int loanPaid(Map<String, dynamic> l) {
  var n = 0;
  marksOf(l).forEach((k, v) {
    if (v == 'paid') n++;
  });
  return n;
}

bool loanComplete(Map<String, dynamic> l) => !isCredit(l) && loanTotal(l) > 0 && loanPaid(l) >= loanTotal(l);

/// paid, notyet, lapsed (user marked) or forgot (date passed, never marked), dueToday, future.
String instStatus(Map<String, dynamic> l, int i) {
  final m = marksOf(l)['$i'];
  if (m != null) return m as String;
  final d = dleft(instDate(l, i));
  if (d < 0) return 'forgot';
  if (d == 0) return 'dueToday';
  return 'future';
}

/// Payments that need the user's attention: due today, forgotten, or marked "not yet paid".
List<int> promptIdx(Map<String, dynamic> l) {
  final out = <int>[];
  for (var i = 0; i < instCount(l); i++) {
    final st = instStatus(l, i);
    if (st == 'dueToday' || st == 'forgot' || st == 'notyet') out.add(i);
    if (st == 'future') break;
  }
  return out;
}

/// Set (or clear with null) the status of one payment. Paying the latest credit cycle opens the next one.
void markInst(Map<String, dynamic> l, int i, String? status) {
  final m = marksOf(l);
  final pd = (l['pd'] ??= <String, dynamic>{}) as Map<String, dynamic>;
  if (status == null) {
    m.remove('$i');
    pd.remove('$i');
  } else {
    m['$i'] = status;
    if (status == 'paid') {
      pd['$i'] = todayS();
    } else {
      pd.remove('$i');
    }
  }
  if (isCredit(l) && status == 'paid' && i == instCount(l) - 1) {
    final days = ni(l['cycle']) <= 0 ? 15 : ni(l['cycle']);
    cyclesOf(l).add({'due': fmtD(parseD(instDate(l, i)).add(Duration(days: days))), 'amt': 0});
  }
}

/// Date used to sort loans: the next payment that still needs doing.
String nextDueDate(Map<String, dynamic> l) {
  for (var i = 0; i < instCount(l); i++) {
    final s = marksOf(l)['$i'];
    if (s != 'paid' && s != 'lapsed') return instDate(l, i);
  }
  return '9999-12-31';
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
        'inv': [],
        'shop': [],
        'notes': [],
        'hhInfo': {'property': '', 'landlord': '', 'rentDue': 5, 'provider': '', 'meter': '', 'elecDue': 15, 'supplier': ''},
        'cyl': {'booked': false, 'last': '', 'cycle': 44, 'pay': '', 'hist': [], 'refills': []},
        'loans': [],
        'loanId': 1,
        'loanArch': [],
        'todos': [],
        'study': {'streams': <String, dynamic>{}, 'log': [], 'target': {'daily': 0, 'weekly': 0}, 'subjects': [], 'mocks': [], 'hours': <String, dynamic>{}, 'strategy': '', 'plan': [], 'chap': [], 'vac': [], 'ex': [], 'nid': 1, 'qual': [], 'rejected': [], 'pending': [], 'lastCheck': ''},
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


  /// Brings data saved by older versions up to the current shape.
  void _migrate() {
    cyl['hist'] ??= <dynamic>[];
    if (cyl['refills'] == null) {
      var k = 0;
      cyl['refills'] = [
        for (final h in (cyl['hist'] as List)) {'id': DateTime.now().millisecondsSinceEpoch + (k++), 'd': h.toString(), 'amt': 0.0, 'note': ''}
      ];
    }
    // household record: ids, categories, reminders; old "more expenses" become normal entries
    var gk = 0;
    for (final g in L('groc')) {
      g['id'] ??= DateTime.now().millisecondsSinceEpoch + 100000 + (gk++);
      g['cat'] ??= 'grocery';
      g['note'] ??= '';
      g['rem'] ??= '';
      g['remDone'] ??= false;
    }
    final more = db['more'] as List;
    for (final x in more.cast<Map<String, dynamic>>()) {
      (db['groc'] as List).add({'id': DateTime.now().millisecondsSinceEpoch + 200000 + (gk++), 'i': sv(x['n']), 's': '', 'a': nd(x['a']), 'd': todayS(), 'bill': null, 'cat': 'other', 'note': '', 'rem': '', 'remDone': false});
    }
    more.clear();
    // loans: counter -> dated schedule; default type
    for (final l in L('loans')) {
      l['type'] ??= 'emi';
      if (isCredit(l) || sv(l['first']).isNotEmpty) continue;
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
    // electricity: every bill gets an id and a reading date
    var n = 0;
    for (final e in L('bijli')) {
      n++;
      if (e['id'] == null) e['id'] = DateTime.now().millisecondsSinceEpoch + n;
      if (sv(e['rdate']).isEmpty) e['rdate'] = '${e['m']}-01';
      e['ldate'] ??= '';
      e['mode'] ??= 'online';
      e['utr'] ??= '';
    }
    // study: qualification, rejected list, one linked list of vacancies and exams
    final st = study;
    st['qual'] ??= <dynamic>[];
    st['streams'] ??= <String, dynamic>{};
    // old per-day hours become study sessions, once
    final oldH = st['hours'];
    if (oldH is Map && oldH.isNotEmpty) {
      var k = 0;
      oldH.forEach((day, v) {
        final h = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
        if (h > 0) (st['log'] as List).add({'id': DateTime.now().millisecondsSinceEpoch + (k++), 'd': '$day', 'subj': 0, 'min': (h * 60).round()});
      });
      st['hours'] = <String, dynamic>{};
    }
    st['rejected'] ??= <dynamic>[];
    st['pending'] ??= <dynamic>[];
    st['lastCheck'] ??= '';
    final vac = st['vac'] as List;
    for (final v in vac.cast<Map<String, dynamic>>()) {
      v['stage'] ??= 'open';
      v['updates'] ??= <dynamic>[];
      v['url'] ??= '';
      v['correction'] ??= '';
      if (v['examDate'] == null) v['examDate'] = sv(v['exam']);
      v['appeared'] ??= false;
      v['res'] ??= '';
      v['qual'] ??= '';
    }
    final ex = st['ex'] as List;
    for (final e in ex.cast<Map<String, dynamic>>()) {
      vac.add({
        'id': e['id'],
        'name': e['name'],
        'fee': e['fee'],
        'last': '',
        'filled': true,
        'paid': true,
        'stage': 'applied',
        'examDate': sv(e['date']),
        'appeared': e['state'] == 'given',
        'res': sv(e['res']),
        'updates': <dynamic>[],
        'url': '',
        'correction': '',
        'qual': '',
      });
    }
    ex.clear();
  }

  void _merge(Map<String, dynamic> saved) {
    final d = _defaults();
    _deep(d, saved);
    db = d;
  }

  void _deep(Map<String, dynamic> base, Map<String, dynamic> over) {
    over.forEach((k, v) {
      if (base[k] is Map<String, dynamic> && v is Map<String, dynamic>) {
        _deep(base[k] as Map<String, dynamic>, v);
      } else {
        base[k] = v;
      }
    });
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
  List<Bal> withBal(List<Map<String, dynamic>> rows, double Function(Map<String, dynamic>) amtF, {String sortKey = 'm'}) {
    final l = [...rows]..sort((a, b) => sv(a[sortKey]).compareTo(sv(b[sortKey])));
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

  /// Household spending of one month by category. Reads the original records, nothing is stored twice.
  Map<String, double> monthSpend(String m) {
    final out = <String, double>{'milk': 0, 'rent': 0, 'bijli': 0, 'ghar': 0, 'gas': 0};
    if (milkMonth(m) != null) out['milk'] = milkChain(m).amt;
    for (final r in L('rent')) {
      if (r['m'] == m) out['rent'] = out['rent']! + rentAmt(r);
    }
    for (final e in L('bijli')) {
      if (sv(e['rdate']).startsWith(m)) out['bijli'] = out['bijli']! + bijliAmt(e);
    }
    for (final g in L('groc')) {
      if (sv(g['d']).startsWith(m)) out['ghar'] = out['ghar']! + nd(g['a']);
    }
    for (final r in refills) {
      if (sv(r['d']).startsWith(m)) out['gas'] = out['gas']! + nd(r['amt']);
    }
    return out;
  }

  Map<String, dynamic> get hhInfo => db['hhInfo'] as Map<String, dynamic>;

  /// Payments made against the bills of one month (milk, rent, electricity). Read from the original records.
  List<Map<String, dynamic>> paymentsOf(String m) {
    final out = <Map<String, dynamic>>[];
    final mk = milkMonth(m);
    if (mk != null && nd(mk['paid']) > 0) out.add({'src': 'milk', 'date': sv(mk['date']), 'amt': nd(mk['paid']), 'mode': sv(mk['mode'])});
    for (final r in L('rent')) {
      if (r['m'] == m && nd(r['paid']) > 0) out.add({'src': 'rent', 'date': sv(r['date']), 'amt': nd(r['paid']), 'mode': sv(r['mode'])});
    }
    for (final e in L('bijli')) {
      if (sv(e['rdate']).startsWith(m) && nd(e['paid']) > 0) out.add({'src': 'bijli', 'date': sv(e['date']), 'amt': nd(e['paid']), 'mode': sv(e['mode'])});
    }
    out.sort((a, b) => sv(b['date']).compareTo(sv(a['date'])));
    return out;
  }

  // ---- inventory and shopping ----
  /// Inventory items at or below their minimum stock that are not already waiting on the shopping list.
  List<Map<String, dynamic>> get lowStock {
    final pending = {for (final s in L('shop')) if (s['done'] != true && s['invId'] != null) s['invId']};
    return L('inv').where((i) => nd(i['min']) > 0 && nd(i['qty']) <= nd(i['min']) && !pending.contains(i['id'])).toList();
  }

  int get pendingShopping => L('shop').where((s) => s['done'] != true).length;

  /// Records a purchase once: marks the shopping item bought, adds ONE household expense, and optionally adds stock.
  /// Returns false if the item was already bought, so nothing is counted twice.
  bool buyShopItem(Map<String, dynamic> s, double amount, String date, bool updateStock) {
    if (s['done'] == true) return false;
    final expId = DateTime.now().millisecondsSinceEpoch;
    L('groc').add({'id': expId, 'i': sv(s['name']), 's': '', 'a': amount, 'd': date, 'bill': null, 'cat': 'grocery', 'note': '', 'rem': '', 'remDone': false, 'shopId': s['id']});
    s['done'] = true;
    s['doneDate'] = date;
    s['expId'] = expId;
    s['paidAmt'] = amount;
    if (updateStock) {
      final qty = nd(s['qty']);
      Map<String, dynamic>? inv;
      for (final i in L('inv')) {
        if (i['id'] == s['invId'] || sv(i['name']).toLowerCase() == sv(s['name']).toLowerCase()) {
          inv = i;
          break;
        }
      }
      if (inv == null) {
        inv = {'id': expId + 1, 'name': sv(s['name']), 'cat': 'grocery', 'qty': 0.0, 'unit': sv(s['unit']), 'min': 0.0, 'price': 0.0, 'last': '', 'log': <dynamic>[]};
        L('inv').add(inv);
      }
      inv['qty'] = nd(inv['qty']) + qty;
      inv['last'] = date;
      if (qty > 0) inv['price'] = amount / qty;
      (inv['log'] as List).add({'d': date, 'delta': qty, 'why': 'buy', 'expId': expId});
      s['invId'] = inv['id'];
    }
    changed();
    return true;
  }

  List<Map<String, dynamic>> get refills => (cyl['refills'] as List).cast<Map<String, dynamic>>();

  /// Date of the latest cylinder refill (from the records, or the manually set first date).
  String get cylLast {
    final d = refills.map((r) => sv(r['d'])).where((x) => x.isNotEmpty).toList()..sort();
    return d.isEmpty ? sv(cyl['last']) : d.last;
  }

  List<Bal> bijliBal() => withBal(L('bijli'), bijliAmt, sortKey: 'rdate');

  // ---- loans ----
  String loanStatus(Map<String, dynamic> l) {
    if (loanComplete(l)) return 'paid';
    final p = promptIdx(l);
    if (p.any((i) => instStatus(l, i) != 'dueToday')) return 'missed';
    if (p.isNotEmpty) return 'upcoming';
    for (var i = 0; i < instCount(l); i++) {
      if (instDate(l, i).startsWith(curM())) return instStatus(l, i) == 'paid' ? 'paid' : 'upcoming';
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
    // Rent for this month not entered yet: show it as a pending bill using the standard rent and any carried balance.
    final rb = nd(db['rentBase']);
    if (rb > 0 && L('rent').every((r) => r['m'] != cm)) {
      final rows = withBal(L('rent'), rentAmt);
      final carry = rows.isEmpty ? 0.0 : rows.last.close;
      final dueDay = ni(hhInfo['rentDue']) <= 0 ? 5 : ni(hhInfo['rentDue']);
      final late = DateTime.now().day > dueDay;
      out.add(BillItem(2, '${tr('rent')} · ${svcName('rent')}', '${tr('due')} ${dueDay}/${cm.substring(5)}', rb + (carry > 0 ? carry : 0), late ? 'missed' : 'upcoming'));
    }
    for (final x in withBal(L('rent'), rentAmt)) {
      if (x.e['m'] == cm) {
        out.add(BillItem(2, '${tr('rent')} · ${svcName('rent')}', '${tr('paidL')} ${inr(nd(x.e['paid']))} / ${inr(nd(x.e['rent']))}', x.close > 0 ? x.close : x.amt, x.close > 0 ? 'upcoming' : 'paid'));
      }
    }
    final bb = bijliBal();
    if (bb.isNotEmpty) {
      final x = bb.last;
      if (sv(x.e['rdate']).startsWith(cm) || x.close > 0) {
        out.add(BillItem(3, tr('bijli'), '${num2(nd(x.e['cur']) - nd(x.e['last']))} ${tr('units')} · ${dLabel(sv(x.e['rdate']))}', x.close > 0 ? x.close : x.amt, x.close > 0 ? 'upcoming' : 'paid'));
      }
    }
    for (final l in L('loans')) {
      if (loanComplete(l)) continue;
      final name = sv(l['name']);
      final title = isCredit(l) || RegExp('emi', caseSensitive: false).hasMatch(name) ? name : '$name EMI';
      final over = promptIdx(l).where((i) => instStatus(l, i) != 'dueToday').toList();
      if (over.isNotEmpty) {
        double amt = 0;
        for (final i in over) {
          amt += instAmt(l, i);
        }
        out.add(BillItem(5, title, '${over.length} ${tr('emisPending')} · ${dLabel(instDate(l, over.first))}', amt, 'missed'));
        continue;
      }
      for (var i = 0; i < instCount(l); i++) {
        if (instDate(l, i).startsWith(cm)) {
          final paid = instStatus(l, i) == 'paid';
          final left = isCredit(l) ? tr('typeCredit') : '${loanTotal(l) - loanPaid(l)} ${tr('emiLeft')}';
          out.add(BillItem(5, title, '${tr('due')} ${dLabel(instDate(l, i))} · $left', instAmt(l, i), paid ? 'paid' : 'upcoming'));
          break;
        }
      }
    }
    return out;
  }

  // ---- study ----
  double get studySpent {
    double t = 0;
    for (final v in SL('vac')) {
      if (v['paid'] == true) t += nd(v['fee']);
    }
    return t;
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
      _migrate();
      gLang = sv(profile['lang']) == 'hi' ? 'hi' : 'en';
      changed();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final AppData app = AppData();
