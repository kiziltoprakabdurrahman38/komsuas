import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';

class OrderQuickChat extends StatefulWidget {
  const OrderQuickChat({
    super.key,
    required this.store,
    required this.order,
    required this.fromCook,
  });

  final AppStore store;
  final LocalOrder order;
  final bool fromCook;

  @override
  State<OrderQuickChat> createState() => _OrderQuickChatState();
}

class _OrderQuickChatState extends State<OrderQuickChat> {
  final _field = TextEditingController();

  List<String> get _presets => widget.fromCook ? cookQuickMessages : customerQuickMessages;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final error = await widget.store.addOrderMessage(
      widget.order,
      text,
      fromCook: widget.fromCook,
    );
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    _field.clear();
    setState(() {});
  }

  String _when(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final fromCook = widget.fromCook;
    if (!order.canMessage && order.messages.isEmpty) return const SizedBox.shrink();
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Sipariş mesajları', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Telefon numarası paylaşılmaz.', style: TextStyle(color: inkSoft, fontSize: 12)),
        if (order.messages.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: sage,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final msg in order.messages)
                  Align(
                    alignment: msg.fromCook == fromCook ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      constraints: const BoxConstraints(maxWidth: 320),
                      decoration: BoxDecoration(
                        color: msg.fromCook == fromCook ? brand : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.text,
                            style: TextStyle(
                              color: msg.fromCook == fromCook ? Colors.white : ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${msg.fromCook ? 'Aşçı' : 'Müşteri'} · ${_when(msg.createdAt)}',
                            style: TextStyle(
                              color: msg.fromCook == fromCook ? Colors.white70 : inkSoft,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (order.canMessage) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final text in _presets)
                OutlinedButton(
                  onPressed: () => _send(text),
                  child: Text(text, style: const TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: EdgeInsets.only(bottom: inset > 0 ? 4 : 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _field,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (value) {
                      if (value.trim().isNotEmpty) _send(value);
                    },
                    decoration: const InputDecoration(
                      hintText: 'Özel mesaj yaz…',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () {
                    if (_field.text.trim().isEmpty) return;
                    _send(_field.text);
                  },
                  style: IconButton.styleFrom(backgroundColor: brand),
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
