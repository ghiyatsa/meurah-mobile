import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import 'app/app_theme.dart';

class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown({
    required this.content,
    required this.onLinkError,
    super.key,
  });

  final String content;
  final VoidCallback onLinkError;

  @override
  Widget build(BuildContext context) {
    final availableWidth = MediaQuery.sizeOf(context).width - 40;
    return MarkdownBody(
      data: _prepareMarkdown(content),
      extensionSet: md.ExtensionSet.gitHubFlavored,
      selectable: true,
      softLineBreak: true,
      imageBuilder: (uri, title, alt) {
        if (!{'http', 'https'}.contains(uri.scheme)) {
          return Text(alt ?? 'Gambar tidak dapat dimuat.');
        }
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: availableWidth, maxHeight: 360),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              uri.toString(),
              fit: BoxFit.contain,
              semanticLabel: alt,
              errorBuilder: (context, error, stackTrace) =>
                  Text(alt ?? 'Gambar tidak dapat dimuat.'),
            ),
          ),
        );
      },
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        a: TextStyle(
          color: context.appColors.accentInk,
          decoration: TextDecoration.underline,
        ),
        p: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 15,
          height: 1.65,
        ),
        h1: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 23,
          fontWeight: FontWeight.w600,
        ),
        h2: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        h3: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        h4: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        h5: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        h6: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        code: TextStyle(
          color: context.appColors.ink,
          backgroundColor: context.appColors.surfaceTwo,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
        blockquote: TextStyle(
          color: context.appColors.inkSoft,
          fontFamily: 'GoogleSans',
          height: 1.55,
        ),
        blockquotePadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        blockquoteDecoration: BoxDecoration(
          color: context.appColors.surfaceSoft,
          border: Border.all(color: context.appColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
          color: context.appColors.surfaceTwo,
          border: Border.all(color: context.appColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        listIndent: 20,
        listBullet: TextStyle(
          color: context.appColors.inkSoft,
          fontFamily: 'GoogleSans',
          fontSize: 15,
        ),
        listBulletPadding: const EdgeInsets.only(right: 4),
        checkbox: TextStyle(color: context.appColors.accent, fontSize: 17),
        tableHead: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        tableBody: TextStyle(
          color: context.appColors.ink,
          fontFamily: 'GoogleSans',
          fontSize: 14,
          height: 1.45,
        ),
        tableHeadAlign: TextAlign.left,
        // Lebar kolom mengikuti ruang yang ada: tabel lebar tidak melewati
        // tepi layar ponsel (FixedColumnWidth bisa meluap di 3+ kolom).
        tableColumnWidth: const FlexColumnWidth(),
        tablePadding: const EdgeInsets.symmetric(vertical: 6),
        // Border tabel mengikuti gaya kartu aplikasi: sudut membulat
        // 12 (builder memotong tabel ke radius border ini), hanya
        // garis horizontal rambut antar baris — tanpa garis vertikal
        // antar kolom yang terkesan spreadsheet berat.
        tableBorder: TableBorder(
          top: BorderSide(color: context.appColors.line, width: 0.7),
          bottom: BorderSide(color: context.appColors.line, width: 0.7),
          left: BorderSide(color: context.appColors.line, width: 0.7),
          right: BorderSide(color: context.appColors.line, width: 0.7),
          horizontalInside: BorderSide(
            color: context.appColors.line,
            width: 0.7,
          ),
          verticalInside: BorderSide.none,
          borderRadius: BorderRadius.circular(12),
        ),
        tableHeadCellsPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 9,
        ),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        tableHeadCellsDecoration: BoxDecoration(
          color: context.appColors.surfaceTwo,
        ),
        tableCellsDecoration: BoxDecoration(
          color: context.appColors.surfaceSoft,
        ),
        tableVerticalAlignment: TableCellVerticalAlignment.top,
        horizontalRuleDecoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: context.appColors.line, width: 1),
          ),
        ),
      ),
      onTapLink: (text, href, title) async {
        if (href == null) return;
        final parsed = Uri.tryParse(href);
        if (parsed == null) return;
        final uri = parsed.hasScheme
            ? parsed
            : Uri.parse('https://meurah.ghiyatsa.web.id').resolveUri(parsed);
        if (!{'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) return;
        try {
          if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            onLinkError();
          }
        } catch (_) {
          onLinkError();
        }
      },
    );
  }
}

String _prepareMarkdown(String content) {
  // Buang sisa sitasi lama seperti "[Buku, hlm. 23]".
  final text = content.replaceAll(RegExp(r'\s*\[[^\]]+,\s*hlm\.\s*\d+\]'), '');
  // Samakan butir Unicode dan nomor "1)" ke penanda Markdown standar.
  final bullets = text.replaceAllMapped(
    RegExp(r'^(\s*)[•‣◦▪▫∙·]\s*', multiLine: true),
    (match) => '${match[1]}- ',
  );
  final numbered = bullets.replaceAllMapped(
    RegExp(r'^(\s*)(\d+)\)\s+', multiLine: true),
    (match) => '${match[1]}${match[2]}. ',
  );
  // Autolink GFM menelan "**" penutup pada URL tebal yang diikuti ")",
  // sehingga penanda tampil mentah — dan bentuk link tebal eksplisit
  // pun gagal terurai. Lepas penanda tebal khusus URL: autolink tetap
  // menampilkannya sebagai tautan bersih di semua konteks tanda baca.
  final boldUrls = numbered.replaceAllMapped(
    RegExp(r'\*\*((?:https?://|www\.)[^\s*]+?)\*\*'),
    (match) => match[1]!,
  );
  final lastRow = boldUrls.trimRight().split('\n').last.trimLeft();
  return lastRow.startsWith('|') && !lastRow.endsWith('|')
      ? '${boldUrls.trimRight()} |'
      : boldUrls;
}
