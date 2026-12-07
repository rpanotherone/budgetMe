import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'dart:async';

import 'package:spenticals/core/widgets/brand/bm_logo.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _activeIndex = 0;

  bool get _isLastSlide => _activeIndex == _slides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish(String route) async {
    await ref.read(onboardingStorageProvider).markSeen();

    if (!mounted) {
      return;
    }

    context.go(route);
  }

  void _handlePrimaryAction() {
    if (_isLastSlide) {
      unawaited(_finish('/register'));
      return;
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Large text or a short screen: the whole page scrolls (slides get a fixed height) instead of overflowing.
    final scrollAll = bmScrollWholePage(context);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: BmLogo(),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => _finish('/register'),
              style: TextButton.styleFrom(
                foregroundColor: context.bm.textSecondary,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Skip'),
            ),
          ],
        ),
        (scrollAll
            ? (Widget w) => SizedBox(height: 460, child: w)
            : (Widget w) => Expanded(child: w))(
          PageView.builder(
            controller: _pageController,
            onPageChanged: (int index) {
              setState(() {
                _activeIndex = index;
              });
            },
            itemCount: _slides.length,
            itemBuilder: (BuildContext context, int index) {
              return _OnboardingSlideView(slide: _slides[index]);
            },
          ),
        ),
        _SlideIndicator(activeIndex: _activeIndex, count: _slides.length),
        const SizedBox(height: 24),
        BmButton(
          label: _isLastSlide ? 'Get Started' : 'Next',
          icon: _isLastSlide
              ? Icons.arrow_forward_rounded
              : Icons.chevron_right_rounded,
          onPressed: _handlePrimaryAction,
        ),
        const SizedBox(height: 8),
        BmButton(
          label: 'I already have an account',
          variant: BmButtonVariant.ghost,
          onPressed: () => _finish('/otp'),
        ),
      ],
    );
    return BmScreen(
      gradient: true,
      child: scrollAll ? SingleChildScrollView(child: column) : column,
    );
  }
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    // Scrolls (instead of overflowing) on short screens, landscape and large text.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: _content(context)),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Spacer(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.bm.tone(slide.tone).withValues(alpha: 0.18),
            border: Border.all(
                color: context.bm.tone(slide.tone).withValues(alpha: 0.38)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: SizedBox(
            width: 64,
            height: 64,
            child: Icon(
              slide.icon,
              color: context.bm.glyph(slide.tone),
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(slide.title, style: context.bmText.title),
        const SizedBox(height: 10),
        Text(slide.body, style: context.bmText.body),
        const SizedBox(height: 22),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: slide.pills
              .map(
                (_OnboardingPill pill) => BmPill(
                  label: pill.label,
                  color: context.bm.tone(pill.tone),
                  icon: pill.icon,
                ),
              )
              .toList(growable: false),
        ),
        const Spacer(),
      ],
    );
  }
}

class _SlideIndicator extends StatelessWidget {
  const _SlideIndicator({
    required this.activeIndex,
    required this.count,
  });

  final int activeIndex;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Page ${activeIndex + 1} of $count',
      excludeSemantics: true,
      child: _dots(context),
    );
  }

  Widget _dots(BuildContext context) {
    return Row(
      children: List<Widget>.generate(count, (int index) {
        final bool isActive = index == activeIndex;

        return Padding(
          padding: EdgeInsets.only(right: index == count - 1 ? 0 : 6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: isActive ? 24 : 7,
            height: 5,
            decoration: BoxDecoration(
              color: isActive
                  ? context.bm.accentText
                  : context.bm.textPrimary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        );
      }),
    );
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.title,
    required this.body,
    required this.icon,
    required this.tone,
    required this.pills,
  });

  final String title;
  final String body;
  final IconData icon;
  final BmTone tone;
  final List<_OnboardingPill> pills;
}

class _OnboardingPill {
  const _OnboardingPill({
    required this.label,
    required this.tone,
    required this.icon,
  });

  final String label;
  final BmTone tone;
  final IconData icon;
}

const List<_OnboardingSlide> _slides = <_OnboardingSlide>[
  _OnboardingSlide(
    title: 'Plan smarter,\nspend better',
    body:
        'Track budgets, investments, and group expenses all in one place. Works offline too.',
    icon: Icons.pie_chart_rounded,
    tone: BmTone.accent,
    pills: <_OnboardingPill>[
      _OnboardingPill(
        label: 'Group plans',
        tone: BmTone.accent,
        icon: Icons.groups_rounded,
      ),
      _OnboardingPill(
        label: 'Works offline',
        tone: BmTone.success,
        icon: Icons.wifi_off_rounded,
      ),
      _OnboardingPill(
        label: 'AI insights',
        tone: BmTone.amber,
        icon: Icons.auto_awesome_rounded,
      ),
      _OnboardingPill(
        label: 'Smart alerts',
        tone: BmTone.danger,
        icon: Icons.notifications_rounded,
      ),
    ],
  ),
  _OnboardingSlide(
    // v2 copy (design/v2/Onboarding).
    title: 'Give every rupee\na job',
    body:
        'Split your monthly income into envelopes and see what is safe to spend, every day.',
    icon: Icons.account_balance_wallet_rounded,
    tone: BmTone.amber,
    pills: <_OnboardingPill>[
      _OnboardingPill(
        label: 'Budget alerts',
        tone: BmTone.amber,
        icon: Icons.savings_rounded,
      ),
      _OnboardingPill(
        label: 'Category rules',
        tone: BmTone.accent,
        icon: Icons.category_rounded,
      ),
      _OnboardingPill(
        label: 'Reports',
        tone: BmTone.success,
        icon: Icons.bar_chart_rounded,
      ),
    ],
  ),
  _OnboardingSlide(
    title: 'Works offline,\nsyncs safely',
    body:
        'Capture expenses anywhere, queue changes per device, and sync back with conflict-aware versioning.',
    icon: Icons.cloud_sync_rounded,
    tone: BmTone.success,
    pills: <_OnboardingPill>[
      _OnboardingPill(
        label: 'Offline queue',
        tone: BmTone.success,
        icon: Icons.offline_bolt_rounded,
      ),
      _OnboardingPill(
        label: 'Secure sync',
        tone: BmTone.accent,
        icon: Icons.lock_rounded,
      ),
      _OnboardingPill(
        label: 'Family groups',
        tone: BmTone.amber,
        icon: Icons.diversity_3_rounded,
      ),
    ],
  ),
];
