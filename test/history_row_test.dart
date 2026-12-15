import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:meurah_mobile/features/history/widgets/history_row.dart';
import 'package:meurah_mobile/meurah_api.dart';

void main() {
  Widget host({required Future<bool> Function() onDelete}) => MaterialApp(
    home: Scaffold(
      body: HistoryRow(
        item: const ConversationSummary(
          id: 'c1',
          title: 'Judul uji',
          updatedAt: 0,
          messageCount: 2,
        ),
        active: false,
        disabled: false,
        onOpen: () {},
        onDelete: onDelete,
      ),
    ),
  );

  testWidgets(
    'geser mengaktifkan ikon hapus di baris, konfirmasi inline seperti sebelumnya',
    (tester) async {
      var deleted = 0;
      await tester.pumpWidget(
        host(
          onDelete: () async {
            deleted++;
            return true;
          },
        ),
      );

      // Awalnya bersih: tanpa ikon hapus; tinggi baris tetap 36dp.
      expect(find.byIcon(LucideIcons.trash2), findsNothing);
      expect(find.text('Judul uji'), findsOneWidget);
      expect(
        tester.getSize(find.byType(HistoryRow)).height,
        greaterThanOrEqualTo(36),
      );

      // Geser ke kiri: baris kembali ke posisi awal, ikon hapus muncul
      // di dalamnya (tone merah), belum ada yang terhapus/dialog.
      final trashButton = find.byKey(const ValueKey('swiped-trash'));
      double pillHeight() => tester
          .getSize(
            find.byWidgetPredicate(
              (w) => w is AnimatedContainer && w.constraints?.minWidth == 3,
            ),
          )
          .height;
      expect(pillHeight(), 0);
      await tester.fling(find.text('Judul uji'), const Offset(-600, 0), 1200);
      await tester.pumpAndSettle();
      expect(trashButton, findsOneWidget);
      expect(find.text('Hapus percakapan?'), findsNothing);
      expect(deleted, 0);
      // Pil aksen ikut tampil (merah) walau baris bukan percakapan aktif.
      expect(pillHeight(), 18);

      // Sudah merah: digeser lagi tidak terjadi apa-apa (terkunci).
      await tester.fling(find.text('Judul uji'), const Offset(-600, 0), 1200);
      await tester.pumpAndSettle();
      expect(trashButton, findsOneWidget);
      expect(deleted, 0);

      // Ketuk badan baris membatalkan mode merah.
      await tester.tap(find.text('Judul uji'));
      await tester.pumpAndSettle();
      expect(trashButton, findsNothing);
      expect(pillHeight(), 0);

      // Geser lagi untuk lanjut ke konfirmasi inline.
      await tester.fling(find.text('Judul uji'), const Offset(-600, 0), 1200);
      await tester.pumpAndSettle();
      expect(trashButton, findsOneWidget);

      // Ketuk ikon: konfirmasi inline Hapus/Batal seperti sebelumnya.
      await tester.tap(trashButton);
      await tester.pumpAndSettle();
      expect(find.text('Hapus'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
      expect(deleted, 0);

      // Batal: kembali ke keadaan ikon-saja (masih tone merah).
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(deleted, 0);
      expect(trashButton, findsOneWidget);

      // Ketuk ikon lagi lalu Hapus: callback hapus terpanggil.
      await tester.tap(trashButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      // Baris menyusut/memudar dulu (220ms) sebelum callback dipanggil.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(deleted, 1);
    },
  );

  testWidgets('hapus gagal di server: baris kembali tampil, bukan hantu', (
    tester,
  ) async {
    await tester.pumpWidget(host(onDelete: () async => false));

    await tester.fling(find.text('Judul uji'), const Offset(-600, 0), 1200);
    await tester.pumpAndSettle();
    final trashButton = find.byKey(const ValueKey('swiped-trash'));
    await tester.tap(trashButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // Penghapusan gagal: baris pulih (tinggi kembali 36dp) dan tetap
    // dalam keadaan merah agar bisa dicoba lagi atau dibatalkan.
    expect(
      tester.getSize(find.byType(HistoryRow)).height,
      greaterThanOrEqualTo(36),
    );
    expect(trashButton, findsOneWidget);
  });
}
