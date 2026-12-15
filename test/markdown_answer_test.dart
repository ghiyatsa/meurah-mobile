import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meurah_mobile/markdown_answer.dart';

Widget _host(String content) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: ChatMarkdown(content: content, onLinkError: () {}),
    ),
  ),
);

void main() {
  testWidgets('penanda sitasi lama tidak tampil', (tester) async {
    await tester.pumpWidget(
      _host('Beban studi maksimal 24 SKS [Buku Panduan, hlm. 23].'),
    );

    expect(find.textContaining('24 SKS', findRichText: true), findsWidgets);
    expect(find.textContaining('hlm.', findRichText: true), findsNothing);
  });

  testWidgets('baris tabel terpotong tetap tampil sebagai tabel', (
    tester,
  ) async {
    await tester.pumpWidget(_host('|a|b|\n|---|---|\n|1|2'));

    expect(find.byType(Table), findsWidgets);
    expect(find.textContaining('|1|2', findRichText: true), findsNothing);
  });

  testWidgets('tabel lebar tidak meluap di layar ponsel sempit', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(
        '| Nama dokumen | Halaman | Tahun | Keterangan |\n'
        '|---|---|---|---|\n'
        '| Buku Panduan Akademik Universitas Malikussaleh | 23 | 2025 | Berlaku |',
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Table), findsWidgets);
  });

  testWidgets('URL tebal dalam kurung tidak menyisakan penanda **', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        '**Portal Akademik Unimal**: platform sistem informasi terintegrasi di '
        '**http://portal.unimal.ac.id/** (juga ditulis '
        '**https://portal.unimal.ac.id**). Dipakai dosen dan mahasiswa.',
      ),
    );
    await tester.pump();

    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(
      find.textContaining('portal.unimal.ac.id', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('URL tebal diikuti tanda baca lain tetap bersih', (tester) async {
    await tester.pumpWidget(
      _host('situs (**https://portal.unimal.ac.id**) resmi.'),
    );
    await tester.pump();

    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(
      find.textContaining('portal.unimal.ac.id', findRichText: true),
      findsWidgets,
    );
  });
}
