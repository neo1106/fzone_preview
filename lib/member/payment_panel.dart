import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/util.dart';
import '../ui/kit.dart';
import 'duitku_pop.dart';

const _defaultPopScript = 'https://app-prod.duitku.com/lib/js/duitku.js';

/// The Duitku reference of an order: sent explicitly, or taken from the payment page URL.
String popReference(Map<String, dynamic> order) {
  final direct = pick(order, ['reference', 'reference_number', 'gateway_payment_id']);
  if (direct.isNotEmpty) return direct;
  return Uri.tryParse(pick(order, ['payment_url']))?.queryParameters['reference'] ?? '';
}

/// Opens the Duitku payment for an order without leaving the app:
/// the POP overlay on the web, or the payment page in an in-app WebView on Android/iOS.
/// [onEvent] reports `success`, `pending`, `error` or `close` (web overlay only).
Future<void> openPayment(BuildContext context, Map<String, dynamic> order, {void Function(String event)? onEvent}) async {
  final url = pick(order, ['payment_url']);
  if (kIsWeb) {
    final reference = popReference(order);
    final ok = reference.isNotEmpty && await openDuitkuPop(reference: reference, scriptUrl: pick(order, ['pop_script_url'], _defaultPopScript), onEvent: onEvent);
    if (!ok && context.mounted) toast(context, 'Halaman pembayaran tidak dapat dibuka. Coba lagi atau bayar di kasir.', error: true);
  } else if (url.isNotEmpty) {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PaymentWebViewPage(url: url)));
    onEvent?.call('close');
  }
}

/// Shows the payment instructions inside the app: a QR code (QRIS), a virtual-account /
/// payment code with a copy button, or - on native builds only - the gateway page in an in-app WebView.
/// Nothing here opens an external browser.
class PaymentPanel extends StatelessWidget {
  const PaymentPanel({super.key, required this.order, this.methodName = '', this.guide = ''});
  final Map<String, dynamic> order;
  final String methodName;
  final String guide;

  @override
  Widget build(BuildContext context) {
    final qr = pick(order, ['qr_string']);
    final va = pick(order, ['va_number', 'virtual_account_number', 'payment_code']);
    final url = pick(order, ['payment_url']);
    final amount = order['total_amount'] ?? order['amount'];
    final expires = Fmt.parse(order['expires_at'] ?? order['expired_at']);
    final hint = Theme.of(context).hintColor;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (amount != null) ...[
        Center(child: Text('Total pembayaran', style: TextStyle(color: hint, fontWeight: FontWeight.w700, fontSize: 12.5))),
        Center(child: Text(Fmt.rupiah(amount), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -.5, color: brand))),
        const SizedBox(height: 14),
      ],
      if (qr.isNotEmpty)
        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: Theme.of(context).dividerColor)),
            child: QrImageView(data: qr, size: 220, backgroundColor: Colors.white),
          ),
        )
      else if (va.isNotEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: brand.withValues(alpha: .07), borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(methodName.isEmpty ? 'Nomor pembayaran' : methodName, style: TextStyle(color: hint, fontWeight: FontWeight.w700, fontSize: 12.5)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: SelectableText(va, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1.2))),
              IconButton.filledTonal(
                tooltip: 'Salin',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: va));
                  if (context.mounted) toast(context, 'Nomor disalin.');
                },
              ),
            ]),
          ]),
        )
      else if (url.isNotEmpty)
        FilledButton.icon(
          onPressed: () => openPayment(context, order),
          icon: const Icon(Icons.payment_rounded),
          label: const Text('Lanjutkan pembayaran'),
        )
      else
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.orange.withValues(alpha: .12), borderRadius: BorderRadius.circular(16)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Expanded(child: Text('Halaman pembayaran belum tersedia untuk pesanan ini. Coba lagi atau bayar di kasir.', style: TextStyle(height: 1.4))),
          ]),
        ),
      if (expires != null) ...[
        const SizedBox(height: 12),
        Center(child: Text('Bayar sebelum ${Fmt.dateTime(expires.toIso8601String())}', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ],
      if (guide.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(guide, style: const TextStyle(fontSize: 13, height: 1.4)),
      ],
    ]);
  }
}

/// The gateway page inside the app (Android/iOS builds). Not used on the web preview.
class PaymentWebViewPage extends StatefulWidget {
  const PaymentWebViewPage({super.key, required this.url});
  final String url;

  @override
  State<PaymentWebViewPage> createState() => _PaymentWebViewPageState();
}

class _PaymentWebViewPageState extends State<PaymentWebViewPage> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) {
      if (mounted) setState(() => _loading = false);
    }))
    ..loadRequest(Uri.parse(widget.url));
  bool _loading = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pembayaran')),
    body: Stack(children: [
      WebViewWidget(controller: _controller),
      if (_loading) const Center(child: CircularProgressIndicator()),
    ]),
  );
}
