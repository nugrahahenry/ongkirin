import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

class ProductArtworkPlaceholder extends StatelessWidget {
  final String productName;
  final double iconSize;

  const ProductArtworkPlaceholder({
    super.key,
    required this.productName,
    this.iconSize = 34,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = productName.trim().toLowerCase();
    final icon = _iconFor(normalized);
    final color = _colorFor(normalized);
    return Container(
      decoration: BoxDecoration(
        color: color.withAlpha(34),
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: iconSize),
    );
  }

  static IconData _iconFor(String name) {
    if (name.endsWith(' kit')) {
      return Icons.all_inbox_rounded;
    }
    if (name.contains('timbangan')) return Icons.scale_outlined;
    if (name.contains('cutter')) return Icons.content_cut_rounded;
    if (name.contains('card set')) return Icons.contact_mail_outlined;
    if (name.contains('gift') || name.contains('ribbon')) {
      return Icons.card_giftcard_rounded;
    }
    if (name.contains('paper bag')) return Icons.shopping_bag_outlined;
    if (name.contains('paper') ||
        name.contains('kertas') ||
        name.contains('sheet')) {
      return Icons.layers_outlined;
    }
    if (name.contains('printer') || name.contains('thermal')) {
      return Icons.print_outlined;
    }
    if (name.contains('mailer') || name.contains('amplop')) {
      return Icons.mail_outline_rounded;
    }
    if (name.contains('bubble') || name.contains('wrap')) {
      return Icons.blur_on_rounded;
    }
    if (name.contains('tape') ||
        name.contains('lakban') ||
        name.contains('perekat')) {
      return Icons.link_rounded;
    }
    if (name.contains('label') ||
        name.contains('stiker') ||
        name.contains('sticker') ||
        name.contains('branding')) {
      return Icons.sell_outlined;
    }
    if (name.contains('kardus') ||
        name.contains('box') ||
        name.contains('kemasan')) {
      return Icons.inventory_2_outlined;
    }
    return Icons.category_outlined;
  }

  static Color _colorFor(String name) {
    if (name.contains('printer') || name.contains('thermal')) {
      return AppColors.teal700;
    }
    if (name.contains('bubble') || name.contains('wrap')) {
      return const Color(0xFF2563EB);
    }
    if (name.contains('tape') ||
        name.contains('lakban') ||
        name.contains('perekat')) {
      return AppColors.amber500;
    }
    if (name.contains('label') ||
        name.contains('stiker') ||
        name.contains('branding')) {
      return const Color(0xFF7C3AED);
    }
    return AppColors.teal700;
  }
}
