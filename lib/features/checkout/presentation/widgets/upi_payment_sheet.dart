import 'dart:async';

import 'package:flutter/material.dart';

import 'package:oxro/features/checkout/data/upi_payment_service.dart';

enum UpiSheetResult { success, failed, cancelled, pending }

class UpiPaymentSheet extends StatefulWidget {
  const UpiPaymentSheet({
    super.key,
    required this.txnid,
    required this.amountPaise,
    required this.upiLabel,
  });
  final String txnid;
  final int amountPaise;
  final String upiLabel;

  @override
  State<UpiPaymentSheet> createState() => _UpiPaymentSheetState();
}

class _UpiPaymentSheetState extends State<UpiPaymentSheet>
    with WidgetsBindingObserver {
  String _status = 'pending';
  String? _error;
  bool _checking = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    _timer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _poll(silent: true),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  Future<void> _poll({bool silent = false}) async {
    if (_checking) return;
    setState(() {
      _checking = !silent;
      _error = null;
    });
    final r = await UpiPaymentService.instance.status(widget.txnid);
    if (!mounted) return;
    setState(() {
      _status = r.status;
      _checking = false;
      _error = r.error;
    });
    if (r.isSuccess) {
      _timer?.cancel();
      Navigator.of(context).pop(UpiSheetResult.success);
    } else if (r.isTerminalFailure) {
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rupees = (widget.amountPaise / 100).toStringAsFixed(2);
    final busy = _checking;
    final failed = _status == 'failed' || _status == 'cancelled';
    final pending = !failed && _status != 'success';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Complete UPI payment',
                    key: ValueKey('upi_sheet_title'),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  key: const ValueKey('upi_sheet_close'),
                  onPressed: () =>
                      Navigator.of(context).pop(UpiSheetResult.cancelled),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Pay Rs $rupees using ${widget.upiLabel}. We will confirm only after bank/PayU verification.',
              style: const TextStyle(color: Color(0xFF62758A)),
            ),
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('upi_sheet_status'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5EBF2)),
              ),
              child: Row(
                children: [
                  if (busy || pending)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      failed ? Icons.error_outline : Icons.check_circle,
                      color: failed ? Colors.red : Colors.green,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      failed
                          ? 'Payment not completed. You can retry.'
                          : busy
                          ? 'Checking payment status...'
                          : 'Waiting for payment confirmation...',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('upi_sheet_check'),
                onPressed: _checking ? null : () => _poll(),
                child: Text(
                  _checking ? 'Checking...' : 'I\'ve paid / Check status',
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('upi_sheet_retry'),
                    onPressed: () =>
                        Navigator.of(context).pop(UpiSheetResult.pending),
                    child: const Text('Try again'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton(
                    key: const ValueKey('upi_sheet_cancel'),
                    onPressed: () =>
                        Navigator.of(context).pop(UpiSheetResult.cancelled),
                    child: const Text('Change method'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Do not close the app until confirmation. Pending payments may take a moment.',
              style: TextStyle(fontSize: 12, color: Color(0xFF7A7A7A)),
            ),
          ],
        ),
      ),
    );
  }
}
