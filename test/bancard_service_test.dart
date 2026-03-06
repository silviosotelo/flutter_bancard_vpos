import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:bancard_vpos/bancard_vpos.dart';

void main() {
  const config = BancardConfig(
    publicKey: 'test_public_key',
    privateKey: 'test_private_key',
    environment: BancardEnvironment.sandbox,
  );

  group('BancardService.initSingleBuy', () {
    test('returns process_id on success', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/vpos/api/0.3/single_buy');
        expect(request.headers['Content-Type'], 'application/json');

        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['public_key'], 'test_public_key');

        final operation = body['operation'] as Map<String, dynamic>;
        expect(operation['shop_process_id'], 12345);
        expect(operation['amount'], '150000.00');
        expect(operation['currency'], 'PYG');

        return http.Response(
          jsonEncode({
            'status': 'success',
            'process_id': 'abc123xyz',
          }),
          200,
        );
      });

      final service = BancardService(config, client: mockClient);
      final processId = await service.initSingleBuy(
        shopProcessId: 12345,
        amount: 150000,
        description: 'Test order',
      );

      expect(processId, 'abc123xyz');
      service.dispose();
    });

    test('throws BancardApiException on error status', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'status': 'error',
            'messages': [
              {'key': 'InvalidAmount', 'dsc': 'Invalid amount', 'level': 'error'}
            ],
          }),
          200,
        );
      });

      final service = BancardService(config, client: mockClient);

      expect(
        () => service.initSingleBuy(
          shopProcessId: 12345,
          amount: -100,
          description: 'Bad order',
        ),
        throwsA(isA<BancardApiException>()),
      );
      service.dispose();
    });

    test('throws Exception on HTTP error', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final service = BancardService(config, client: mockClient);

      expect(
        () => service.initSingleBuy(
          shopProcessId: 12345,
          amount: 100,
          description: 'Test',
        ),
        throwsA(isA<Exception>()),
      );
      service.dispose();
    });
  });

  group('BancardService.getUserCards', () {
    test('parses card list correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/users/42/cards'));

        return http.Response(
          jsonEncode({
            'status': 'success',
            'cards': [
              {
                'alias_token': 'token_visa_1',
                'card_masked_number': '************1111',
                'expiration_date': '12/28',
                'card_brand': 'visa',
                'card_type': 'credit',
              },
              {
                'alias_token': 'token_mc_2',
                'card_masked_number': '************5432',
                'expiration_date': '06/27',
                'card_brand': 'mastercard',
                'card_type': 'debit',
              },
            ],
          }),
          200,
        );
      });

      final service = BancardService(config, client: mockClient);
      final cards = await service.getUserCards(42);

      expect(cards.length, 2);

      expect(cards[0].aliasToken, 'token_visa_1');
      expect(cards[0].last4, '1111');
      expect(cards[0].brand, 'visa');
      expect(cards[0].cardType, 'credit');
      expect(cards[0].brandDisplayName, 'Visa');

      expect(cards[1].aliasToken, 'token_mc_2');
      expect(cards[1].last4, '5432');
      expect(cards[1].brand, 'mastercard');
      expect(cards[1].brandDisplayName, 'Mastercard');

      service.dispose();
    });

    test('returns empty list when no cards', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'cards': [],
          }),
          200,
        );
      });

      final service = BancardService(config, client: mockClient);
      final cards = await service.getUserCards(42);

      expect(cards, isEmpty);
      service.dispose();
    });
  });

  group('BancardService.charge', () {
    test('returns approved BancardChargeResult', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/vpos/api/0.3/charge');

        return http.Response(
          jsonEncode({
            'status': 'success',
            'confirmation': {
              'response_code': '00',
              'response_description': 'Aprobado',
              'authorization_number': '123456',
              'ticket_number': '789012',
              'security_information': 'hash_value',
            },
          }),
          200,
        );
      });

      final service = BancardService(config, client: mockClient);
      final result = await service.charge(
        shopProcessId: 12345,
        amount: 150000,
        aliasToken: 'token_visa_1',
        description: 'Test charge',
      );

      expect(result.approved, isTrue);
      expect(result.status, 'success');
      expect(result.authorizationNumber, '123456');
      expect(result.responseCode, '00');
      expect(result.ticketNumber, '789012');

      service.dispose();
    });
  });

  group('BancardPaymentResult', () {
    test('fromJson parses success correctly', () {
      final result = BancardPaymentResult.fromJson({
        'status': 'success',
        'process_id': 'abc123',
        'authorization_number': '456',
        'amount': '150000.00',
        'currency': 'PYG',
      });

      expect(result.isSuccess, isTrue);
      expect(result.isFailed, isFalse);
      expect(result.isCancelled, isFalse);
      expect(result.processId, 'abc123');
      expect(result.authorizationNumber, '456');
      expect(result.amount, 150000.0);
    });

    test('fromJson parses cancel correctly', () {
      final result = BancardPaymentResult.fromJson({
        'status': 'cancel',
      });

      expect(result.isCancelled, isTrue);
      expect(result.isSuccess, isFalse);
    });

    test('fromJson defaults to failed for unknown status', () {
      final result = BancardPaymentResult.fromJson({
        'status': 'unknown_value',
      });

      expect(result.isFailed, isTrue);
    });
  });

  group('BancardCard', () {
    test('fromJson parses correctly', () {
      final card = BancardCard.fromJson({
        'alias_token': 'test_token',
        'card_masked_number': '************1111',
        'expiration_date': '12/28',
        'card_brand': 'visa',
        'card_type': 'credit',
      });

      expect(card.aliasToken, 'test_token');
      expect(card.last4, '1111');
      expect(card.brandDisplayName, 'Visa');
    });

    test('equality based on aliasToken', () {
      final card1 = BancardCard.fromJson({
        'alias_token': 'same_token',
        'card_masked_number': '1111',
        'expiration_date': '12/28',
        'card_brand': 'visa',
        'card_type': 'credit',
      });
      final card2 = BancardCard.fromJson({
        'alias_token': 'same_token',
        'card_masked_number': '2222',
        'expiration_date': '01/29',
        'card_brand': 'mastercard',
        'card_type': 'debit',
      });

      expect(card1, equals(card2));
    });
  });
}
