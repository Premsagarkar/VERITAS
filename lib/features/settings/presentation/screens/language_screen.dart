import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/widgets/pending_changes_bar.dart';
import 'package:veritas/l10n/app_localizations.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class LanguageItem {
  final String code;
  final String name;
  final String nativeName;
  final String greeting;
  final String welcomeSubtitle;

  const LanguageItem({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.greeting,
    required this.welcomeSubtitle,
  });
}

class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // ONLY list languages with REAL translations
  static const List<LanguageItem> _availableLanguages = [
    LanguageItem(
      code: 'en',
      name: 'English',
      nativeName: 'English (US)',
      greeting: 'Hello',
      welcomeSubtitle: 'Evidence-backed response verification',
    ),
    LanguageItem(
      code: 'hi',
      name: 'Hindi',
      nativeName: '\u0939\u093f\u0928\u094d\u0926\u0940',
      greeting: '\u0928\u092e\u0938\u094d\u0924\u0947',
      welcomeSubtitle: '\u092a\u094d\u0930\u092e\u093e\u0923-\u0906\u0927\u093e\u0930\u093f\u0924 \u0909\u0924\u094d\u0924\u0930 \u0938\u0924\u094d\u092f\u093e\u092a\u0928',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draftState = ref.watch(settingsDraftProvider);
    final selectedCode = draftState.draft.languageCode;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    final currentLang = _availableLanguages.firstWhere(
      (l) => l.code == selectedCode,
      orElse: () => _availableLanguages.first,
    );

    final filteredLanguages = _availableLanguages.where((lang) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return lang.name.toLowerCase().contains(q) ||
          lang.nativeName.toLowerCase().contains(q) ||
          lang.code.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.language),
      ),
      bottomNavigationBar: const PendingChangesBar(),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // 1. BIG PREVIEW GREETING CARD WITH CROSSFADE
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'LOCALIZED GREETING PREVIEW',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: const EdgeInsets.all(24),
                borderRadius: AppTokens.radius20,
                enableTilt: false,
                child: Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.language_rounded, color: colors.primary, size: 28),
                      ),
                      const SizedBox(height: 16),
                      // Big greeting cross-fade ("Hello" -> "नमस्ते")
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(scale: animation, child: child),
                          );
                        },
                        child: Text(
                          currentLang.greeting,
                          key: ValueKey<String>(currentLang.greeting),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        child: Text(
                          currentLang.welcomeSubtitle,
                          key: ValueKey<String>(currentLang.welcomeSubtitle),
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 2. SEARCH INPUT
              TextField(
                key: const Key('language_search_input'),
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'Search language or script...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),

              // 3. AVAILABLE LANGUAGES LIST
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'TRANSLATED LANGUAGES (${filteredLanguages.length})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredLanguages.length,
                  separatorBuilder: (ctx, i) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = filteredLanguages[index];
                    final isSelected = item.code == selectedCode;

                    return ListTile(
                      key: Key('language_row_${item.code}'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colors.primary.withValues(alpha: 0.15)
                              : (isDark ? const Color(0xFF232338) : const Color(0xFFEFEFF7)),
                          borderRadius: BorderRadius.circular(AppTokens.radius10),
                        ),
                        child: Center(
                          child: Text(
                            item.code.toUpperCase(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? colors.primary : null,
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        item.name,
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: Text(
                        item.nativeName,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                        ),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_circle_rounded, color: colors.primary, size: 22)
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(settingsDraftProvider.notifier).updateDraftLanguage(item.code);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ],
      ),
    );
  }
}
