import 'package:flutter/material.dart';

/// Modular Spaces: the single place that says which screen (route id) belongs to which space,
/// which spaces appear as bottom tabs, and where Back goes.
///
/// Route ids are the same numbers the app has always used with the global `nav` notifier. They are
/// part of the app's behaviour (saved nowhere, but used by every screen that calls `nav.value = …`),
/// so they are never renumbered. A new feature adds a new id here and registers it in exactly one
/// space; no other file has to learn about tabs or back handling.
///
/// Spaces stay independent of each other:
///  * Household owns Overview, Milk, Rent, Electricity, Records, Inventory/Shopping and Notes.
///  * Study owns only its own routes, so Focus Mode and Study Analytics can be added to its set later
///    without touching Household, Tasks or More.
///  * More holds the utility screens (Loans, Other expenses, Settings, Reminders, Reports).
///  * An assistant experience (Genie) would be registered here as its own space or route when it is
///    built; this file does not add one.
abstract final class Routes {
  static const int home = 0;
  static const int milk = 1;
  static const int rent = 2;
  static const int bijli = 3;
  static const int householdRecords = 4;
  static const int loans = 5;
  static const int todo = 6;
  static const int study = 7;
  static const int other = 8;
  static const int settings = 9;
  static const int householdOverview = 10;
  static const int more = 11;
  static const int inventory = 12;
  static const int notes = 13;
  static const int reminders = 14;
  static const int search = 15;
  static const int reports = 16;
}

enum Space { home, household, study, tasks, more }

class SpaceDef {
  final Space space;

  /// Route opened when the bottom tab of this space is tapped.
  final int entry;

  /// Translation key of the tab label.
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;

  /// Every route id this space owns (the entry route included).
  final Set<int> routes;

  const SpaceDef({
    required this.space,
    required this.entry,
    required this.labelKey,
    required this.icon,
    required this.selectedIcon,
    required this.routes,
  });
}

/// Bottom navigation order: Home, Household, Study, Tasks, More.
const List<SpaceDef> kSpaces = [
  SpaceDef(
    space: Space.home,
    entry: Routes.home,
    labelKey: 'home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    routes: {Routes.home, Routes.search},
  ),
  SpaceDef(
    space: Space.household,
    entry: Routes.householdOverview,
    labelKey: 'hHousehold',
    icon: Icons.house_outlined,
    selectedIcon: Icons.house_rounded,
    routes: {
      Routes.householdOverview,
      Routes.milk,
      Routes.rent,
      Routes.bijli,
      Routes.householdRecords,
      Routes.inventory,
      Routes.notes,
    },
  ),
  SpaceDef(
    space: Space.study,
    entry: Routes.study,
    labelKey: 'study',
    icon: Icons.school_outlined,
    selectedIcon: Icons.school_rounded,
    routes: {Routes.study},
  ),
  SpaceDef(
    space: Space.tasks,
    entry: Routes.todo,
    labelKey: 'todo',
    icon: Icons.check_circle_outline,
    selectedIcon: Icons.check_circle_rounded,
    routes: {Routes.todo},
  ),
  SpaceDef(
    space: Space.more,
    entry: Routes.more,
    labelKey: 'hMore',
    icon: Icons.apps_outlined,
    selectedIcon: Icons.apps_rounded,
    routes: {Routes.more, Routes.loans, Routes.other, Routes.settings, Routes.reminders, Routes.reports},
  ),
];

/// Screens that go back to a parent screen. Every other screen goes back to Home.
const Map<int, int> kBackTarget = {
  Routes.loans: Routes.more,
  Routes.other: Routes.more,
  Routes.settings: Routes.more,
  Routes.reminders: Routes.more,
  Routes.reports: Routes.more,
};

/// The space that owns a route. An unknown route id belongs to More, as it always has.
Space spaceOf(int route) {
  for (final s in kSpaces) {
    if (s.routes.contains(route)) return s.space;
  }
  return Space.more;
}

/// Position of the owning space in the bottom navigation bar.
int tabIndexOf(int route) {
  final owner = spaceOf(route);
  return kSpaces.indexWhere((s) => s.space == owner);
}

/// Where the system Back button goes from [route].
int backTarget(int route) => kBackTarget[route] ?? Routes.home;

/// Consistency problems in the registry (empty when it is sound). Used by the tests.
List<String> spaceProblems() {
  final problems = <String>[];
  final owner = <int, Space>{};
  final seenSpaces = <Space>{};
  for (final s in kSpaces) {
    if (!seenSpaces.add(s.space)) problems.add('space ${s.space.name} is registered twice');
    if (!s.routes.contains(s.entry)) problems.add('entry ${s.entry} of ${s.space.name} is not one of its routes');
    for (final r in s.routes) {
      final prev = owner[r];
      if (prev != null) problems.add('route $r is owned by both ${prev.name} and ${s.space.name}');
      owner[r] = s.space;
    }
  }
  kBackTarget.forEach((from, to) {
    if (!owner.containsKey(from)) problems.add('back route $from is not owned by any space');
    if (!owner.containsKey(to)) problems.add('back target $to is not owned by any space');
    if (from == to) problems.add('route $from goes back to itself');
  });
  return problems;
}
