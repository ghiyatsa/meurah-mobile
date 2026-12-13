import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

const _accent = Color(0xFF2563EB);
const _ink = Color(0xFF111827);
const _inkSoft = Color(0xFF4B5563);
const _line = Color(0xFFE5E7EB);
const _surfaceTwo = Color(0xFFF4F4F5);
const _surfaceSoft = Color(0xFFF9FAFB);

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
        a: const TextStyle(
          color: _accent,
          decoration: TextDecoration.underline,
        ),
        p: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 15,
          height: 1.65,
        ),
        h1: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 23,
          fontWeight: FontWeight.w600,
        ),
        h2: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        h3: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        h4: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        h5: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        h6: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        code: const TextStyle(
          color: _ink,
          backgroundColor: _surfaceTwo,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
        blockquote: const TextStyle(
          color: _inkSoft,
          fontFamily: 'GoogleSans',
          height: 1.55,
        ),
        blockquotePadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        blockquoteDecoration: BoxDecoration(
          color: _surfaceSoft,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(10),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
          color: _surfaceTwo,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(10),
        ),
        listIndent: 20,
        listBullet: const TextStyle(
          color: _inkSoft,
          fontFamily: 'GoogleSans',
          fontSize: 15,
        ),
        listBulletPadding: const EdgeInsets.only(right: 4),
        checkbox: const TextStyle(color: _accent, fontSize: 17),
        tableHead: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        tableBody: const TextStyle(
          color: _ink,
          fontFamily: 'GoogleSans',
          fontSize: 14,
          height: 1.45,
        ),
        tableHeadAlign: TextAlign.left,
        tableColumnWidth: const FixedColumnWidth(180),
        tablePadding: const EdgeInsets.symmetric(vertical: 6),
        tableBorder: TableBorder.all(color: _line, width: 0.7),
        tableHeadCellsPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 9,
        ),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 8,
        ),
        tableHeadCellsDecoration: const BoxDecoration(color: _surfaceTwo),
        tableCellsDecoration: const BoxDecoration(color: _surfaceSoft),
        tableVerticalAlignment: TableCellVerticalAlignment.top,
        horizontalRuleDecoration: const BoxDecoration(
          border: Border(top: BorderSide(color: _line, width: 1)),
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
  final lastRow = numbered.trimRight().split('\n').last.trimLeft();
  return lastRow.startsWith('|') && !lastRow.endsWith('|')
      ? '${numbered.trimRight()} |'
      : numbered;
}
