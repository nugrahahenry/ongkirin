import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Client-side display-name moderation and password strength helpers.
///
/// Server-side validation remains authoritative; these helpers provide fast,
/// polite UX feedback during registration and profile edits.
class ContentFilter {
  ContentFilter._();

  static const Set<String> _blockedTokens = <String>{
    // Indonesian
    'anjing',
    'anjir',
    'anjay',
    'babi',
    'bangsat',
    'bajingan',
    'brengsek',
    'kampret',
    'kontol',
    'memek',
    'ngentot',
    'entot',
    'jancok',
    'jancuk',
    'cuk',
    'cok',
    'perek',
    'lonte',
    'pelacur',
    'bencong',
    'banci',
    'goblok',
    'goblog',
    'tolol',
    'bodoh',
    'bego',
    'idiot',
    'pantek',
    'puki',
    'pukimak',
    'kimak',
    'pepek',
    'itil',
    'jembut',
    'silit',
    'tai',
    'taik',
    'tahi',
    'setan',
    'iblis',
    'keparat',
    'sundal',
    'kunyuk',
    'asu',
    'ngocok',
    'coli',
    'bokep',
    // English
    'fuck',
    'fucking',
    'fucker',
    'shit',
    'bitch',
    'bastard',
    'asshole',
    'dick',
    'pussy',
    'cunt',
    'slut',
    'whore',
    'nigger',
    'nigga',
    'faggot',
    'retard',
    'motherfucker',
  };

  static String _normalize(String input) {
    final lower = input.toLowerCase();
    final leet = lower
        .replaceAll('0', 'o')
        .replaceAll('1', 'i')
        .replaceAll('3', 'e')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('7', 't')
        .replaceAll('@', 'a')
        .replaceAll(r'$', 's');
    // Collapse repeated identical letters beyond 2 (e.g. "anjiiing" -> "anjing").
    return leet
        .replaceAll(RegExp(r'[^a-z\s]+'), ' ')
        .replaceAllMapped(RegExp(r'(.)\1{2,}'), (match) => match.group(1)!)
        .trim();
  }

  /// Returns true if any normalized token matches a blocked profanity word.
  /// Exact token matching avoids false positives inside ordinary names.
  static bool containsProfanity(String input) {
    final normalized = _normalize(input);
    if (normalized.isEmpty) return false;
    final tokens = normalized.split(RegExp(r'\s+'));
    for (final token in tokens) {
      if (_blockedTokens.contains(token)) return true;
      // Also check single-collapsed variant (e.g. "anjiing" -> "anjing").
      final collapsed = token.replaceAllMapped(
        RegExp(r'(.)\1+'),
        (match) => match.group(1)!,
      );
      if (_blockedTokens.contains(collapsed)) return true;
    }
    return false;
  }

  static String? validateDisplayName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nama belum diisi.';
    if (name.length > 100) return 'Nama maksimal 100 karakter.';
    if (containsProfanity(name)) {
      return 'Gunakan nama yang sopan tanpa kata kasar.';
    }
    return null;
  }
}

class PasswordStrengthResult {
  final int score; // 0..4
  final String label;
  final Color color;
  final bool hasMinLength;
  final bool hasUpperAndLower;
  final bool hasDigit;
  final bool hasSymbol;

  const PasswordStrengthResult({
    required this.score,
    required this.label,
    required this.color,
    required this.hasMinLength,
    required this.hasUpperAndLower,
    required this.hasDigit,
    required this.hasSymbol,
  });
}

class PasswordStrengthEvaluator {
  PasswordStrengthEvaluator._();

  static PasswordStrengthResult evaluate(String password) {
    final hasMinLength = password.length >= 8;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasUpperAndLower = hasUpper && hasLower;
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(password);

    if (password.isEmpty) {
      return const PasswordStrengthResult(
        score: 0,
        label: 'Belum diisi',
        color: AppColors.slate200,
        hasMinLength: false,
        hasUpperAndLower: false,
        hasDigit: false,
        hasSymbol: false,
      );
    }

    var score = 0;
    if (password.length >= 6) score++;
    if (hasMinLength && hasUpperAndLower) score++;
    if (hasDigit) score++;
    if (hasSymbol || password.length >= 12) score++;
    if (score > 4) score = 4;
    if (password.length < 6) score = 1;

    final (label, color) = switch (score) {
      0 => ('Belum diisi', AppColors.slate200),
      1 => ('Lemah', AppColors.coral600),
      2 => ('Cukup', Color(0xFFD97706)),
      3 => ('Kuat', AppColors.teal700),
      _ => ('Sangat kuat', AppColors.success),
    };

    return PasswordStrengthResult(
      score: score,
      label: label,
      color: color,
      hasMinLength: hasMinLength,
      hasUpperAndLower: hasUpperAndLower,
      hasDigit: hasDigit,
      hasSymbol: hasSymbol,
    );
  }
}
