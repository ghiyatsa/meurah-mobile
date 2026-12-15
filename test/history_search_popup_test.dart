import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meurah_mobile/features/history/widgets/history_search_popup.dart';
import 'package:meurah_mobile/meurah_api.dart';

void main() {
  testWidgets('popup pencarian menyaring daftar berdasarkan judul', (
    tester,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch / 1000;
    ConversationSummary item(String id, String title) => ConversationSummary(
      id: id,
      title: title,
      updatedAt: now,
      messageCount: 2,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: HistorySearchPopup(
              conversations: [
                item('c1', 'Bagaimana prosedur pengisian KRS?'),
                item('c2', 'Apa syarat mengajukan cuti akademik?'),
                item('c3', 'hallo'),
              ],
              activeConversationId: null,
              onOpen: (_) {},
              onDelete: (_) async => true,
            ),
          ),
        ),
      ),
    );

    // Awalnya hanya kolom cari yang tampil, konten disembunyikan.
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Bagaimana prosedur pengisian KRS?'), findsNothing);
    expect(find.text('hallo'), findsNothing);

    await tester.enterText(find.byType(TextField), 'cuti');
    await tester.pump();
    expect(find.text('Apa syarat mengajukan cuti akademik?'), findsOneWidget);
    expect(find.text('Bagaimana prosedur pengisian KRS?'), findsNothing);
    expect(find.text('hallo'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Tidak ada yang cocok'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    // Kartu daftar dilepas setelah animasi tutupnya selesai.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Bagaimana prosedur pengisian KRS?'), findsNothing);
    expect(find.text('hallo'), findsNothing);
  });
}
