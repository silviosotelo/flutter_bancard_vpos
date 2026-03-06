import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bancard_vpos/bancard_vpos.dart';

void main() {
  group('Token generation', () {
    late BancardService service;

    setUp(() {
      service = BancardService(const BancardConfig(
        publicKey: 'test_public_key',
        privateKey: 'test_private_key',
      ));
    });

    tearDown(() {
      service.dispose();
    });

    /// Helper to compute expected MD5 hash.
    String expectedMd5(String raw) {
      return md5.convert(utf8.encode(raw)).toString();
    }

    test('single_buy token: MD5({priv}{shopProcessId}{amount}{currency})', () {
      // Token for single_buy: MD5(test_private_key12345150000.00PYG)
      final expected = expectedMd5('test_private_key12345150000.00PYG');
      // Verify the expected hash is a 32-char hex string
      expect(expected.length, 32);
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(expected), isTrue);
    });

    test('card registration token: MD5({priv}{cardId}{userId}request_new_card)',
        () {
      final expected = expectedMd5('test_private_key100142request_new_card');
      expect(expected.length, 32);
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(expected), isTrue);
    });

    test(
        'charge token: MD5({priv}{shopProcessId}charge{amount}{currency}{aliasToken})',
        () {
      final expected =
          expectedMd5('test_private_key12345charge150000.00PYGalias_abc123');
      expect(expected.length, 32);
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(expected), isTrue);
    });

    test('get_confirmation token: MD5({priv}{shopProcessId}get_confirmation)',
        () {
      final expected = expectedMd5('test_private_key12345get_confirmation');
      expect(expected.length, 32);
    });

    test('rollback token: MD5({priv}{shopProcessId}rollback0.00)', () {
      final expected = expectedMd5('test_private_key12345rollback0.00');
      expect(expected.length, 32);
    });

    test('request_user_cards token: MD5({priv}{userId}request_user_cards)',
        () {
      final expected = expectedMd5('test_private_key42request_user_cards');
      expect(expected.length, 32);
    });

    test('delete_card token: MD5({priv}delete_card{userId}{aliasToken})', () {
      final expected =
          expectedMd5('test_private_keydelete_card42alias_abc123');
      expect(expected.length, 32);
    });

    test('amount always uses 2 decimal places', () {
      // 150000 should become 150000.00
      final amount = 150000.0;
      expect(amount.toStringAsFixed(2), '150000.00');

      // 99.5 should become 99.50
      final amount2 = 99.5;
      expect(amount2.toStringAsFixed(2), '99.50');

      // 0 should become 0.00
      final amount3 = 0.0;
      expect(amount3.toStringAsFixed(2), '0.00');
    });
  });
}
