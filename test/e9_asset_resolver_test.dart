import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:ongkirin/core/assets/asset_resolver.dart';
import 'package:ongkirin/core/assets/asset_slot.dart';
import 'package:ongkirin/core/widgets/asset_artwork.dart';

void main() {
  test('empty E9 manifest keeps all runtime slots on neutral fallback', () {
    expect(AssetSlotIds.known, hasLength(58));
    final resolver = AssetResolver(ApprovedAssetManifest.empty());
    expect(resolver.localAssetPath(AssetSlotIds.heroHome), isNull);
    expect(resolver.hasLocalAsset(AssetSlotIds.brandWordmark), isFalse);
  });

  test('resolver exposes only approved local app assets', () {
    final manifest = ApprovedAssetManifest.fromJson({
      'schema_version': 1,
      'assets': [
        {
          'id': AssetSlotIds.heroHome,
          'path': 'assets/illustrations/heroes/home.webp',
          'sha256': 'a' * 64,
          'approval': {
            'reviewer': 'Creative Studio',
            'approved_at': '2026-12-20',
            'source_ref': 'approved-export-v1',
          },
          'license_or_rights': 'approved internal export',
        },
        {
          'id': 'photo.PKG-001',
          'path': 'products/PKG-001/v1/cover.webp',
          'sha256': 'b' * 64,
          'approval': {
            'reviewer': 'Creative Studio',
            'approved_at': '2026-12-20',
            'source_ref': 'approved-export-v1',
          },
          'license_or_rights': 'approved internal export',
        },
      ],
    });
    final resolver = AssetResolver(manifest);
    expect(
      resolver.localAssetPath(AssetSlotIds.heroHome),
      'assets/illustrations/heroes/home.webp',
    );
    expect(resolver.localAssetPath('photo.PKG-001'), isNull);
  });

  test('manifest rejects traversal and missing approval metadata', () {
    expect(
      () => ApprovedAssetManifest.fromJson({
        'schema_version': 1,
        'assets': [
          {
            'id': AssetSlotIds.heroHome,
            'path': '../hero.webp',
            'sha256': 'a' * 64,
            'approval': {
              'reviewer': 'Creative Studio',
              'approved_at': '2026-12-20',
              'source_ref': 'approved-export-v1',
            },
            'license_or_rights': 'approved internal export',
          },
        ],
      }),
      throwsFormatException,
    );
    expect(
      () => ApprovedAssetManifest.fromJson({
        'schema_version': 1,
        'assets': [
          {
            'id': AssetSlotIds.heroHome,
            'path': 'assets/hero.webp',
            'sha256': 'a' * 64,
            'license_or_rights': 'approved internal export',
          },
        ],
      }),
      throwsFormatException,
    );
    expect(
      () => ApprovedAssetManifest.fromJson({
        'schema_version': 1,
        'assets': [
          {
            'id': 'unknown.slot',
            'path': 'assets/hero.webp',
            'sha256': 'a' * 64,
            'approval': {
              'reviewer': 'Creative Studio',
              'approved_at': '2026-12-20',
              'source_ref': 'approved-export-v1',
            },
            'license_or_rights': 'approved internal export',
          },
        ],
      }),
      throwsFormatException,
    );
  });

  testWidgets('asset artwork renders fallback when slot is pending', (
    tester,
  ) async {
    final semanticsHandle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: AssetArtwork(
          assetPath: null,
          semanticLabel: 'Ilustrasi hero',
          fallbackBuilder: (_) => const Text('fallback'),
        ),
      ),
    );
    expect(find.text('fallback'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('fallback')).label,
      contains('Ilustrasi hero'),
    );
    semanticsHandle.dispose();
  });
}
