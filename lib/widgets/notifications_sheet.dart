import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';

Future<void> showNotificationsSheet(
  BuildContext context,
  AppStore store, {
  void Function(AppNotification note)? onOpenNotification,
}) async {
  store.markAllNotificationsRead();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      final bottom = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          builder: (context, scroll) {
            return ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final notes = store.notifications;
                return SafeArea(
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0x22000000),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                        child: Row(
                          children: [
                            Expanded(child: Text('Bildirimler', style: brandTitle(context).copyWith(fontSize: 22))),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Kapat'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: notes.isEmpty
                            ? const Center(
                                child: Text(
                                  'Henüz bildirim yok.\nYeni sipariş ve durum değişiklikleri burada görünür.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: inkSoft, height: 1.4),
                                ),
                              )
                            : ListView.separated(
                                controller: scroll,
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                                itemCount: notes.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final note = notes[index];
                                  return _NoteTile(
                                    note: note,
                                    onTap: note.orderId == null
                                        ? null
                                        : () {
                                            Navigator.pop(context);
                                            final open = onOpenNotification ?? store.notificationNavigator;
                                            open?.call(note);
                                          },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
    },
  );
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, this.onTap});

  final AppNotification note;
  final VoidCallback? onTap;

  IconData get _icon {
    switch (note.kind) {
      case 'order_new':
        return Icons.restaurant_menu;
      case 'order_ready':
        return Icons.soup_kitchen_outlined;
      case 'order_cancel':
      case 'order_reject':
        return Icons.undo_rounded;
      case 'order_delivered':
        return Icons.check_circle_outline;
      case 'order_message':
        return Icons.chat_bubble_outline;
      default:
        return Icons.notifications_none;
    }
  }

  String _when(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}.${two(dt.month)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: sage,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: brand.withValues(alpha: 0.12),
          child: Icon(_icon, color: brandDeep),
        ),
        title: Text(note.title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${note.body}\n${_when(note.createdAt)}'),
        isThreeLine: true,
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      ),
    );
  }
}
