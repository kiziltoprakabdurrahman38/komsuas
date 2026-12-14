import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'notifications_sheet.dart';

class NotificationHost extends StatelessWidget {
  const NotificationHost({
    super.key,
    required this.store,
    required this.child,
    this.onBannerTap,
  });

  final AppStore store;
  final Widget child;
  final void Function(AppNotification note)? onBannerTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        AppNotification? banner;
        final id = store.latestBannerId;
        if (id != null) {
          for (final note in store.notifications) {
            if (note.id == id) {
              banner = note;
              break;
            }
          }
        }
        return Stack(
          children: [
            child,
            if (banner != null)
              Positioned(
                left: 16,
                right: 16,
                top: MediaQuery.paddingOf(context).top + 8,
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(16),
                  color: brandDeep,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      final note = banner!;
                      store.markNotificationRead(note.id);
                      store.clearBanner(note.id);
                      if (onBannerTap != null) {
                        onBannerTap!(note);
                      } else {
                        showNotificationsSheet(context, store);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      child: Row(
                        children: [
                          const Icon(Icons.notifications_active, color: Colors.white),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  banner.title,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  banner.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => store.clearBanner(banner!.id),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final unread = store.unreadNotificationCount;
        return IconButton(
          tooltip: 'Bildirimler',
          onPressed: () => showNotificationsSheet(
            context,
            store,
            onOpenNotification: store.notificationNavigator,
          ),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_outlined),
          ),
        );
      },
    );
  }
}
