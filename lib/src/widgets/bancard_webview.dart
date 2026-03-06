import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../config/bancard_config.dart';
import '../models/bancard_payment_result.dart';

/// Type of Bancard iframe to render.
enum BancardIframeType {
  /// Checkout form for single buy payments.
  checkout,

  /// Cards form for card registration.
  cards,
}

/// Internal WebView widget that renders the Bancard checkout/cards form.
///
/// This widget is NOT exported in the public API. It is used internally
/// by [BancardCheckoutPage] and [BancardCardManagementPage].
///
/// **How it works:**
/// 1. Loads an in-memory HTML page that embeds the Bancard JS SDK
/// 2. The JS SDK creates an iframe with the payment/card form
/// 3. When the user completes the operation, Bancard redirects to
///    `bancardvpos://result?status=success|cancel`
/// 4. The WebView intercepts this navigation via [shouldOverrideUrlLoading]
///    and CANCELS it — never actually navigating to that URL
/// 5. The result is emitted via [onResult] callback
class BancardWebView extends StatefulWidget {
  /// Bancard configuration.
  final BancardConfig config;

  /// Process ID obtained from [BancardService.initSingleBuy] or
  /// [BancardService.initCardRegistration].
  final String processId;

  /// Type of iframe to render.
  final BancardIframeType iframeType;

  /// Callback invoked when the operation completes.
  final ValueChanged<BancardPaymentResult> onResult;

  /// Optional loading widget shown while the WebView loads.
  final Widget? loadingWidget;

  /// Creates a new [BancardWebView].
  const BancardWebView({
    super.key,
    required this.config,
    required this.processId,
    required this.iframeType,
    required this.onResult,
    this.loadingWidget,
  });

  @override
  State<BancardWebView> createState() => _BancardWebViewState();
}

class _BancardWebViewState extends State<BancardWebView> {
  bool _isLoading = true;
  bool _resultEmitted = false;

  /// Builds the in-memory HTML that embeds the Bancard JS SDK.
  String _buildHtml() {
    final baseUrl = widget.config.environment.baseUrl;
    final scriptVersion =
        widget.iframeType == BancardIframeType.checkout ? '1.0.0' : '2.0.0';
    final scriptUrl =
        '$baseUrl/checkout/javascript/dist/bancard-checkout-$scriptVersion.js';

    final jsCall = widget.iframeType == BancardIframeType.checkout
        ? "Bancard.Checkout.createForm('bancard-container', '${widget.processId}', styles);"
        : "Bancard.Cards.createForm('bancard-container', '${widget.processId}', styles);";

    return '''<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <script src="$scriptUrl"></script>
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body { 
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      background: #ffffff;
      display: flex;
      justify-content: center;
      padding: 8px;
    }
    #bancard-container { 
      width: 100%; 
      max-width: 480px;
    }
    #bancard-container iframe {
      width: 100% !important;
      min-height: 400px;
      border: none;
    }
  </style>
</head>
<body>
  <div id="bancard-container"></div>
  <script>
    window.onload = function() {
      var styles = {
        'background-color': '#ffffff',
        'border-radius': '8px',
        'padding': '16px'
      };

      // Listen for postMessage events from the Bancard iframe
      window.addEventListener('message', function(e) {
        try {
          var data = typeof e.data === 'string' ? JSON.parse(e.data) : e.data;
          if (window.flutter_inappwebview) {
            window.flutter_inappwebview.callHandler('bancardEvent', JSON.stringify(data));
          }
        } catch(err) {
          // Ignore non-JSON messages
        }
      });

      $jsCall
    };
  </script>
</body>
</html>''';
  }

  /// Emits a result only once to prevent duplicate callbacks.
  void _emitResult(BancardPaymentResult result) {
    if (_resultEmitted) return;
    _resultEmitted = true;
    widget.onResult(result);
  }

  /// Handles the result based on success/failure/cancel.
  void _handleResult(bool isSuccess) {
    _emitResult(BancardPaymentResult(
      status: isSuccess
          ? BancardPaymentStatus.success
          : BancardPaymentStatus.failed,
      processId: widget.processId,
    ));
  }

  void _handleCancel() {
    _emitResult(const BancardPaymentResult(
      status: BancardPaymentStatus.cancelled,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final html = _buildHtml();
    final baseUrl = widget.config.environment.baseUrl;

    return Stack(
      children: [
        InAppWebView(
          initialData: InAppWebViewInitialData(
            data: html,
            baseUrl: WebUri(baseUrl),
            mimeType: 'text/html',
            encoding: 'utf-8',
          ),
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            domStorageEnabled: true,
            thirdPartyCookiesEnabled: true,
            mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
            useOnLoadResource: true,
            useShouldOverrideUrlLoading: true,
            allowFileAccessFromFileURLs: true,
            allowUniversalAccessFromFileURLs: true,
            mediaPlaybackRequiresUserGesture: false,
          ),
          onWebViewCreated: (controller) async {
            // CRITICAL on Android: enable cookies for iframe functionality
            await CookieManager.instance().setAcceptThirdPartyCookies(
              webView: controller,
              accept: true,
            );

            // Register JavaScript handler for postMessage events
            controller.addJavaScriptHandler(
              handlerName: 'bancardEvent',
              callback: (args) {
                if (args.isEmpty) return;
                try {
                  final raw = args.first.toString();
                  final data = jsonDecode(raw) as Map<String, dynamic>;
                  final action = data['action'] as String? ?? '';

                  switch (action) {
                    case 'purchase_success':
                    case 'add_new_card_success':
                      _handleResult(true);
                    case 'purchase_fail':
                    case 'add_new_card_fail':
                      _handleResult(false);
                    case 'purchase_cancel':
                    case 'form_cancelled':
                      _handleCancel();
                  }
                } catch (_) {
                  // Ignore malformed messages
                }
              },
            );
          },
          shouldOverrideUrlLoading: (controller, action) async {
            final url = action.request.url?.toString() ?? '';

            // Intercept the internal scheme used as return_url
            if (url.startsWith('bancardvpos://') ||
                url.startsWith('bancardflutter://')) {
              final uri = Uri.parse(url);
              final status = uri.queryParameters['status'];
              final isSuccess = status == 'success';
              _handleResult(isSuccess);
              // CRITICAL: cancel navigation — never actually load this URL
              return NavigationActionPolicy.CANCEL;
            }

            // Allow only Bancard domains
            const allowedHosts = [
              'vpos.infonet.com.py',
              'comercios.bancard.com.py',
            ];
            final host = action.request.url?.host ?? '';
            if (!allowedHosts.any((h) => host.contains(h))) {
              return NavigationActionPolicy.CANCEL;
            }

            return NavigationActionPolicy.ALLOW;
          },
          onLoadStop: (controller, url) {
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
          onReceivedError: (controller, request, error) {
            // Only handle errors for the main frame
            if (request.isForMainFrame == true) {
              _emitResult(BancardPaymentResult(
                status: BancardPaymentStatus.failed,
                responseDescription:
                    'WebView error: ${error.description}',
              ));
            }
          },
        ),
        if (_isLoading)
          widget.loadingWidget ??
              const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
