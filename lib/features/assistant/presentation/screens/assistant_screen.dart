import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/features/assistant/data/assistant_repository.dart';
import 'package:veritas/shared/widgets/adaptive_markdown_view.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';

class _ChatEntry {
  final bool isUser;
  final String text;
  final AssistantChatResult? response;

  const _ChatEntry({
    required this.isUser,
    required this.text,
    this.response,
  });
}

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatEntry> _messages = [];

  String? _conversationId;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(String text, {String mode = 'auto'}) async {
    final clean = text.trim();
    if (clean.isEmpty || _isLoading) return;

    setState(() {
      _messages.add(_ChatEntry(isUser: true, text: clean));
      _inputController.clear();
      _isLoading = true;
      _errorMessage = null;
    });
    _scrollToBottom();

    try {
      final repo = ref.read(assistantRepositoryProvider);
      final res = await repo.sendMessage(
        message: clean,
        conversationId: _conversationId,
        mode: mode,
      );
      setState(() {
        _conversationId = res.conversationId;
        _messages.add(_ChatEntry(isUser: false, text: res.answer, response: res));
      });
      _scrollToBottom();
    } on AppException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Assistant request failed: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('VERITAS AI Assistant'),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              key: const Key('assistant_new_chat_button'),
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'New Conversation',
              onPressed: _isLoading
                  ? null
                  : () {
                      setState(() {
                        _messages.clear();
                        _conversationId = null;
                        _errorMessage = null;
                      });
                    },
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const OfflineBannerWidget(),
            if (_errorMessage != null)
              Container(
                key: const Key('assistant_error_banner'),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _messages.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: _messages.length + (_isLoading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _messages.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                SizedBox(width: 10),
                                Text('Thinking & checking evidence...', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          );
                        }
                        final entry = _messages[index];
                        return entry.isUser
                            ? _buildUserBubble(entry.text)
                            : _buildAssistantCard(entry, isDark);
                      },
                    ),
            ),
            _buildInputBar(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    const samples = [
      'I need a diet plan for gym workout',
      'Explain Java OOP with examples',
      'How can I prepare for Google interviews?',
      'Does protein help muscle growth?',
      'Verify: Jupiter is the largest planet in our solar system',
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ask anything or verify any claim',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'VERITAS adapts to your intent — structured diet plans, code tutorials, interview roadmaps, or evidence-backed fact checks.',
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in samples)
                ActionChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _sendMessage(s),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUserBubble(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, left: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF4F46E5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35),
        ),
      ),
    );
  }

  Widget _buildAssistantCard(_ChatEntry entry, bool isDark) {
    final res = entry.response;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (res != null)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  label: Text(
                    '${res.intent} • ${res.responseFormat}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                if (res.verification != null)
                  Chip(
                    backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.14),
                    label: Text(
                      'Verdict: ${res.verification!['verdict']}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF047857),
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          if (res?.safetyNotice != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                res!.safetyNotice!,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFB45309)),
              ),
            ),
          ],
          const SizedBox(height: 10),
          AdaptiveMarkdownView(markdown: entry.text),
          if (res != null && res.citations.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'EVIDENCE & SOURCES',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8),
            ),
            const SizedBox(height: 6),
            for (final cit in res.citations.take(4))
              InkWell(
                onTap: () => _openUrl(cit.url),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                      if (cit.quote != null && cit.quote!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '"${cit.quote}"',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
          if (res != null && res.followUpQuestions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final fq in res.followUpQuestions)
                  ActionChip(
                    label: Text(fq, style: const TextStyle(fontSize: 11.5)),
                    onPressed: _isLoading
                        ? null
                        : () {
                            final mode = fq.toLowerCase().contains('simpler')
                                ? 'explain_simpler'
                                : (fq.toLowerCase().contains('more detail') ? 'more_detail' : 'auto');
                            _sendMessage(fq, mode: mode);
                          },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        border: Border(
          top: BorderSide(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('assistant_input_field'),
              controller: _inputController,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (val) => _sendMessage(val),
              decoration: const InputDecoration(
                hintText: 'Ask anything, or verify a claim...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('assistant_send_button'),
            onPressed: _isLoading ? null : () => _sendMessage(_inputController.text),
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
