import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../../update/widgets/update_card.dart';
import '../history_controller.dart';
import 'history_footer.dart';
import 'history_header.dart';
import 'history_row.dart';
import 'history_skeleton.dart';

/// Panel riwayat: drawer di ponsel, bentuknya mengikuti panel web.
class HistoryDrawer extends StatelessWidget {
  const HistoryDrawer({
    super.key,
    required this.signedIn,
    required this.loading,
    required this.conversations,
    required this.activeConversationId,
    required this.sending,
    required this.user,
    required this.googleAvailable,
    required this.updateInfo,
    required this.onNewConversation,
    required this.onOpen,
    required this.onDelete,
    required this.onRefresh,
    required this.onLogin,
    required this.onSignOut,
    required this.onUpdateTap,
  });

  final bool signedIn;
  final bool loading;
  final List<ConversationSummary> conversations;
  final String? activeConversationId;
  final bool sending;
  final MeurahUser? user;
  final bool googleAvailable;
  final AppUpdateInfo? updateInfo;
  final VoidCallback onNewConversation;
  final ValueChanged<ConversationSummary> onOpen;
  final ValueChanged<ConversationSummary> onDelete;
  final Future<void> Function({bool silent, bool full}) onRefresh;
  final VoidCallback onLogin;
  final VoidCallback onSignOut;
  final ValueChanged<String> onUpdateTap;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: _drawerWidth(context),
      backgroundColor: Colors.white,
      elevation: 12,
      // Sudut kanan membulat; sisi kiri menempel tepi layar.
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
        side: BorderSide(color: AppColors.line),
      ),
      child: SafeArea(
        child: Column(
          children: [
            HistoryHeader(
              sending: sending,
              onNewConversation: onNewConversation,
            ),
            Expanded(child: _historyList(context)),
            const Divider(height: 1),
            if (updateInfo != null)
              UpdateCard(info: updateInfo!, onTap: onUpdateTap),
            HistoryFooter(
              user: user,
              googleAvailable: googleAvailable,
              onLogin: onLogin,
              // Tutup panel dulu agar lembar konfirmasi tidak bertumpuk
              // di atas drawer.
              onSignOut: () {
                Navigator.pop(context);
                onSignOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  double _drawerWidth(BuildContext context) {
    final available = MediaQuery.sizeOf(context).width * 0.88;
    return available < 312 ? available : 312;
  }

  Widget _historyList(BuildContext context) {
    if (!signedIn) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Text(
          'Masuk untuk menyimpan dan membuka riwayat.',
          style: TextStyle(
            color: AppColors.inkFaint,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
      );
    }
    // Kerangka hanya saat memang belum ada yang bisa ditampilkan; cache yang
    // sudah ada tidak ditutup oleh penyegaran diam-diam.
    if (loading && conversations.isEmpty) return const HistorySkeleton();
    if (conversations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 28, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Belum ada riwayat',
              style: TextStyle(
                fontFamily: 'GoogleSans',
                fontSize: 15,
                color: AppColors.inkSoft,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Percakapan yang Anda mulai akan muncul di sini.',
              style: TextStyle(
                color: AppColors.inkFaint,
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
    }
    final groups = <String, List<ConversationSummary>>{};
    for (final item in conversations) {
      groups.putIfAbsent(groupLabel(item.updatedAt), () => []).add(item);
    }
    return RefreshIndicator(
      onRefresh: () => onRefresh(full: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        children: [
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
              child: Text(
                group.key,
                style: const TextStyle(
                  color: AppColors.inkFaint,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            for (final item in group.value)
              HistoryRow(
                item: item,
                active: item.id == activeConversationId,
                disabled: loading,
                onOpen: () {
                  Navigator.pop(context);
                  onOpen(item);
                },
                onDelete: () => onDelete(item),
              ),
          ],
        ],
      ),
    );
  }
}
