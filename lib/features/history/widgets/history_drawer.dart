import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../../update/widgets/update_card.dart';
import '../history_controller.dart';
import 'history_footer.dart';
import 'history_header.dart';
import 'history_row.dart';
import 'history_skeleton.dart';

/// Panel riwayat: drawer di ponsel, bentuknya mengikuti panel web.
class HistoryDrawer extends StatefulWidget {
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
    required this.hasMore,
    required this.onNewConversation,
    required this.onOpen,
    required this.onDelete,
    required this.onRefresh,
    required this.onLogin,
    required this.onSignOut,
    required this.onSettings,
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
  final bool hasMore;
  final VoidCallback onNewConversation;
  final ValueChanged<ConversationSummary> onOpen;
  final Future<bool> Function(ConversationSummary) onDelete;
  final Future<void> Function({bool silent, bool full}) onRefresh;
  final VoidCallback onLogin;
  final VoidCallback onSignOut;
  final VoidCallback onSettings;
  final ValueChanged<String> onUpdateTap;

  @override
  State<HistoryDrawer> createState() => _HistoryDrawerState();
}

class _HistoryDrawerState extends State<HistoryDrawer> {
  /// Label grup yang sedang diciutkan.
  final Set<String> _collapsedGroups = {};

  /// Default collapse hanya diterapkan sekali: grup pertama (paling baru)
  /// tetap terbuka, grup berikutnya diciutkan.
  bool _collapseInitialized = false;

  bool get signedIn => widget.signedIn;
  bool get loading => widget.loading;
  List<ConversationSummary> get conversations => widget.conversations;
  String? get activeConversationId => widget.activeConversationId;
  bool get sending => widget.sending;
  MeurahUser? get user => widget.user;
  bool get googleAvailable => widget.googleAvailable;
  AppUpdateInfo? get updateInfo => widget.updateInfo;
  bool get hasMore => widget.hasMore;
  VoidCallback get onNewConversation => widget.onNewConversation;
  ValueChanged<ConversationSummary> get onOpen => widget.onOpen;
  Future<bool> Function(ConversationSummary) get onDelete => widget.onDelete;
  Future<void> Function({bool silent, bool full}) get onRefresh =>
      widget.onRefresh;
  VoidCallback get onLogin => widget.onLogin;
  VoidCallback get onSignOut => widget.onSignOut;
  VoidCallback get onSettings => widget.onSettings;
  ValueChanged<String> get onUpdateTap => widget.onUpdateTap;

  @override
  void initState() {
    super.initState();
    _initCollapseIfNeeded();
  }

  @override
  void didUpdateWidget(covariant HistoryDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _initCollapseIfNeeded();
  }

  /// Penanda collapse awal diterapkan sekali dari luar build():
  /// grup pertama (paling baru) terbuka, grup berikutnya diciutkan.
  void _initCollapseIfNeeded() {
    if (_collapseInitialized || widget.conversations.isEmpty) return;
    final groups = <String, List<ConversationSummary>>{};
    for (final item in widget.conversations) {
      groups.putIfAbsent(groupLabel(item.updatedAt), () => []).add(item);
    }
    if (groups.isEmpty) return;
    _collapseInitialized = true;
    _collapsedGroups.addAll(groups.keys.skip(1));
  }

  @override
  Widget build(BuildContext context) {
    final panelShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: context.appColors.line),
    );
    return Drawer(
      width: _drawerWidth(context) + 12,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: SafeArea(
        child: Padding(
          // Margin kiri & atas/bawah agar sidebar mengambang dan posisi tombol
          // tutup sejajar tepat dengan tombol buka di header mengambang.
          padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
          child: Column(
            children: [
              Expanded(
                child: Material(
                  color: context.appColors.sidebar,
                  elevation: 8,
                  shadowColor: const Color(0x1A101828),
                  clipBehavior: Clip.antiAlias,
                  shape: panelShape,
                  child: Column(
                    children: [
                      HistoryHeader(
                        sending: sending,
                        onNewConversation: onNewConversation,
                        // Tutup panel dulu agar halaman tidak bertumpuk
                        // di atas drawer.
                        onSettings: () {
                          Navigator.pop(context);
                          onSettings();
                        },
                      ),
                      Expanded(child: _historyList(context)),
                      if (updateInfo != null)
                        UpdateCard(info: updateInfo!, onTap: onUpdateTap),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: context.appColors.sidebar,
                elevation: 8,
                shadowColor: const Color(0x1A101828),
                clipBehavior: Clip.antiAlias,
                shape: panelShape,
                child: HistoryFooter(
                  user: user,
                  googleAvailable: googleAvailable,
                  onLogin: onLogin,
                  // Tutup panel dulu agar lembar konfirmasi tidak
                  // bertumpuk di atas drawer.
                  onSignOut: () {
                    Navigator.pop(context);
                    onSignOut();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _drawerWidth(BuildContext context) {
    final available = MediaQuery.sizeOf(context).width * 0.88;
    return available < 288 ? available : 288;
  }

  /// Kepala grup riwayat: seluruh baris bisa diketuk untuk menciutkan /
  /// membuka grupnya; panah di kanan berputar 90° sebagai penanda.
  Widget _groupHeader(String label) {
    final collapsed = _collapsedGroups.contains(label);
    // Jarak atas ke grup sebelumnya di luar InkWell agar area ripple
    // simetris terhadap konten: teks + panah tepat di tengah sorotan.
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() {
            if (collapsed) {
              _collapsedGroups.remove(label);
            } else {
              _collapsedGroups.add(label);
            }
          }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: context.appColors.inkFaint,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      // Tinggi kotak = tinggi huruf agar pusat visual teks
                      // sejajar dengan pusat ikon panah di sampingnya.
                      height: 1.0,
                    ),
                  ),
                ),
                // Koreksi optik terukur: pusat massa tinta panah harus sama
                // dengan pusat massa tinta teks; digeser +0,5dp.
                Transform.translate(
                  offset: const Offset(0, 0.5),
                  child: AnimatedRotation(
                    turns: collapsed ? -0.25 : 0,
                    duration: AppMotion.duration(context, AppMotion.small),
                    curve: AppMotion.enter,
                    child: Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: context.appColors.inkFaint,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _historyList(BuildContext context) {
    if (!signedIn) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Text(
          'Masuk untuk menyimpan dan membuka riwayat.',
          style: TextStyle(
            color: context.appColors.inkFaint,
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
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 28, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Belum ada riwayat',
              style: TextStyle(
                fontFamily: 'GoogleSans',
                fontSize: 15,
                color: context.appColors.inkSoft,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Percakapan yang Anda mulai akan muncul di sini.',
              style: TextStyle(
                color: context.appColors.inkFaint,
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
            _groupHeader(group.key),
            AnimatedSize(
              duration: AppMotion.duration(context, AppMotion.small),
              curve: AppMotion.enter,
              alignment: Alignment.topCenter,
              child: _collapsedGroups.contains(group.key)
                  ? const SizedBox.shrink()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                    ),
            ),
          ],
          if (hasMore)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: loading ? null : () => onRefresh(full: true),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Muat semua riwayat',
                            style: TextStyle(
                              color: context.appColors.inkFaint,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1.0,
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(0, 0.5),
                          child: Icon(
                            LucideIcons.chevronDown,
                            size: 16,
                            color: context.appColors.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
