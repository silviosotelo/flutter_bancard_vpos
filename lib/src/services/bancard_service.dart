import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config/bancard_config.dart';
import '../models/bancard_card.dart';
import '../models/bancard_charge_result.dart';

/// Core service for interacting with the Bancard VPOS 2.0 API.
///
/// Handles token generation, API calls, and response parsing.
/// This service is a pure Dart class with no Flutter dependencies.
///
/// ```dart
/// final service = BancardService(config);
/// final processId = await service.initSingleBuy(
///   shopProcessId: 12345,
///   amount: 150000,
///   description: 'Order #123',
/// );
/// ```
class BancardService {
  /// Bancard configuration with keys and environment.
  final BancardConfig config;

  /// HTTP client (injectable for testing).
  final http.Client _client;

  /// Internal return URLs intercepted by the WebView.
  /// These are never actually loaded — the WebView cancels navigation
  /// and emits the result natively.
  static const String internalReturnUrl =
      'bancardvpos://result?status=success';
  static const String internalCancelUrl =
      'bancardvpos://result?status=cancel';
  static const String internalCardsReturnUrl =
      'bancardvpos://cards?status=success';
  static const String internalCardsCancelUrl =
      'bancardvpos://cards?status=cancel';

  /// Creates a new [BancardService].
  ///
  /// Optionally accepts an [http.Client] for dependency injection in tests.
  BancardService(this.config, {http.Client? client})
      : _client = client ?? http.Client();

  /// Generates an MD5 hash token from the given [raw] string.
  String _generateToken(String raw) {
    final bytes = utf8.encode(raw);
    return md5.convert(bytes).toString();
  }

  /// Base URL for the configured environment.
  String get _baseUrl => config.environment.baseUrl;

  /// Sends a POST request to the Bancard API.
  ///
  /// Throws an [Exception] if the response status is not 'success'
  /// or if the HTTP request fails.
  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final url = Uri.parse('$_baseUrl$path');
    final response = await _client.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Bancard API error: HTTP ${response.statusCode} - ${response.body}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final status = data['status'] as String? ?? '';

    if (status != 'success') {
      final messages = data['messages'] as List<dynamic>?;
      final errorMsg = messages?.isNotEmpty == true
          ? (messages!.first as Map<String, dynamic>)['dsc']?.toString() ??
              'Unknown error'
          : 'Unknown error';
      throw BancardApiException(
        status: status,
        message: errorMsg,
        response: data,
      );
    }

    return data;
  }

  /// Initiates a single buy payment.
  ///
  /// Returns the `process_id` to be used with the Bancard checkout form.
  ///
  /// Token formula: `MD5({privateKey}{shopProcessId}{amount}{currency})`
  ///
  /// ```dart
  /// final processId = await service.initSingleBuy(
  ///   shopProcessId: 12345,
  ///   amount: 150000,
  ///   description: 'Order #123',
  /// );
  /// ```
  Future<String> initSingleBuy({
    required int shopProcessId,
    required double amount,
    required String description,
    String currency = 'PYG',
    String? additionalData,
  }) async {
    final amountStr = amount.toStringAsFixed(2);
    final token = _generateToken(
      '${config.privateKey}$shopProcessId$amountStr$currency',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'shop_process_id': shopProcessId,
        'amount': amountStr,
        'currency': currency,
        'additional_data': additionalData ?? '',
        'description': description,
        'return_url': internalReturnUrl,
        'cancel_url': internalCancelUrl,
      },
    };

    final data = await _post('/vpos/api/0.3/single_buy', body);
    final processId = data['process_id']?.toString();

    if (processId == null || processId.isEmpty) {
      throw Exception('Bancard API did not return a process_id');
    }

    return processId;
  }

  /// Initiates card registration for a user.
  ///
  /// Returns the `process_id` to be used with the Bancard cards form.
  ///
  /// Token formula: `MD5({privateKey}{cardId}{userId}request_new_card)`
  ///
  /// ```dart
  /// final processId = await service.initCardRegistration(
  ///   cardId: 1001,
  ///   userId: 42,
  ///   userCellPhone: '0981000000',
  ///   userEmail: 'user@email.com',
  /// );
  /// ```
  Future<String> initCardRegistration({
    required int cardId,
    required int userId,
    required String userCellPhone,
    required String userEmail,
  }) async {
    final token = _generateToken(
      '${config.privateKey}${cardId}${userId}request_new_card',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'card_id': cardId,
        'user_id': userId,
        'user_cell_phone': userCellPhone,
        'user_mail': userEmail,
        'return_url': internalCardsReturnUrl,
        'cancel_url': internalCardsCancelUrl,
      },
    };

    final data = await _post('/vpos/api/0.3/cards/new', body);
    final processId = data['process_id']?.toString();

    if (processId == null || processId.isEmpty) {
      throw Exception('Bancard API did not return a process_id');
    }

    return processId;
  }

  /// Retrieves the list of saved cards for a user.
  ///
  /// Token formula: `MD5({privateKey}{userId}request_user_cards)`
  ///
  /// ```dart
  /// final cards = await service.getUserCards(42);
  /// for (final card in cards) {
  ///   print('${card.brand} ending in ${card.last4}');
  /// }
  /// ```
  Future<List<BancardCard>> getUserCards(int userId) async {
    final token = _generateToken(
      '${config.privateKey}${userId}request_user_cards',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'user_id': userId,
      },
    };

    final data = await _post('/vpos/api/0.3/users/$userId/cards', body);
    final cardsList = data['cards'] as List<dynamic>? ?? [];

    return cardsList
        .map((c) => BancardCard.fromJson(c as Map<String, dynamic>))
        .toList();
  }

  /// Charges a saved card using its alias token.
  ///
  /// Token formula:
  /// `MD5({privateKey}{shopProcessId}charge{amount}{currency}{aliasToken})`
  ///
  /// ```dart
  /// final result = await service.charge(
  ///   shopProcessId: 12345,
  ///   amount: 150000,
  ///   aliasToken: 'abc123...',
  ///   description: 'Order #123',
  /// );
  /// if (result.approved) { /* success */ }
  /// ```
  Future<BancardChargeResult> charge({
    required int shopProcessId,
    required double amount,
    required String aliasToken,
    required String description,
    int numberOfPayments = 1,
    String currency = 'PYG',
  }) async {
    final amountStr = amount.toStringAsFixed(2);
    final token = _generateToken(
      '${config.privateKey}${shopProcessId}charge$amountStr$currency$aliasToken',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'shop_process_id': shopProcessId,
        'amount': amountStr,
        'currency': currency,
        'additional_data': '',
        'description': description,
        'number_of_payments': numberOfPayments,
        'alias_token': aliasToken,
      },
    };

    final data = await _post('/vpos/api/0.3/charge', body);
    return BancardChargeResult.fromJson(data);
  }

  /// Deletes a saved card.
  ///
  /// Token formula: `MD5({privateKey}delete_card{userId}{aliasToken})`
  ///
  /// ```dart
  /// await service.deleteCard(42, 'abc123...');
  /// ```
  Future<void> deleteCard(int userId, String aliasToken) async {
    final token = _generateToken(
      '${config.privateKey}delete_card$userId$aliasToken',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'alias_token': aliasToken,
        'user_id': userId,
      },
    };

    await _post('/vpos/api/0.3/users/$userId/cards', body);
  }

  /// Rolls back (reverses) a transaction.
  ///
  /// Token formula: `MD5({privateKey}{shopProcessId}rollback0.00)`
  ///
  /// ```dart
  /// await service.rollback(12345);
  /// ```
  Future<void> rollback(int shopProcessId) async {
    final token = _generateToken(
      '${config.privateKey}${shopProcessId}rollback0.00',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'shop_process_id': shopProcessId,
      },
    };

    await _post('/vpos/api/0.3/single_buy/rollback', body);
  }

  /// Retrieves the confirmation details for a transaction.
  ///
  /// Token formula: `MD5({privateKey}{shopProcessId}get_confirmation)`
  ///
  /// ```dart
  /// final confirmation = await service.getConfirmation(12345);
  /// print(confirmation['authorization_number']);
  /// ```
  Future<Map<String, dynamic>> getConfirmation(int shopProcessId) async {
    final token = _generateToken(
      '${config.privateKey}${shopProcessId}get_confirmation',
    );

    final body = <String, dynamic>{
      'public_key': config.publicKey,
      'operation': {
        'token': token,
        'shop_process_id': shopProcessId,
      },
    };

    return _post('/vpos/api/0.3/single_buy/confirmations', body);
  }

  /// Disposes the internal HTTP client.
  void dispose() {
    _client.close();
  }
}

/// Exception thrown when the Bancard API returns a non-success status.
class BancardApiException implements Exception {
  /// Status returned by the API.
  final String status;

  /// Error message.
  final String message;

  /// Full API response.
  final Map<String, dynamic> response;

  /// Creates a new [BancardApiException].
  const BancardApiException({
    required this.status,
    required this.message,
    required this.response,
  });

  @override
  String toString() => 'BancardApiException($status): $message';
}
