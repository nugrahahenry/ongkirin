import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/seller_repository.dart';
import 'package:ongkirin/features/account/seller_screen.dart';
import 'package:ongkirin/features/admin/presentation/admin_seller_queue.dart';

const id = 'abcdef01-1234-4321-8000-000000000001';
const stamp = '2026-12-31T04:50:00Z';

SellerRepository repo(
  Map<String, dynamic> Function(Map<String, dynamic>) reply, {
  String origin = SellerRepository.localOrigin,
  bool enabled = true,
  SupabaseSession? Function()? read,
}) {
  return SellerRepository(
    client: MockClient((request) async {
      expect(request.followRedirects, isFalse);
      expect(request.url.host, '127.0.0.1');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.containsKey('user_id'), isFalse);
      return http.Response(
        jsonEncode({
          'schema_version': 1,
          'scope_label': 'isolated_demo',
          'operation': body['operation'],
          'data_status': 'ready',
          'as_of': stamp,
          'data': reply(body),
        }),
        200,
      );
    }),
    readSession:
        read ??
        () => const SupabaseSession(accessToken: 'fixture', userId: 'buyer'),
    origin: origin,
    enabled: enabled,
  );
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> show(WidgetTester tester, Widget child, {double scale = 1}) async {
  await tester.binding.setSurfaceSize(const Size(320, 760));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test(
    'reject remote, disabled and changed sessions before sending any request',
    () async {
      var calls = 0;
      Map<String, dynamic> fail(Map<String, dynamic> _) {
        calls++;
        return {};
      }

      for (final r in [
        repo(fail, origin: 'https://example.invalid'),
        repo(fail, enabled: false),
      ]) {
        await expectLater(r.status(), throwsA(SellerFailure.denied));
      }
      var account = 'before';
      final r = repo(
        fail,
        read: () => SupabaseSession(userId: account, accessToken: 'fixture'),
      );
      account = 'after';
      await expectLater(r.queue(), throwsA(SellerFailure.session));
      expect(calls, 0);
    },
  );

  test(
    'malformed status and mismatched review receipt never count as success',
    () async {
      final r = repo(
        (_) => {
          'state': 'pending',
          'application_id': null,
          'decision': 'approved',
        },
      );
      await expectLater(r.status(), throwsA(SellerFailure.unavailable));
      await expectLater(
        r.review(id, SellerDecision.approve),
        throwsA(SellerFailure.unavailable),
      );
    },
  );

  testWidgets(
    'applicant consents before submitting, then sees confirmed status on refresh',
    (tester) async {
      var submitted = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var approved = false;
      final r = repo((body) {
        if (body['operation'] == 'APPLY') {
          expect(body, {
            'operation': 'APPLY',
            'business': 'reseller',
            'volume': 'medium',
            'confirmed': true,
            'previous_id': null,
          });
          submitted = true;
        }
        return {
          'state': approved
              ? 'active'
              : submitted
              ? 'pending'
              : 'none',
          'application_id': submitted ? id : null,
          'reason': null,
        };
      });
      await show(tester, SellerScreen(repository: r));
      await tap(tester, find.text('Reseller'));
      await tap(tester, find.text('31–100 paket'));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tap(tester, find.byType(Checkbox));
      await tap(tester, find.text('Kirim pengajuan'));
      expect(find.text('Menunggu verifikasi'), findsOneWidget);
      expect(find.text('Pengajuan #ABCDEF01'), findsOneWidget);
      approved = true;
      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(find.text('Seller terverifikasi'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
    },
  );

  testWidgets(
    'rejected applicants see the reason and acknowledge the prior decision at 200% scale',
    (tester) async {
      final r = repo((body) {
        if (body['operation'] == 'APPLY') {
          expect(body['previous_id'], id);
          return {'state': 'pending', 'application_id': id, 'reason': null};
        }
        return {
          'state': 'rejected',
          'application_id': id,
          'reason': 'data_mismatch',
        };
      });
      await show(tester, SellerScreen(repository: r), scale: 2);
      expect(
        find.textContaining('Data usaha perlu diperbaiki'),
        findsOneWidget,
      );
      await tap(tester, find.text('Reseller'));
      await tap(tester, find.text('1–30 paket'));
      await tap(tester, find.byType(Checkbox));
      await tap(tester, find.text('Ajukan kembali'));
      expect(find.text('Menunggu verifikasi'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final approve in [true, false]) {
    testWidgets(
      'reviewer must check before deciding approve=$approve and queue refreshes',
      (tester) async {
        var count = 0;
        final r = repo((body) {
          if (body['operation'] == 'REVIEW') {
            count++;
            expect(body['application_id'], id);
            expect(body['confirmed'], true);
            expect(body['reason'], approve ? null : 'data_mismatch');
            expect(body['decision'], approve ? 'approved' : 'rejected');
            return {'application_id': id, 'decision': body['decision']};
          }
          return {
            'items': [
              if (count == 0)
                {
                  'application_id': id,
                  'business': 'own_brand',
                  'volume': 'small',
                  'submitted_at': stamp,
                },
            ],
            'has_more': false,
          };
        });
        await show(tester, AdminSellerQueue(repository: r));
        await tap(tester, find.text(approve ? 'Setujui' : 'Tolak'));
        expect(count, 0);
        expect(
          tester
              .widget<FilledButton>(
                find.descendant(
                  of: find.byType(AlertDialog),
                  matching: find.byType(FilledButton),
                ),
              )
              .onPressed,
          isNull,
        );
        if (!approve) {
          await tap(tester, find.text('Data usaha perlu diperbaiki'));
        }
        await tap(
          tester,
          find.text('Saya sudah memeriksa data usaha pemohon.'),
        );
        await tap(tester, find.text(approve ? 'Ya, setujui' : 'Ya, tolak'));
        expect(count, 1);
        expect(find.text('Semua pengajuan sudah ditinjau.'), findsOneWidget);
      },
    );
  }
}
