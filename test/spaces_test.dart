import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aladin_plus/spaces.dart';

/// The mapping the app used before Modular Spaces (main.dart `_tabOf`), kept here as a fixed oracle.
int legacyTabOf(int i) {
  if (i == 0 || i == 6 || i == 7) return i;
  if (i == 15) return 0;
  if (i == 10 || i == 12 || i == 13 || (i >= 1 && i <= 4)) return 10;
  return 11;
}

/// The Back behaviour the app used before (main.dart PopScope).
int legacyBack(int idx) => (idx == 5 || idx == 8 || idx == 9 || idx == 14 || idx == 16) ? 11 : 0;

void main() {
  group('Modular Spaces registry', () {
    test('registry is consistent: unique spaces, unique route owners, valid back targets', () {
      expect(spaceProblems(), isEmpty);
    });

    test('bottom navigation keeps its five tabs, order, entry routes and labels', () {
      expect(kSpaces.map((s) => s.space).toList(), [Space.home, Space.household, Space.study, Space.tasks, Space.more]);
      expect(kSpaces.map((s) => s.entry).toList(), [0, 10, 7, 6, 11]);
      expect(kSpaces.map((s) => s.labelKey).toList(), ['home', 'hHousehold', 'study', 'todo', 'hMore']);
      expect(kSpaces.every((s) => s.icon is IconData && s.selectedIcon is IconData), isTrue);
    });

    test('route ids keep their original numbers', () {
      expect([
        Routes.home, Routes.milk, Routes.rent, Routes.bijli, Routes.householdRecords, Routes.loans, Routes.todo,
        Routes.study, Routes.other, Routes.settings, Routes.householdOverview, Routes.more, Routes.inventory,
        Routes.notes, Routes.reminders, Routes.search, Routes.reports,
      ], List<int>.generate(17, (i) => i));
    });

    test('every known route and a range of unknown ids select the same tab as before', () {
      for (final id in [for (var i = -3; i <= 40; i++) i]) {
        final tab = kSpaces[tabIndexOf(id)].entry;
        expect(tab, legacyTabOf(id), reason: 'route $id');
      }
    });

    test('Back goes where it went before for every route id', () {
      for (final id in [for (var i = -3; i <= 40; i++) i]) {
        expect(backTarget(id), legacyBack(id), reason: 'route $id');
      }
    });

    test('Household still groups overview, milk, rent, electricity, records, inventory and notes', () {
      final household = kSpaces.firstWhere((s) => s.space == Space.household);
      expect(household.routes, {
        Routes.householdOverview, Routes.milk, Routes.rent, Routes.bijli,
        Routes.householdRecords, Routes.inventory, Routes.notes,
      });
      for (final r in household.routes) {
        expect(spaceOf(r), Space.household);
      }
    });

    test('Study is independent: it owns only its own route and shares nothing', () {
      final study = kSpaces.firstWhere((s) => s.space == Space.study);
      expect(study.routes, {Routes.study});
      for (final other in kSpaces.where((s) => s.space != Space.study)) {
        expect(other.routes.intersection(study.routes), isEmpty);
      }
      expect(spaceOf(Routes.study), Space.study);
      expect(spaceOf(Routes.todo), Space.tasks);
    });

    test('utility screens stay under More and go back to More', () {
      for (final r in [Routes.loans, Routes.other, Routes.settings, Routes.reminders, Routes.reports]) {
        expect(spaceOf(r), Space.more);
        expect(backTarget(r), Routes.more);
      }
      expect(spaceOf(Routes.search), Space.home);
      expect(spaceOf(99), Space.more);
    });

    test('every known route is owned by exactly one space', () {
      for (var id = 0; id <= 16; id++) {
        final owners = kSpaces.where((s) => s.routes.contains(id)).length;
        expect(owners, 1, reason: 'route $id');
      }
    });
  });
}
