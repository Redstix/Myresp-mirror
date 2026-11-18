import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('stores jwt accounts by user id and switches current account', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SessionStore();
    final jwt7 = _jwt({'uid': '7'});
    final jwt9 = _jwt({'uid': '9'});

    await store.saveJwt(jwt7);
    await store.updateCurrentAccountProfile(
      displayName: '张三',
      schoolName: '第一中学',
      avatarUrl: 'https://example.com/a.png',
    );
    await store.saveSelectedSessionKey('GROUP:42');

    await store.saveJwt(jwt9);
    await store.saveSelectedSessionKey('SINGLE:77');

    expect(await store.loadJwt(), jwt9);
    expect((await store.loadAccounts()).map((item) => item.userId), [9, 7]);

    await store.setCurrentUserId(7);

    expect(await store.loadJwt(), jwt7);
    expect(await store.loadSelectedSessionKey(), 'GROUP:42');
    final account7 = await store.loadAccount(7);
    expect(account7?.title, '张三');
    expect(account7?.subtitle, '第一中学 · 用户ID 7');
  });

  test('migrates legacy single jwt into account list', () async {
    final legacyJwt = _jwt({'uid': '1355902'});
    SharedPreferences.setMockInitialValues({'auth.jwt': legacyJwt});
    final store = SessionStore();

    expect(await store.loadJwt(), legacyJwt);
    final accounts = await store.loadAccounts();

    expect(accounts, hasLength(1));
    expect(accounts.single.userId, 1355902);
    expect(accounts.single.jwt, legacyJwt);
  });

  test(
    'clearing jwt removes only current account and leaves others saved',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SessionStore();
      final jwt7 = _jwt({'uid': '7'});
      final jwt9 = _jwt({'uid': '9'});
      await store.saveJwt(jwt7);
      await store.saveJwt(jwt9);

      await store.clearJwt();

      expect(await store.loadJwt(), isNull);
      expect((await store.loadAccounts()).map((item) => item.userId), [7]);
    },
  );
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
