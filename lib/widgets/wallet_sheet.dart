import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';

Future<void> showWalletTopUp(
  BuildContext context,
  AppStore store, {
  String? neededAmount,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('YemekCüzdan yükle', style: brandTitle(context).copyWith(fontSize: 22)),
              const SizedBox(height: 6),
              Text(
                neededAmount == null
                    ? 'Güncel bakiye: ${store.wallet.toStringAsFixed(0)} ₺'
                    : 'Kapora için en az $neededAmount ₺ gerekli. Bakiye: ${store.wallet.toStringAsFixed(0)} ₺',
                style: const TextStyle(color: inkSoft),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final amount in const [100.0, 250.0, 500.0])
                    FilledButton(
                      onPressed: () {
                        store.topUp(amount);
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${amount.toStringAsFixed(0)} ₺ yüklendi.')),
                        );
                      },
                      style: FilledButton.styleFrom(backgroundColor: brand),
                      child: Text('+${amount.toStringAsFixed(0)} ₺'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
