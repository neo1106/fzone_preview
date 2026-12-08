import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import 'payment_panel.dart';

enum ProductKind { membership, classPackage, personalTraining, renew, classBooking }

class Product {
  Product({required this.kind, required this.id, required this.name, required this.price, this.note = '', this.description = '', this.subscribed = false, this.raw = const {}});
  final ProductKind kind;
  final int id;
  final String name;
  final num price;
  final String note;
  final String description;
  final bool subscribed;
  final Map<String, dynamic> raw;
}

/// Payment flow: pick a Duitku method (and trainer for private training),
/// open the payment page, then poll the order status. Returns true when paid.
Future<bool?> showPaySheet(BuildContext context, Product product) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PaySheet(product: product),
);

class _PaySheet extends StatefulWidget {
  const _PaySheet({required this.product});
  final Product product;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  final _api = Session.instance.api;
  List<Map<String, dynamic>> _trainers = [];
  int? _trainer;
  bool _loading = true;
  bool _paying = false;
  String? _error;
  Map<String, dynamic>? _order;
  Map<String, dynamic>? _ticket; // cashier queue ticket
  int _credits = 0; // usable class credits for a class booking
  late String _channel = 'duitku';
  String _status = '';
  Timer? _timer;
  int _polls = 0;

  Product get p => widget.product;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      if (p.kind == ProductKind.classBooking) {
        final res = await _api.get('/member/classes/my-packages', query: {'class_id': p.raw['class_id']});
        for (final sub in asList(res['data']).map(asMap)) {
          if (sub['is_active'] == true && sub['covers_class'] == true) _credits += toNum(sub['available_credits']).toInt();
        }
        if (_credits > 0) _channel = 'credit';
      }
      if (p.kind == ProductKind.personalTraining) {
        final res = await _api.get('/member/private-training/packages/${p.id}/trainers');
        _trainers = asList(res['data']).map(asMap).toList();
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pay() async {
    if (p.kind == ProductKind.personalTraining && _trainer == null) {
      toast(context, 'Pilih trainer.', error: true);
      return;
    }
    if (_channel == 'credit') {
      await _payWithCredit();
      return;
    }
    if (_channel == 'cashier') {
      await _sendToCashier();
      return;
    }
    setState(() => _paying = true);
    try {
      final res = switch (p.kind) {
        ProductKind.membership => await _api.post('/member/duitku/membership/purchase', body: {'membership_id': p.id}),
        ProductKind.renew => await _api.post('/member/duitku/membership/renew/${p.id}', body: const {}),
        ProductKind.classPackage => await _api.post('/member/duitku/class-package/purchase', body: {'package_id': p.id}),
        ProductKind.personalTraining => await _api.post('/member/duitku/private-training/purchase', body: {'package_id': p.id, 'trainer_id': _trainer}),
        ProductKind.classBooking => await _api.post('/member/duitku/class/book', body: {'schedule_id': p.id, 'class_id': p.raw['class_id']}),
      };
      if (!mounted) return;
      setState(() {
        _order = asMap(res['data']);
        _status = 'pending';
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
      await openPayment(context, _order!, onEvent: (_) => _check());
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  String get _itemType => switch (p.kind) {
    ProductKind.membership => 'membership',
    ProductKind.renew => 'renew',
    ProductKind.personalTraining => 'private_training',
    ProductKind.classPackage => 'class_package',
    ProductKind.classBooking => 'class_booking',
  };

  Future<void> _payWithCredit() async {
    setState(() => _paying = true);
    try {
      final res = await _api.post('/member/classes/${p.id}/book', body: {'payment_method': 'class_credit'});
      if (!mounted) return;
      toast(context, str(res['message'], 'Booking berhasil dengan kredit paket kelas.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _sendToCashier() async {
    setState(() => _paying = true);
    try {
      final res = await _api.post('/member/cashier-orders', body: {'item_type': _itemType, 'item_id': p.id, if (_trainer != null) 'trainer_id': _trainer});
      if (mounted) setState(() => _ticket = asMap(res['data']));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _cancelTicket() async {
    final id = _ticket?['id'];
    if (id == null || !await confirm(context, 'Batalkan pesanan', 'Batalkan pesanan di antrian kasir?', action: 'Batalkan')) return;
    if (!mounted) return;
    final ok = await runAction(context, () => _api.delete('/member/cashier-orders/$id'), success: 'Pesanan dibatalkan.');
    if (ok != null && mounted) Navigator.pop(context, false);
  }

  Future<void> _check() async {
    final id = _order?['order_id'];
    if (id == null || ++_polls > 60) {
      _timer?.cancel();
      return;
    }
    try {
      final res = await _api.get('/member/duitku/payment-status/$id');
      final status = str(asMap(res['data'])['status']).toLowerCase();
      if (!mounted) return;
      setState(() => _status = status);
      if (status == 'paid' || status == 'success' || status == 'completed') {
        _timer?.cancel();
        toast(context, 'Pembayaran berhasil.');
      } else if (status == 'failed' || status == 'expired' || status == 'cancelled') {
        _timer?.cancel();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final paid = _status == 'paid' || _status == 'success' || _status == 'completed';
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .86),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text(Fmt.rupiah(p.price), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: brand)),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ErrorBox(_error!)
            else if (_ticket != null)
              _ticketView()
            else if (_order != null)
              _orderView(paid)
            else
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  const Text('Cara pembayaran', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (p.kind == ProductKind.classBooking)
                    Column(children: [
                      _channelTile('credit', Icons.confirmation_number_rounded, 'Kredit Paket Kelas', _credits > 0 ? 'Sisa $_credits kredit yang berlaku untuk kelas ini' : 'Tidak ada kredit yang berlaku untuk kelas ini', enabled: _credits > 0),
                      const SizedBox(height: 10),
                      _channelTile('duitku', Icons.credit_card_rounded, 'Bayar online (Duitku)', 'VA, e-wallet, QRIS'),
                      const SizedBox(height: 10),
                      _channelTile('cashier', Icons.storefront_rounded, 'Bayar di kasir', 'Masuk antrian kasir'),
                    ])
                  else
                    Row(children: [
                      Expanded(child: _channelTile('duitku', Icons.credit_card_rounded, 'Bayar online', 'Duitku: VA, e-wallet, QRIS')),
                      const SizedBox(width: 10),
                      Expanded(child: _channelTile('cashier', Icons.storefront_rounded, 'Bayar di kasir', 'Masuk antrian kasir')),
                    ]),
                  const SizedBox(height: 16),
                  if (p.kind == ProductKind.personalTraining) ...[
                    const Text('Pilih trainer', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    if (_trainers.isEmpty) const Text('Belum ada trainer tersedia.'),
                    RadioGroup<int>(
                      groupValue: _trainer,
                      onChanged: (v) => setState(() => _trainer = v),
                      child: Column(children: [
                        for (final t in _trainers)
                          RadioListTile<int>(
                            value: toNum(t['id']).toInt(),
                            secondary: Avatar(name: pick(t, ['name', 'trainer_name'], '?'), photo: t['photo'] ?? t['avatar'], size: 40),
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(pick(t, ['name', 'trainer_name'], 'Trainer'), style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text([if (t['is_leader'] == true) 'Leader', pick(t, ['specialization'])].where((e) => e.isNotEmpty).join(' • ')),
                            contentPadding: EdgeInsets.zero,
                          ),
                      ]),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.info_outline_rounded, color: brand, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_infoText(), style: const TextStyle(fontSize: 13, height: 1.4))),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _paying ? null : _pay,
                    child: _paying
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : Text(switch (_channel) { 'cashier' => 'Kirim ke antrian kasir', 'credit' => 'Booking dengan kredit', _ => 'Bayar sekarang' }),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  String _infoText() {
    if (_channel == 'duitku') return 'Pilih metode pembayaran (virtual account, e-wallet, QRIS, kartu) langsung di halaman pembayaran Duitku yang terbuka di dalam aplikasi.';
    if (_channel == 'credit') return 'Satu kredit paket kelas Anda dipakai untuk booking ini. Kredit dipotong saat Anda check-in di gym.';
    if (p.kind == ProductKind.classBooking) return 'Booking masuk antrian kasir dan kasir mendapat notifikasi. Tempat di kelas baru dipesan setelah kasir memproses pembayaran Anda, jadi segera datang ke kasir dengan nomor antrian.';
    return 'Pesanan Anda masuk antrian kasir dan kasir mendapat notifikasi. Datang ke kasir dengan nomor antrian untuk membayar; paket aktif setelah kasir memproses pembayaran.';
  }

  Widget _channelTile(String value, IconData icon, String title, String subtitle, {bool enabled = true}) {
    final selected = _channel == value && enabled;
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: InkWell(
      onTap: enabled ? () => setState(() => _channel = value) : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? brand.withValues(alpha: .08) : null,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? brand : Theme.of(context).dividerColor, width: selected ? 1.8 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: selected ? brand : Theme.of(context).hintColor),
            const Spacer(),
            if (selected) const Icon(Icons.check_circle_rounded, color: brand, size: 20),
          ]),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor, height: 1.25)),
        ]),
      ),
    ));
  }

  Widget _ticketView() {
    final t = _ticket!;
    final position = t['position'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF0B1B4D), brand, Color(0xFF06B6D4)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(children: [
          const Text('Nomor antrian kasir', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(str(t['queue_number'], '-'), style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900, letterSpacing: 2)),
          if (position != null) Text('Urutan ke-$position', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
      ),
      const SizedBox(height: 14),
      const Text('Pesanan terkirim. Kasir sudah mendapat notifikasi — tunjukkan nomor ini saat tiba di kasir untuk membayar.', textAlign: TextAlign.center, style: TextStyle(height: 1.4)),
      const SizedBox(height: 14),
      OutlinedButton(onPressed: _cancelTicket, child: const Text('Batalkan pesanan')),
      const SizedBox(height: 8),
      FilledButton(onPressed: () => Navigator.pop(context, false), child: const Text('Selesai')),
    ]);
  }

  Widget _orderView(bool paid) {
    return Flexible(
      child: ListView(shrinkWrap: true, children: [
        if (paid) ...[
          const Icon(Icons.check_circle, size: 56, color: Colors.green),
          const SizedBox(height: 10),
          const Text('Pembayaran berhasil', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('Paket Anda sudah aktif.', textAlign: TextAlign.center),
        ] else ...[
          PaymentPanel(order: _order!),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text('Menunggu pembayaran…', style: TextStyle(color: Theme.of(context).hintColor, fontWeight: FontWeight.w700)),
          ]),
        ],
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.pop(context, paid), child: Text(paid ? 'Selesai' : 'Tutup')),
      ]),
    );
  }
}
