import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_info.dart';
import '../../app/app_theme.dart';
import '../../meurah_api.dart';
import '../../widgets/avatar.dart';
import '../../widgets/floating_app_bar.dart';
import '../../widgets/meurah_mark.dart';

/// Halaman pengaturan: profil akun dan info aplikasi.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.user,
    required this.onCheckUpdate,
    required this.checkingUpdate,
  });

  final MeurahUser? user;

  /// Pemeriksaan pembaruan manual (tombol di kartu Tentang Aplikasi).
  /// Mengembalikan pesan snackbar, atau null bila dialog ditampilkan.
  final Future<String?> Function()? onCheckUpdate;

  /// Sedang memeriksa pembaruan; tombol dinonaktifkan + spinner tampil.
  final bool checkingUpdate;

  @override
  Widget build(BuildContext context) {
    // Berlangganan tema agar halaman ikut dibangun ulang saat brightness
    // sistem berubah.
    Theme.of(context);
    final current = user;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(
          FloatingAppBar.barHeight + FloatingAppBar.topMargin,
        ),
        child: FloatingAppBar(
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              minimumSize: const Size.square(44),
              foregroundColor: context.appColors.ink,
            ),
            icon: const Icon(LucideIcons.arrowLeft, size: 20),
          ),
          title: Text(
            'Pengaturan',
            style: TextStyle(
              fontFamily: 'GoogleSans',
              fontSize: 18,
              color: context.appColors.ink,
            ),
          ),
        ),
      ),
      body: Builder(
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              24,
            ),
            children: [
              const _SectionLabel('Profil Akun'),
              const SizedBox(height: 8),
              _SectionCard(
                child: current == null
                    ? Row(
                        children: [
                          Icon(
                            LucideIcons.circleUser,
                            size: 28,
                            color: context.appColors.inkFaint,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Belum masuk',
                                  style: TextStyle(
                                    color: context.appColors.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Masuk dengan Google dari panel riwayat untuk menyimpan percakapan.',
                                  style: TextStyle(
                                    color: context.appColors.inkFaint,
                                    fontSize: 12.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Avatar(
                            name: current.name ?? current.email,
                            picture: current.picture,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.name ?? current.email,
                                  style: TextStyle(
                                    color: context.appColors.ink,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  current.email,
                                  style: TextStyle(
                                    color: context.appColors.inkSoft,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 20),
              const _SectionLabel('Tentang Aplikasi'),
              const SizedBox(height: 8),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MeurahMark(size: 26),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Meurah',
                                style: TextStyle(
                                  fontFamily: 'GoogleSans',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: context.appColors.ink,
                                ),
                              ),
                              Text(
                                'Versi $kCurrentAppVersion',
                                style: TextStyle(
                                  color: context.appColors.inkFaint,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Asisten informasi akademik Universitas Malikussaleh. Menjawab pertanyaan rutin mahasiswa langsung dari dokumen resmi kampus.',
                      style: TextStyle(
                        color: context.appColors.inkSoft,
                        fontSize: 13,
                        height: 1.55,
                      ),
                    ),
                    SizedBox(height: 12),
                    Divider(height: 1),
                    SizedBox(height: 10),
                    _ReadOnlyRow(
                      label: 'Situs web',
                      value: 'meurah.ghiyatsa.web.id',
                    ),
                    SizedBox(height: 6),
                    Divider(height: 1),
                    SizedBox(height: 4),
                    InkWell(
                      onTap: checkingUpdate
                          ? null
                          : () async {
                              final message = await onCheckUpdate?.call();
                              if (message == null || !context.mounted) {
                                return;
                              }
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text(message)));
                            },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.refreshCw,
                              size: 17,
                              color: context.appColors.inkSoft,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Periksa pembaruan',
                                style: TextStyle(
                                  color: context.appColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (checkingUpdate)
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: context.appColors.inkFaint,
                                ),
                              )
                            else
                              Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: context.appColors.inkFaint,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          color: context.appColors.inkFaint,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appColors.line),
      ),
      child: child,
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(color: context.appColors.inkFaint, fontSize: 12.5),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: context.appColors.inkSoft,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
