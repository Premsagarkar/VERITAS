import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class AdaptiveMarkdownView extends StatelessWidget {
  final String markdown;

  const AdaptiveMarkdownView({
    super.key,
    required this.markdown,
  });

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];

      // 1. Fenced Code Block
      if (line.trimLeft().startsWith('```')) {
        final lang = line.trimLeft().substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        i++; // skip closing ```
        widgets.add(_CodeBlockWidget(
          language: lang.isEmpty ? 'code' : lang,
          code: codeLines.join('\n'),
        ));
        widgets.add(const SizedBox(height: 10));
        continue;
      }

      // 2. Markdown Table
      if (line.trim().startsWith('|') &&
          i + 1 < lines.length &&
          lines[i + 1].trim().contains('---')) {
        final tableLines = <String>[line];
        i += 2; // skip separator row
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          tableLines.add(lines[i]);
          i++;
        }
        widgets.add(_MarkdownTableWidget(rows: tableLines));
        widgets.add(const SizedBox(height: 10));
        continue;
      }

      // 3. Headings
      if (line.startsWith('### ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(
            line.substring(4).trim(),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ));
        i++;
        continue;
      }
      if (line.startsWith('## ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            line.substring(3).trim(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ));
        i++;
        continue;
      }
      if (line.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(
            line.substring(2).trim(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ));
        i++;
        continue;
      }

      // 4. Bullet / Numbered list item
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: TextStyle(fontWeight: FontWeight.w800)),
              Expanded(child: _buildRichLine(context, trimmed.substring(2))),
            ],
          ),
        ));
        i++;
        continue;
      }

      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 6));
        i++;
        continue;
      }

      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _buildRichLine(context, line),
      ));
      i++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget _buildRichLine(BuildContext context, String text) {
    final baseStyle = DefaultTextStyle.of(context).style.copyWith(
          fontSize: 14,
          height: 1.45,
        );
    final spans = <InlineSpan>[];
    final tokenRe = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\[[^\]]+\]\(https?://[^\)]+\))');
    int lastEnd = 0;

    for (final m in tokenRe.allMatches(text)) {
      if (m.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, m.start)));
      }
      final tok = m.group(0)!;
      if (tok.startsWith('**') && tok.endsWith('**')) {
        spans.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ));
      } else if (tok.startsWith('`') && tok.endsWith('`')) {
        spans.add(TextSpan(
          text: tok.substring(1, tok.length - 1),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            backgroundColor: Color(0x2264748B),
          ),
        ));
      } else if (tok.startsWith('[')) {
        final closeIdx = tok.indexOf('](');
        final label = tok.substring(1, closeIdx);
        final url = tok.substring(closeIdx + 2, tok.length - 1);
        spans.add(TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xFF2563EB),
            decoration: TextDecoration.underline,
            fontWeight: FontWeight.w600,
          ),
          recognizer: TapGestureRecognizer()..onTap = () => _openUrl(url),
        ));
      }
      lastEnd = m.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return RichText(text: TextSpan(style: baseStyle, children: spans));
  }
}

class _CodeBlockWidget extends StatelessWidget {
  final String language;
  final String code;

  const _CodeBlockWidget({required this.language, required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  language.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Code copied to clipboard'), duration: Duration(seconds: 1)),
                    );
                  },
                  child: const Row(
                    children: [
                      Icon(Icons.copy_rounded, size: 13, color: Color(0xFF94A3B8)),
                      SizedBox(width: 4),
                      Text('Copy', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF1E293B)),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Text(
              code,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                color: Color(0xFFE2E8F0),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkdownTableWidget extends StatelessWidget {
  final List<String> rows;

  const _MarkdownTableWidget({required this.rows});

  List<String> _splitRow(String r) {
    final parts = r.trim().split('|');
    if (parts.isNotEmpty && parts.first.trim().isEmpty) parts.removeAt(0);
    if (parts.isNotEmpty && parts.last.trim().isEmpty) parts.removeLast();
    return parts.map((e) => e.trim()).toList();
  }

  @override
  Widget build(BuildContext context) {
    final parsed = rows.map(_splitRow).where((r) => r.isNotEmpty).toList();
    if (parsed.isEmpty) return const SizedBox.shrink();
    final colCount = parsed.first.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          borderRadius: BorderRadius.circular(8),
        ),
        children: [
          for (int r = 0; r < parsed.length; r++)
            TableRow(
              decoration: r == 0
                  ? BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    )
                  : null,
              children: [
                for (int c = 0; c < colCount; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Text(
                      c < parsed[r].length ? parsed[r][c] : '',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: r == 0 ? FontWeight.w800 : FontWeight.normal,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
