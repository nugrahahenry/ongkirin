import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/validation/content_filter.dart';

void main() {
  group('ContentFilter.containsProfanity & validateDisplayName', () {
    test('detects Indonesian and English profanity including leet/repeats', () {
      expect(ContentFilter.containsProfanity('anjing'), isTrue);
      expect(ContentFilter.containsProfanity('anjiiing banget'), isTrue);
      expect(ContentFilter.containsProfanity('b@ngs4t'), isTrue);
      expect(ContentFilter.containsProfanity('g0bl0k'), isTrue);
      expect(ContentFilter.containsProfanity('User Fuck'), isTrue);
      expect(ContentFilter.containsProfanity('sh1t'), isTrue);
      expect(
        ContentFilter.validateDisplayName('anjiiing'),
        'Gunakan nama yang sopan tanpa kata kasar.',
      );
      expect(
        ContentFilter.validateDisplayName('b@ngs4t'),
        'Gunakan nama yang sopan tanpa kata kasar.',
      );
    });

    test('allows ordinary names without false positives', () {
      const safeNames = <String>[
        'Budi Santoso',
        'Putri Ayu',
        'Cassius Clay',
        'Assifa Nur',
        'Cukro Aminoto',
        'Ahmad Hidayat',
        'Siti Rahma',
      ];
      for (final name in safeNames) {
        expect(ContentFilter.containsProfanity(name), isFalse, reason: name);
        expect(ContentFilter.validateDisplayName(name), isNull, reason: name);
      }
    });

    test('enforces empty and max-length checks', () {
      expect(ContentFilter.validateDisplayName('   '), 'Nama belum diisi.');
      expect(
        ContentFilter.validateDisplayName('A' * 101),
        'Nama maksimal 100 karakter.',
      );
    });
  });

  group('PasswordStrengthEvaluator', () {
    test('scores 0 through 4 accurately', () {
      final empty = PasswordStrengthEvaluator.evaluate('');
      expect(empty.score, 0);
      expect(empty.label, 'Belum diisi');

      final weak = PasswordStrengthEvaluator.evaluate('abc');
      expect(weak.score, 1);
      expect(weak.label, 'Lemah');

      final fair = PasswordStrengthEvaluator.evaluate('abcdef1');
      expect(fair.score, 2);
      expect(fair.label, 'Cukup');
      expect(fair.hasDigit, isTrue);
      expect(fair.hasMinLength, isFalse);

      final strong = PasswordStrengthEvaluator.evaluate('Abcdef12');
      expect(strong.score, 3);
      expect(strong.label, 'Kuat');
      expect(strong.hasMinLength, isTrue);
      expect(strong.hasUpperAndLower, isTrue);
      expect(strong.hasDigit, isTrue);
      expect(strong.hasSymbol, isFalse);

      final veryStrong = PasswordStrengthEvaluator.evaluate('Aman!2026');
      expect(veryStrong.score, 4);
      expect(veryStrong.label, 'Sangat kuat');
      expect(veryStrong.hasSymbol, isTrue);
    });
  });
}
