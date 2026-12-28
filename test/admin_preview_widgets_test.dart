import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_widgets.dart';

void main() {
  testWidgets('unavailable differs from an explicitly ready zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AdminPreviewMetricCard(
            label: 'Produk aktif',
            state: AdminReadState<int>.unavailable(),
          ),
        ),
      ),
    );
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Kontrak belum tersedia'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AdminPreviewMetricCard(
            label: 'Produk aktif',
            state: AdminReadState<int>.ready(0),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Nilai preview'), findsOneWidget);
  });

  testWidgets('loading metric card renders shimmer skeleton without zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AdminPreviewMetricCard(
            label: 'Produk aktif',
            state: AdminReadState<int>.loading(),
          ),
        ),
      ),
    );
    expect(find.text('0'), findsNothing);
    expect(find.text('—'), findsNothing);
  });
}
