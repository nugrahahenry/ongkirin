import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

enum OngkirinFeedbackTone { success, info, error }

class OngkirinAnimatedFeedback extends StatelessWidget {
  final String? message;
  final OngkirinFeedbackTone tone;

  const OngkirinAnimatedFeedback({
    super.key,
    required this.message,
    this.tone = OngkirinFeedbackTone.info,
  });

  @override
  Widget build(BuildContext context) {
    final text = message?.trim();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: .94, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: text == null || text.isEmpty
          ? const SizedBox.shrink(key: ValueKey('feedback-empty'))
          : _FeedbackSurface(
              key: ValueKey('$tone:$text'),
              message: text,
              tone: tone,
            ),
    );
  }
}

class OngkirinFeedback {
  const OngkirinFeedback._();

  static void showSuccess(BuildContext context, String message) {
    _showSnackBar(
      context,
      message: message,
      tone: OngkirinFeedbackTone.success,
    );
  }

  static void showInfo(BuildContext context, String message) {
    _showSnackBar(context, message: message, tone: OngkirinFeedbackTone.info);
  }

  static void showError(BuildContext context, String message) {
    _showSnackBar(context, message: message, tone: OngkirinFeedbackTone.error);
  }

  static void _showSnackBar(
    BuildContext context, {
    required String message,
    required OngkirinFeedbackTone tone,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          backgroundColor: AppColors.navy900,
          content: Row(
            children: [
              Icon(_FeedbackSurface.iconFor(tone), color: Colors.white),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
  }
}

class _FeedbackSurface extends StatelessWidget {
  final String message;
  final OngkirinFeedbackTone tone;

  const _FeedbackSurface({
    super.key,
    required this.message,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final color = colorFor(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: color.withAlpha(65)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(iconFor(tone), color: color, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  static IconData iconFor(OngkirinFeedbackTone tone) {
    return switch (tone) {
      OngkirinFeedbackTone.success => Icons.check_circle_outline_rounded,
      OngkirinFeedbackTone.info => Icons.info_outline_rounded,
      OngkirinFeedbackTone.error => Icons.error_outline_rounded,
    };
  }

  static Color colorFor(OngkirinFeedbackTone tone) {
    return switch (tone) {
      OngkirinFeedbackTone.success => AppColors.success,
      OngkirinFeedbackTone.info => AppColors.teal700,
      OngkirinFeedbackTone.error => AppColors.error,
    };
  }
}
