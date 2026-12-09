import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/features/home/application/home_layout.dart';

/// Which parts of Home show, and in what order.
class HomeLayoutPage extends ConsumerWidget {
  const HomeLayoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(homeLayoutProvider).valueOrNull ?? const HomeLayout();
    final controller = ref.read(homeLayoutProvider.notifier);
    final bm = context.bm;
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Home layout', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Text('The budget cards stay at the top. Move or hide the rest.', style: context.bmText.body),
                const SizedBox(height: 12),
                for (final (i, s) in layout.order.indexed) ...<Widget>[
                  BmCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(s.label,
                              style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w700)),
                        ),
                        IconButton(
                          tooltip: 'Move ${s.label} up',
                          icon: const Icon(Icons.arrow_upward_rounded),
                          onPressed: i == 0 ? null : () => controller.change(layout.move(s, -1)),
                        ),
                        IconButton(
                          tooltip: 'Move ${s.label} down',
                          icon: const Icon(Icons.arrow_downward_rounded),
                          onPressed:
                              i == layout.order.length - 1 ? null : () => controller.change(layout.move(s, 1)),
                        ),
                        Semantics(
                          label: 'Show ${s.label}',
                          child: Switch(
                            value: !layout.hidden.contains(s),
                            onChanged: (_) => controller.change(layout.toggle(s)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
