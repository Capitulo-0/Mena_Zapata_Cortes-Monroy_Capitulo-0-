import 'dart:async';
import 'dart:convert';

import 'package:android/core/network/api_client.dart';
import 'package:android/features/auth/domain/auth_repository.dart';
import 'package:android/features/profile/data/public_profile_repository.dart';
import 'package:android/features/profile/data/user_block_repository.dart';
import 'package:android/features/profile/presentation/screens/public_profile_screen.dart';
import 'package:android/features/profile/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'library_regression_test.dart' show installLocalTestAssets;
import 'support/auth_fakes.dart';

const other = AuthIdentity(
  uid: 'second-uid',
  email: 'second@example.test',
  emailVerified: true,
);

http.Response jsonResponse(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class BlockFixture {
  final auth = FakeAuth()..identity = fixtureIdentity;
  bool blocked = false;
  bool failList = false;
  bool inboundOnly = false;
  int writes = 0;
  int profileReads = 0;
  int activityReads = 0;
  Completer<http.Response>? pendingList;
  late final api = ApiClient(
    auth: auth,
    baseUrl: 'https://blocks.example.test',
    client: MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer fixture-token');
      switch ((request.method, request.url.path)) {
        case ('GET', '/api/me/blocks'):
          if (pendingList != null) return pendingList!.future;
          if (failList) return jsonResponse({}, 503);
          return jsonResponse(
            blocked
                ? [
                    {
                      'id': 12,
                      'username': 'lector',
                      'displayName': 'Lector',
                      'createdAt': '2026-11-21T00:00:00Z',
                    },
                  ]
                : [],
          );
        case ('POST', '/api/me/blocks/12'):
          expect(request.body, isEmpty);
          writes++;
          blocked = true;
          return http.Response('', 204);
        case ('DELETE', '/api/me/blocks/12'):
          writes++;
          blocked = false;
          return http.Response('', 204);
        case ('GET', '/api/users/lector'):
          profileReads++;
          if (inboundOnly) return jsonResponse({}, 404);
          return jsonResponse({
            'id': 12,
            'username': 'lector',
            'displayName': 'Lector',
            'isPrivate': !blocked,
            'canViewContent': false,
            'blockedByMe': blocked,
            if (!blocked) 'biography': 'Biografía visible',
          });
        case ('GET', '/api/users/lector/activity'):
          activityReads++;
          return jsonResponse({}, 403);
        default:
          throw StateError(
            'Unexpected request: ${request.method} ${request.url}',
          );
      }
    }),
  );

  UserBlockRepository repository([String uid = 'fixture-user']) =>
      UserBlockRepository(api, ownerUid: uid);

  Widget settings([String uid = 'fixture-user']) => MaterialApp(
    home: SettingsScreen(
      blocks: repository(uid),
      onBack: () {},
      onLogout: () {},
      onDeleteAccount: () {},
      isDarkMode: false,
      onDarkModeChanged: (_) {},
      onProfileSaved: (_, _, _, _, _) {},
    ),
  );

  Widget profile() => MaterialApp(
    home: Scaffold(
      body: PublicProfileScreen(
        username: 'lector',
        repository: ApiPublicProfileRepository(api),
        blocks: repository(),
      ),
    ),
  );

  Future<void> dispose() async {
    api.close();
    await auth.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(installLocalTestAssets);
  late BlockFixture fixture;
  setUp(() => fixture = BlockFixture());
  tearDown(() => fixture.dispose());

  test(
    'owner scope rejects requests started after switching account',
    () async {
      final repository = fixture.repository();
      fixture.auth.emit(other);
      await expectLater(repository.block(12), throwsA(isA<ApiFailure>()));
      await expectLater(repository.unblock(12), throwsA(isA<ApiFailure>()));
      await expectLater(repository.list(), throwsA(isA<ApiFailure>()));
      expect(fixture.writes, 0);
    },
  );

  test(
    'owner scope discards late list responses after switching account',
    () async {
      fixture.pendingList = Completer();
      final pending = fixture.repository().list();
      await Future<void>.delayed(Duration.zero);
      fixture.auth.emit(other);
      fixture.pendingList!.complete(jsonResponse([]));
      await expectLater(pending, throwsA(isA<ApiFailure>()));
    },
  );

  testWidgets(
    'profile confirms block, reloads restricted header and unblocks',
    (tester) async {
      await tester.pumpWidget(fixture.profile());
      await tester.pumpAndSettle();
      expect(find.text('Biografía visible'), findsOneWidget);
      await tester.ensureVisible(find.text('Bloquear'));
      await tester.tap(find.text('Bloquear'));
      await tester.pumpAndSettle();
      expect(find.text('¿Bloquear a @lector?'), findsOneWidget);
      expect(fixture.writes, 0);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Bloquear'));
      await tester.pumpAndSettle();
      expect(find.text('Usuario bloqueado'), findsOneWidget);
      expect(find.text('@lector'), findsOneWidget);
      expect(find.text('Biografía visible'), findsNothing);
      expect(find.text('Seguir'), findsNothing);
      expect(fixture.activityReads, 0);
      await tester.tap(find.text('Desbloquear'));
      await tester.pumpAndSettle();
      expect(find.text('Usuario bloqueado'), findsNothing);
      expect(fixture.profileReads, 3);
      expect(fixture.writes, 2);
    },
  );

  testWidgets(
    'incoming block shows generic unavailable profile without actions',
    (tester) async {
      fixture.inboundOnly = true;
      await tester.pumpWidget(fixture.profile());
      await tester.pumpAndSettle();
      expect(find.text('Perfil no disponible'), findsOneWidget);
      expect(find.text('@lector'), findsNothing);
      expect(find.text('Bloquear'), findsNothing);
      expect(fixture.activityReads, 0);
    },
  );

  testWidgets(
    'settings loads remote count and refreshes to empty after unblock',
    (tester) async {
      fixture.blocked = true;
      await tester.pumpWidget(fixture.settings());
      await tester.pumpAndSettle();
      expect(find.text('1 bloqueado'), findsOneWidget);
      await tester.tap(find.text('Usuarios bloqueados'));
      await tester.pumpAndSettle();
      expect(find.text('@lector'), findsOneWidget);
      await tester.tap(find.text('Desbloquear'));
      await tester.pumpAndSettle();
      expect(find.text('¿Desbloquear a @lector?'), findsOneWidget);
      await tester.tap(find.text('Desbloquear').last);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.pumpAndSettle();
      expect(find.text('No tienes usuarios bloqueados.'), findsOneWidget);
      expect(fixture.writes, 1);
    },
  );

  testWidgets('settings distinguishes error from empty and allows retry', (
    tester,
  ) async {
    fixture.failList = true;
    await tester.pumpWidget(fixture.settings());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuarios bloqueados'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes usuarios bloqueados.'), findsNothing);
    fixture.failList = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes usuarios bloqueados.'), findsOneWidget);
  });

  testWidgets('settings drops a delayed list from the previous account', (
    tester,
  ) async {
    final previous = Completer<http.Response>();
    fixture.pendingList = previous;
    await tester.pumpWidget(fixture.settings());
    await tester.pump();
    fixture.auth.emit(other);
    fixture.pendingList = null;
    await tester.pumpWidget(fixture.settings(other.uid));
    await tester.pumpAndSettle();
    previous.complete(
      jsonResponse([
        {'id': 9, 'username': 'anterior', 'createdAt': '2026-11-21T00:00:00Z'},
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 bloqueados'), findsOneWidget);
    await tester.tap(find.text('Usuarios bloqueados'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes usuarios bloqueados.'), findsOneWidget);
    expect(find.text('@anterior'), findsNothing);
  });
}
