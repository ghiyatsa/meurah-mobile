import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';

/// Satu baris riwayat: judul, sorotan aktif, dan hapus lewat gestur geser.
///
/// Geser ke kiri tidak langsung menghapus atau membuka dialog: baris
/// kembali ke posisi awal dengan tone merah dan ikon hapus muncul di
/// dalamnya (gaya ikon permanen sebelumnya, tanpa teks). Mengetuk ikon
/// itu menyalakan konfirmasi inline Hapus/Batal seperti sebelumnya.
/// Setiap baris memiliki statusnya sendiri, sehingga beberapa baris
/// bisa disiapkan sekaligus lalu dihapus berurutan (multiple delete).
class HistoryRow extends StatefulWidget {
  const HistoryRow({
    super.key,
    required this.item,
    required this.active,
    required this.disabled,
    required this.onOpen,
    required this.onDelete,
  });

  final ConversationSummary item;
  final bool active;
  final bool disabled;
  final VoidCallback onOpen;

  /// Mengembalikan true bila percakapan benar-benar terhapus; false
  /// berarti penghapusan gagal dan baris harus kembali tampil.
  final Future<bool> Function() onDelete;

  @override
  State<HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<HistoryRow> {
  /// Baris sudah digeser: tone merah + ikon hapus tampil di dalamnya.
  bool _swiped = false;

  /// Ikon hapus sudah diketuk: konfirmasi inline Hapus/Batal tampil.
  bool _confirming = false;

  /// Sedang menganimasikan keluar (menyusut + memudar) sebelum callback
  /// hapus dipanggil, agar penghapusan tidak hilang seketika.
  bool _leaving = false;
  Timer? _autoCancel;
  Timer? _exitTimer;

  @override
  void dispose() {
    _autoCancel?.cancel();
    _exitTimer?.cancel();
    super.dispose();
  }

  void _armSwipe() {
    if (_swiped || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _swiped = true);
  }

  void _disarm() {
    _autoCancel?.cancel();
    if (!mounted) return;
    setState(() {
      _swiped = false;
      _confirming = false;
    });
  }

  void _armConfirm() {
    unawaited(HapticFeedback.selectionClick());
    _autoCancel?.cancel();
    setState(() => _confirming = true);
    _autoCancel = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _confirming = false);
    });
  }

  void _cancelConfirm() {
    _autoCancel?.cancel();
    if (mounted) setState(() => _confirming = false);
  }

  void _confirmDelete() {
    _autoCancel?.cancel();
    if (!mounted) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _confirming = false;
      _leaving = true;
    });
    final exitDuration = AppMotion.duration(context, AppMotion.small);
    _exitTimer = Timer(exitDuration, () async {
      if (!mounted) return;
      final deleted = await widget.onDelete();
      // Penghapusan gagal di server: kembalikan baris agar bisa
      // dicoba lagi — jangan tertinggal tak terlihat selamanya.
      if (!deleted && mounted) setState(() => _leaving = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final armed = _swiped || _confirming;
    // Latar baris (aktif/merah) sedikit lebih kecil dari lebar grup:
    // seluruh baris diberi inset horizontal 6dp di dalam daftar.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Dismissible(
        key: ValueKey(widget.item.id),
        // Sekali merah, baris terkunci: tidak bisa digeser lagi sampai
        // statusnya dibatalkan (ketuk badan baris / Batal / Hapus).
        direction: widget.disabled || armed
            ? DismissDirection.none
            : DismissDirection.endToStart,
        background: Container(
          decoration: BoxDecoration(
            color: context.appColors.dangerWash,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 18),
          child: Icon(
            LucideIcons.trash2,
            size: 18,
            color: context.appColors.danger,
          ),
        ),
        // Geser selalu dibatalkan: baris kembali ke posisi awal dan
        // status gesernya yang aktif (tone merah + ikon), bukan terhapus.
        confirmDismiss: (_) async {
          _armSwipe();
          return false;
        },
        onDismissed: (_) {},
        // Tone baris beranimasi halus saat berubah status (aktif/merah).
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.small),
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            color: armed
                ? context.appColors.dangerWash
                : widget.active
                ? context.appColors.surface
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: widget.active && !armed
                ? const [
                    BoxShadow(
                      color: Color(0x14101828),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.disabled || _confirming || _leaving
                  ? null
                  : _swiped
                  ? _disarm
                  : widget.onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 2, 0),
                // Saat terhapus, baris menyusut + memudar dulu sebelum
                // callback dipanggil; tinggi normal dikunci 36dp.
                child: AnimatedOpacity(
                  opacity: _leaving ? 0 : 1,
                  duration: AppMotion.duration(context, AppMotion.small),
                  curve: AppMotion.exit,
                  child: ClipRect(
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.small),
                      curve: AppMotion.exit,
                      height: _leaving ? 0 : 36,
                      child: SizedBox(
                        height: 36,
                        child: Row(
                          children: [
                            // Penanda pil vertikal ala Fluent / Microsoft pada item aktif.
                            AnimatedContainer(
                              duration: AppMotion.duration(
                                context,
                                AppMotion.micro,
                              ),
                              curve: AppMotion.enter,
                              width: 3,
                              // Pil tampil untuk percakapan aktif, dan selalu
                              // tampil (merah) selama baris dalam mode hapus —
                              // walau bukan percakapan aktif.
                              height: widget.active || armed ? 18 : 0,
                              decoration: BoxDecoration(
                                // Saat baris merah (digeser), pil ikut merah
                                // mengikuti tone barisnya.
                                color: armed
                                    ? context.appColors.danger
                                    : context.appColors.accent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                widget.item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: widget.active
                                      ? context.appColors.ink
                                      : context.appColors.inkSoft,
                                  fontSize: 13.5,
                                  fontWeight: widget.active
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: AppMotion.duration(
                                context,
                                AppMotion.micro,
                              ),
                              switchInCurve: Curves.easeOutBack,
                              switchOutCurve: AppMotion.exit,
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: ScaleTransition(
                                      scale: animation,
                                      child: child,
                                    ),
                                  ),
                              child: _confirming
                                  ? Row(
                                      key: const ValueKey('confirm'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextButton(
                                          onPressed: _confirmDelete,
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                context.appColors.danger,
                                            minimumSize: const Size(48, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          child: const Text('Hapus'),
                                        ),
                                        TextButton(
                                          onPressed: _cancelConfirm,
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                context.appColors.inkSoft,
                                            minimumSize: const Size(44, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          child: const Text('Batal'),
                                        ),
                                      ],
                                    )
                                  : _swiped
                                  ? IconButton(
                                      key: const ValueKey('swiped-trash'),
                                      tooltip: 'Hapus percakapan',
                                      padding: EdgeInsets.zero,
                                      style: IconButton.styleFrom(
                                        minimumSize: const Size(40, 36),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        foregroundColor:
                                            context.appColors.danger,
                                      ),
                                      onPressed: _armConfirm,
                                      icon: const Icon(
                                        LucideIcons.trash2,
                                        size: 17,
                                      ),
                                    )
                                  // Slot kanan idle 16dp: tepi kanan judul
                                  // sejajar tepi kiri panah kepala grup —
                                  // tidak melewatinya, tidak pula menyisakan
                                  // ruang kosong berlebihan di kanan.
                                  : const SizedBox(
                                      key: ValueKey('idle'),
                                      width: 16,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
