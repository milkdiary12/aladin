import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aladin_plus/data.dart';
import 'package:aladin_plus/insights.dart';

/// Back to an empty app, going through the same path as a backup restore.
void reset([Map<String, dynamic> data = const {}]) {
  SharedPreferences.setMockInitialValues({});
  final ok = app.restoreJson(jsonEncode({'app': 'ALADIN+', 'version': 1, 'data': data}));
  expect(ok, isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('EMI schedule: month-end dates, extra charges on the first EMI only', () {
    final l = <String, dynamic>{'type': 'emi', 'first': '2026-01-31', 'total': 3, 'emi': 1000.0, 'extra': 500.0, 'marks': <String, dynamic>{}};
    expect([for (var i = 0; i < 3; i++) instDate(l, i)], ['2026-01-31', '2026-02-28', '2026-03-31']);
    expect(instAmt(l, 0), 1500);
    expect(instAmt(l, 1), 1000);
    markInst(l, 0, 'paid');
    markInst(l, 1, 'lapsed');
    expect(loanPaid(l), 1);
    expect(loanComplete(l), isFalse);
    markInst(l, 2, 'paid');
    markInst(l, 1, 'paid');
    expect(loanComplete(l), isTrue);
  });

  test('credit line: 15 day cycles, no EMIs, next cycle opens after paying the latest', () {
    final l = <String, dynamic>{
      'type': 'credit',
      'cycle': 15,
      'first': '2026-01-01',
      'marks': <String, dynamic>{},
      'cycles': [
        {'due': '2026-01-01', 'amt': 500.0}
      ],
    };
    expect(isCredit(l), isTrue);
    expect(instCount(l), 1);
    markInst(l, 0, 'paid');
    expect(instCount(l), 2);
    expect(instDate(l, 1), '2026-01-16');
    expect(instAmt(l, 1), 0);
    expect(loanComplete(l), isFalse);
    // marking an old cycle again must not open yet another cycle
    markInst(l, 0, 'paid');
    expect(instCount(l), 2);
  });

  test('electricity: period based bills carry the balance forward in reading-date order', () {
    reset();
    app.L('bijli')
      ..add({'id': 2, 'rdate': '2026-12-01', 'ldate': '2026-11-01', 'last': 150.0, 'cur': 200.0, 'rate': 8.0, 'adj': 0.0, 'paid': 300.0})
      ..add({'id': 1, 'rdate': '2026-11-01', 'ldate': '2026-10-01', 'last': 100.0, 'cur': 150.0, 'rate': 8.0, 'adj': 0.0, 'paid': 0.0});
    final b = app.bijliBal();
    expect(b.first.e['id'], 1);
    expect(b[0].close, 400);
    expect(b[1].open, 400);
    expect(b[1].amt, 400);
    expect(b[1].close, 500);
  });

  test('milk: bakaya carries into the next month', () {
    reset();
    app.milkAll['2026-01'] = {'d': {'2026-01-01': 2.0, '2026-01-02': 2.0}, 'price': 60.0, 'paid': 0, 'date': '', 'mode': 'online', 'utr': '', 'note': ''};
    app.milkAll['2026-02'] = {'d': {'2026-02-01': 1.0}, 'price': 60.0, 'paid': 100.0, 'date': '', 'mode': 'online', 'utr': '', 'note': ''};
    final feb = app.milkChain('2026-02');
    expect(feb.open, 240);
    expect(feb.amt, 60);
    expect(feb.close, 200);
  });

  test('shopping: a purchase counts once, adds one expense and stock once', () {
    reset();
    final s = <String, dynamic>{'id': 7, 'name': 'Atta', 'qty': 5.0, 'unit': 'kg', 'est': 200.0, 'prio': 'normal', 'done': false};
    app.L('shop').add(s);
    expect(app.buyShopItem(s, 230, '2026-12-05', true), isTrue);
    expect(app.buyShopItem(s, 230, '2026-12-05', true), isFalse);
    expect(app.L('groc').length, 1);
    expect(app.L('inv').length, 1);
    expect(nd(app.L('inv').first['qty']), 5);
    expect(app.monthSpend('2026-12')['ghar'], 230);
    expect(app.pendingShopping, 0);
  });

  test('low stock is suggested once, and not while the item is already on the list', () {
    reset();
    app.L('inv').add({'id': 1, 'name': 'Oil', 'qty': 1.0, 'min': 2.0, 'unit': 'L', 'price': 0.0, 'last': '', 'log': []});
    expect(app.lowStock.length, 1);
    app.L('shop').add({'id': 2, 'name': 'Oil', 'qty': 3.0, 'unit': 'L', 'done': false, 'invId': 1});
    expect(app.lowStock, isEmpty);
  });

  test('old data is migrated without losing anything', () {
    reset({
      'cyl': {'booked': false, 'last': '2026-10-01', 'cycle': 40, 'pay': ''},
      'groc': [
        {'i': 'Rice', 's': 'Kirana', 'a': 100, 'd': '2026-12-01', 'bill': null}
      ],
      'more': [
        {'n': 'Plumber', 'a': 300}
      ],
      'bijli': [
        {'m': '2026-11', 'last': 10.0, 'cur': 30.0, 'rate': 5.0, 'adj': 0, 'paid': 0}
      ],
      'loans': [
        {'id': 1, 'name': 'Phone', 'app': 'X', 'emi': 1000, 'due': 5, 'paidN': 2, 'total': 6, 'paidMonth': ''}
      ],
      'study': {
        'hours': {'2026-12-01': 2},
        'ex': [
          {'id': 3, 'name': 'SSC', 'fee': 100, 'date': '2027-01-10', 'state': 'upcoming'}
        ],
        'vac': [],
      },
    });
    expect(app.cyl['refills'], isList);
    expect(app.cylLast, '2026-10-01');
    expect(app.L('groc').length, 2); // Rice plus the old "more" entry
    expect(app.L('groc').every((g) => g['id'] != null), isTrue);
    expect(app.L('more'), isEmpty);
    final e = app.L('bijli').first;
    expect(e['id'], isNotNull);
    expect(e['rdate'], '2026-11-01');
    expect(loanPaid(app.L('loans').first), 2);
    expect(sv(app.L('loans').first['first']), isNotEmpty);
    expect(app.SL('log').length, 1);
    expect(ni(app.SL('log').first['min']), 120);
    expect(app.SL('vac').length, 1); // old exam folded into the linked list
    // running the restore again must not duplicate anything
    final snapshot = app.backupJson();
    expect(app.restoreJson(snapshot), isTrue);
    expect(app.L('groc').length, 2);
    expect(app.SL('vac').length, 1);
    expect(app.SL('log').length, 1);
  });

  test('backup and restore round trip keeps the records', () {
    reset();
    app.L('notes').add({'id': 1, 'title': 'Gas agency', 'text': '12345', 'd': '2026-12-01', 'file': null});
    final b = app.backupJson();
    reset();
    expect(app.L('notes'), isEmpty);
    expect(app.restoreJson(b), isTrue);
    expect(app.L('notes').length, 1);
    expect(app.restoreJson('not json'), isFalse);
  });

  test('reminders never repeat an event', () {
    reset();
    app.L('todos').add({'t': 'Pay fee', 'cat': 'office', 'done': false, 'due': todayS()});
    app.L('inv').add({'id': 1, 'name': 'Oil', 'qty': 0.0, 'min': 2.0, 'unit': 'L', 'price': 0.0, 'last': '', 'log': []});
    final keys = buildReminders().map((r) => r.key).toList();
    expect(keys.toSet().length, keys.length);
    expect(keys.any((k) => k.startsWith('task:')), isTrue);
    expect(keys.any((k) => k.startsWith('stock:')), isTrue);
  });
}
