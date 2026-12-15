import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../history_controller.dart';
import 'history_row.dart';

/// Popup melayang pencarian riwayat dari ikon cari di header home:
/// dua kartu bertumpuk selebar sama — kartu input pill di atas dan
/// kartu daftar hasil di bawahnya. Awalnya hanya kartu input yang
/// tampil dan langsung fokus (klik ikon cari langsung mengetik);
/// setelah ada
/// query, kartu daftar mengembang ke bawah (tingginya saja yang
/// berubah, dengan batas tinggi maksimum) dan radius kartu input
/// menyesuaikan dari pill penuh menjadi mengikuti kartu daftar.
class HistorySearchPopup extends StatefulWidget {
  const HistorySearchPopup({
    super.key,
    required this.conversations,
    required this.activeConversationId,
    required this.onOpen,
    required this.onDelete,
  });

  final List<ConversationSummary> conversations;
  final String? activeConversationId;
  final ValueChanged<ConversationSummary> onOpen;
  final Future<bool> Function(ConversationSummary) onDelete;

  @override
  State<HistorySearchPopup> createState() => _HistorySearchPopupState();
}

class _HistorySearchPopupState extends State<HistorySearchPopup>
    with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _fieldFocus = FocusNode();
  String _query = '';
  bool _focused = false;

  // Satu pengendali untuk radius kartu input DAN tinggi kartu daftar
  // agar keduanya bergerak dan selesai di frame yang sama (seamless).
  late final AnimationController _expandController;
  late final CurvedAnimation _expandCurve;
  bool _listShown = false;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: AppMotion.micro,
    );
    _expandCurve = CurvedAnimation(
      parent: _expandController,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    _expandController.addStatusListener(_onExpandStatus);
    _controller.addListener(_onChanged);
    _fieldFocus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _expandController.removeStatusListener(_onExpandStatus);
    _expandCurve.dispose();
    _expandController.dispose();
    _controller.removeListener(_onChanged);
    _fieldFocus.removeListener(_onFocusChanged);
    _controller.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  void _onExpandStatus(AnimationStatus status) {
    // Kartu daftar dilepas dari pohon setelah animasi tutup selesai.
    if (status == AnimationStatus.dismissed &&
        _listShown &&
        _query.trim().isEmpty &&
        mounted) {
      setState(() => _listShown = false);
    }
  }

  void _onChanged() {
    final query = _controller.text;
    if (query == _query) return;
    final expanded = query.trim().isNotEmpty;
    setState(() {
      _query = query;
      if (expanded) _listShown = true;
    });
    _expandController.duration = AppMotion.duration(context, AppMotion.micro);
    if (expanded) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  void _onFocusChanged() {
    final focused = _fieldFocus.hasFocus;
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final q = _query.trim().toLowerCase();
    final expanded = q.isNotEmpty;
    final visible = expanded
        ? widget.conversations
              .where((item) => item.title.toLowerCase().contains(q))
              .toList()
        : widget.conversations;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kartu input (atas): pill penuh saat awal (radius 22 =
          // setengah tinggi kartu 44dp, sebanding pill header);
          // radiusnya menyesuaikan ke 16 mengikuti kartu daftar.
          // Keduanya digerakkan satu AnimationController
          // (_expandCurve) yang sama agar radius selesai tepat
          // bersamaan dengan kartu daftar mengembang.
          AnimatedBuilder(
            animation: _expandCurve,
            builder: (context, child) {
              final t = _expandCurve.value;
              return Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.surfaceTwo,
                  borderRadius: BorderRadius.circular(22 - 6 * t),
                  border: Border.all(
                    color: _focused ? colors.accent : colors.line,
                  ),
                  boxShadow: t <= 0.001
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF101828)
                                .withValues(alpha: 0.102 * t),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: child,
              );
            },
            // Ikon cari, teks, dan tombol hapus ditata dalam satu
            // baris dengan perataan tengah (crossAxisAlignment
            // default Row) agar garis tengahnya selalu sejajar —
            // tidak lagi memakai prefixIcon/suffixIcon bawaan yang
            // membuat teks top-aligned terhadap ikon yang ter-center.
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _fieldFocus.requestFocus(),
                  child: SizedBox(
                    width: 48,
                    height: 44,
                    child: Center(
                      child: Icon(
                        LucideIcons.search,
                        size: 20,
                        color: colors.inkFaint,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _fieldFocus,
                    // Klik ikon cari langsung fokus ke input.
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    style: TextStyle(color: colors.ink, fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText: 'Cari percakapan',
                      hintStyle: TextStyle(
                        color: colors.inkFaint,
                        fontSize: 14.5,
                      ),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (_query.isNotEmpty)
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: _controller.clear,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: colors.inkFaint,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Kartu daftar (bawah): mengembang ke bawah dari posisi
          // atasnya; tingginya digerakkan _expandCurve yang sama
          // dengan radius kartu input agar keduanya selesai di
          // frame yang sama, dengan batas maks. pada ConstrainedBox.
          if (_listShown)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AnimatedBuilder(
                animation: _expandCurve,
                builder: (context, child) {
                  return ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: _expandCurve.value.clamp(0.0, 1.0),
                      child: child,
                    ),
                  );
                },
                child: Material(
                  color: colors.surface,
                  elevation: 8,
                  shadowColor: const Color(0x1A101828),
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(16),
                  // AnimatedSize menghaluskan perubahan tinggi kartu
                  // saat jumlah hasil berubah per ketukan (termasuk
                  // ke keadaan kosong), tanpa menyentak mengecil.
                  child: AnimatedSize(
                    duration: AppMotion.duration(context, AppMotion.micro),
                    curve: AppMotion.enter,
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 380),
                      // Padding atas-bawah permanen di luar area scroll:
                      // baris hasil tidak langsung menyentuh border kartu
                      // saat daftar digulir.
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 10),
                        child: visible.isEmpty
                            ? _emptyState()
                            : ListView(
                                shrinkWrap: true,
                                padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                                children: [
                                  for (final group in _grouped(
                                    visible,
                                  ).entries) ...[
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        10,
                                        10,
                                        10,
                                        2,
                                      ),
                                      child: Text(
                                        group.key,
                                        style: TextStyle(
                                          color: colors.inkFaint,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.0,
                                        ),
                                      ),
                                    ),
                                    for (final item in group.value)
                                      HistoryRow(
                                        item: item,
                                        active:
                                            item.id ==
                                            widget.activeConversationId,
                                        disabled: false,
                                        // Penutupan dialog dilakukan pemanggil
                                        // (chat_page) — jangan pop di sini juga,
                                        // pop ganda akan menutup halaman home.
                                        onOpen: () => widget.onOpen(item),
                                        onDelete: () => widget.onDelete(item),
                                      ),
                                  ],
                                ],
                              ),
                      ), // Padding dalam
                    ), // ConstrainedBox
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Map<String, List<ConversationSummary>> _grouped(
    List<ConversationSummary> items,
  ) {
    final groups = <String, List<ConversationSummary>>{};
    for (final item in items) {
      groups.putIfAbsent(groupLabel(item.updatedAt), () => []).add(item);
    }
    return groups;
  }

  Widget _emptyState() {
    final colors = context.appColors;
    // Tinggi tetap agar kartu tidak mengecil mendadak (atau
    // melebar ke maksimum) saat hasil kosong; isi ditengahkan.
    return SizedBox(
      height: 150,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tidak ada yang cocok',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'GoogleSans',
                  fontSize: 15,
                  color: colors.inkSoft,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Coba kata kunci lain.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.inkFaint,
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
