import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';

/// The parts of Home below the budget cards that can be moved or hidden.
enum HomeSection {
  quickActions('Quick actions'),
  alerts('Budget alerts'),
  topCategories('Top categories'),
  recent('Recent transactions');

  const HomeSection(this.label);

  final String label;
}

/// Order of the sections and which are hidden.
class HomeLayout {
  const HomeLayout({this.order = HomeSection.values, this.hidden = const <HomeSection>{}});

  final List<HomeSection> order;
  final Set<HomeSection> hidden;

  List<HomeSection> get visible => <HomeSection>[
        for (final s in order)
          if (!hidden.contains(s)) s,
      ];

  HomeLayout toggle(HomeSection s) =>
      HomeLayout(order: order, hidden: hidden.contains(s) ? ({...hidden}..remove(s)) : {...hidden, s});

  /// Moves [s] one place up (-1) or down (1); nothing happens at the ends.
  HomeLayout move(HomeSection s, int by) {
    final from = order.indexOf(s);
    final to = from + by;
    if (to < 0 || to >= order.length) return this;
    final next = [...order]
      ..removeAt(from)
      ..insert(to, s);
    return HomeLayout(order: next, hidden: hidden);
  }

  /// A hidden section is written with a leading `-`.
  List<String> encode() => <String>[for (final s in order) '${hidden.contains(s) ? '-' : ''}${s.name}'];

  /// Unknown names are dropped and sections added by a later version are appended.
  static HomeLayout decode(List<String>? raw) {
    final order = <HomeSection>[];
    final hidden = <HomeSection>{};
    for (final item in raw ?? const <String>[]) {
      final off = item.startsWith('-');
      final name = off ? item.substring(1) : item;
      for (final s in HomeSection.values) {
        if (s.name == name && !order.contains(s)) {
          order.add(s);
          if (off) hidden.add(s);
        }
      }
    }
    order.addAll(HomeSection.values.where((s) => !order.contains(s)));
    return HomeLayout(order: order, hidden: hidden);
  }
}

/// Kept on this phone, per profile (like the notification read state); it is not synced.
class HomeLayoutController extends AsyncNotifier<HomeLayout> {
  String get _key => 'home.layout.${ref.read(notificationScopeProvider)}';

  @override
  Future<HomeLayout> build() async {
    final scope = ref.watch(notificationScopeProvider);
    try {
      final prefs = await SharedPreferences.getInstance();
      return HomeLayout.decode(prefs.getStringList('home.layout.$scope'));
    } catch (_) {
      return const HomeLayout();
    }
  }

  Future<void> change(HomeLayout next) async {
    state = AsyncData<HomeLayout>(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.encode());
  }
}

final AsyncNotifierProvider<HomeLayoutController, HomeLayout> homeLayoutProvider =
    AsyncNotifierProvider<HomeLayoutController, HomeLayout>(HomeLayoutController.new);
