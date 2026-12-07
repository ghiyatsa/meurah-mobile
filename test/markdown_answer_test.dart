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
}
