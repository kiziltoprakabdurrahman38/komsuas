import 'package:flutter/material.dart';

import '../theme.dart';

Future<String?> showReasonPicker(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<String> reasons,
  String confirmLabel = 'Onayla',
}) async {
  var selected = reasons.first;
  return showDialog<String>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialog) {
          return AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subtitle, style: const TextStyle(color: inkSoft)),
                  const SizedBox(height: 12),
                  for (final reason in reasons)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        selected == reason ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: selected == reason ? brand : inkSoft,
                      ),
                      title: Text(reason),
                      onTap: () => setDialog(() => selected = reason),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
              FilledButton(
                onPressed: () => Navigator.pop(context, selected),
                style: FilledButton.styleFrom(backgroundColor: brand),
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      );
    },
  );
}
