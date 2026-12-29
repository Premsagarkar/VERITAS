import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/presentation/providers/profile_provider.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';
import 'package:veritas/shared/widgets/animated_counter.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/confirm_dialog.dart';
import 'package:veritas/shared/widgets/gradient_avatar.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const ProfileScreen({super.key, this.isEmbedded = false});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _showEditNameDialog(String currentName, UserProfile currentProfile) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => _EditNameDialog(currentName: currentName),
    );

    if (updated != null && mounted) {
      final repo = ref.read(authRepositoryProvider);
      await repo.updateDisplayName(updated);
      final updatedProfile = currentProfile.copyWith(name: updated);
      await repo.updateUserProfile(updatedProfile);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Name updated successfully'),
            backgroundColor: AppTokens.verdictGreen,
          ),
        );
      }
    }
  }

  Future<void> _updateNotifications(UserProfile currentProfile, NotificationSettings settings) async {
    final repo = ref.read(authRepositoryProvider);
    final updatedProfile = currentProfile.copyWith(notificationSettings: settings);
    await repo.updateUserProfile(updatedProfile);
  }

  Future<void> _showSignOutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => const ConfirmDialog(
        title: 'Sign Out',
        message: 'Are you sure you want to sign out of VERITAS?',
        confirmText: 'Sign Out',
        cancelText: 'Cancel',
        isDestructive: true,
        confirmKey: Key('profile_confirm_sign_out'),
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(authNotifierProvider.notifier).signOut();
      if (mounted) {
        context.go(RoutePaths.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verdictColors = context.verdictColors;
    final authUser = ref.watch(currentUserProvider);
    final profileAsync = ref.watch(userProfileProvider);

    final profile = profileAsync.value ??
        UserProfile(
          userId: authUser?.id ?? '',
          name: authUser?.displayName ?? 'Veritas User',
          email: authUser?.email ?? '',
          createdAt: DateTime.now().toIso8601String(),
          lastLogin: DateTime.now().toIso8601String(),
        );

    final stats = profile.stats;
    final totalClaims = stats.supportedCount + stats.contradictedCount + stats.unsupportedCount;
    final supportedPercentage = totalClaims > 0 ? ((stats.supportedCount / totalClaims) * 100).round() : 0;

    final content = Stack(
      children: [
        const Positioned.fill(child: AppBackground()),
        ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          children: [
            if (widget.isEmbedded)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 8, 4, 16),
                child: Text(
                  'Account Profile',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),

            // 1. Profile Header Card: Gradient avatar with ring, name, email, verified badge
            Container(
              padding: const EdgeInsets.all(AppTokens.space20),
              decoration: BoxDecoration(
                color: isDark ? AppTokens.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(AppTokens.radius24),
                border: Border.all(
                  color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                ),
                boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
              ),
              child: Row(
                children: [
                  // Gradient avatar with outer ring
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: isDark ? AppTokens.primaryGradient : AppTokens.primaryGradient,
                      boxShadow: isDark ? AppTokens.indigoGlowShadow : null,
                    ),
                    child: GradientAvatar(
                      name: profile.name.isNotEmpty ? profile.name : profile.email,
                      size: 60,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                profile.name.isNotEmpty ? profile.name : 'Veritas User',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              key: const Key('profile_edit_name_button'),
                              icon: Icon(
                                Icons.edit_rounded,
                                size: 17,
                                color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                              ),
                              onPressed: () => _showEditNameDialog(profile.name, profile),
                              tooltip: 'Edit name',
                              padding: const EdgeInsets.only(left: 4),
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          profile.email,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        // Status badge (Neutral display)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark ? AppTokens.darkSurfaceElevated : AppTokens.softLavender,
                            borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                            border: Border.all(
                              color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 13,
                                color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'ACTIVE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Stats Row of 3 REAL values (Verifications, Claims checked, Supported %)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: isDark ? AppTokens.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(AppTokens.radius18),
                border: Border.all(
                  color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                ),
                boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem(
                    label: 'Verifications',
                    value: stats.totalVerifications,
                    isDark: isDark,
                  ),
                  _buildStatDivider(isDark),
                  _buildStatItem(
                    label: 'Claims checked',
                    value: totalClaims,
                    isDark: isDark,
                  ),
                  _buildStatDivider(isDark),
                  _buildStatItem(
                    label: 'Supported %',
                    value: supportedPercentage,
                    suffix: '%',
                    valueColor: verdictColors.supported,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Grouped rows: Settings, Security, Notifications, Privacy, Sign out
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'ACCOUNT & PREFERENCES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AppTokens.textMutedLight,
                ),
              ),
            ),

            Container(
              decoration: BoxDecoration(
                boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
              ),
              child: Material(
                color: isDark ? AppTokens.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(AppTokens.radius18),
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTokens.radius18),
                    border: Border.all(
                      color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                    ),
                  ),
                  child: Column(
                children: [
                  // Row 1: Settings
                  ListTile(
                    key: const Key('profile_settings_tile'),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.settings_outlined, size: 20, color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo),
                    ),
                    title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: const Text('Theme, default model, and preferences', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => context.go(RoutePaths.settings),
                  ),
                  const Divider(height: 1, indent: 56),

                  // Row 2: Security
                  ListTile(
                    key: const Key('profile_change_password_tile'),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.shield_outlined, size: 20, color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo),
                    ),
                    title: const Text('Security', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: const Text('Change password and manage sessions', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => context.push(RoutePaths.changePassword),
                  ),
                  const Divider(height: 1, indent: 56),

                  // Row 3: Notifications
                  ExpansionTile(
                    initiallyExpanded: true,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.notifications_none_rounded, size: 20, color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo),
                    ),
                    title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: const Text('Email, push alerts, and verification alerts', style: TextStyle(fontSize: 12)),
                    children: [
                      SwitchListTile(
                        key: const Key('notification_email_switch'),
                        activeThumbColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                        title: const Text('Email Notifications', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        subtitle: const Text('Receive verification summaries', style: TextStyle(fontSize: 11)),
                        value: profile.notificationSettings.email,
                        onChanged: (val) {
                          _updateNotifications(profile, profile.notificationSettings.copyWith(email: val));
                        },
                      ),
                      SwitchListTile(
                        key: const Key('notification_push_switch'),
                        activeThumbColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                        title: const Text('Push Notifications', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        subtitle: const Text('Real-time alerts for job updates', style: TextStyle(fontSize: 11)),
                        value: profile.notificationSettings.push,
                        onChanged: (val) {
                          _updateNotifications(profile, profile.notificationSettings.copyWith(push: val));
                        },
                      ),
                      SwitchListTile(
                        key: const Key('notification_job_switch'),
                        activeThumbColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                        title: const Text('Verification Job Alerts', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        subtitle: const Text('Alert when evidence check completes', style: TextStyle(fontSize: 11)),
                        value: profile.notificationSettings.jobCompleted,
                        onChanged: (val) {
                          _updateNotifications(profile, profile.notificationSettings.copyWith(jobCompleted: val));
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 1, indent: 56),

                  // Row 4: Privacy
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.privacy_tip_outlined, size: 20, color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo),
                    ),
                    title: const Text('Privacy & Data', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: const Text('Data export and retention controls', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('All verification data is encrypted at rest.')),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 56),

                  // Row 5: Sign out
                  ListTile(
                    key: const Key('profile_sign_out_button'),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTokens.verdictRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.logout_rounded, size: 20, color: AppTokens.verdictRed),
                    ),
                    title: const Text(
                      'Sign Out',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppTokens.verdictRed),
                    ),
                    subtitle: const Text('Sign out of your active session', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: AppTokens.verdictRed),
                    onTap: _showSignOutDialog,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 32),
          ],
        ),
      ],
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Profile'),
        actions: [
          IconButton(
            key: const Key('profile_settings_button'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'App Settings',
            onPressed: () => context.go(RoutePaths.settings),
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildStatItem({
    required String label,
    required num value,
    String suffix = '',
    Color? valueColor,
    required bool isDark,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCounter(
          value: value,
          suffix: suffix,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: valueColor ?? (isDark ? Colors.white : const Color(0xFF0F172A)),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider(bool isDark) {
    return Container(
      width: 1,
      height: 32,
      color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  final String currentName;
  const _EditNameDialog({required this.currentName});

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius20)),
      title: const Text('Edit Display Name'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('profile_edit_name_field'),
          controller: _controller,
          decoration: InputDecoration(
            labelText: 'Full Name',
            prefixIcon: const Icon(Icons.person_outline_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radius14)),
          ),
          validator: AuthValidators.validateName,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('profile_edit_name_save'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTokens.brandIndigo,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
          ),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
