import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Minimal bordered surface container enforcing consistent padding and card
/// styling across ShiftSync.
class AppCard extends StatelessWidget {
  /// Creates an [AppCard] wrapping [child].
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
  });

  /// Inner card content.
  final Widget child;

  /// Content padding inside the card border.
  final EdgeInsetsGeometry padding;

  /// Optional external margin.
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final card = Card(
      child: Padding(padding: padding, child: child),
    );
    if (margin != null) {
      return Padding(padding: margin!, child: card);
    }
    return card;
  }
}
