import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../models/user_profile.dart';
import '../../state/payment_cards_provider.dart';
import '../../state/session_controller.dart';
import '../../state/theme_mode_provider.dart';
import '../../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.onOpenProfile,
    this.onOpenSavedCards,
    this.onOpenSecurity,
    this.onOpenTerms,
    this.onOpenAbout,
  });

  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenSavedCards;
  final VoidCallback? onOpenSecurity;
  final VoidCallback? onOpenTerms;
  final VoidCallback? onOpenAbout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final user = ref.watch(sessionProvider).value;
    final cardsCount = ref.watch(paymentCardsProvider).value?.length ?? 0;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final navyAccent = palette.isDark ? AppColors.primary : AppColors.navy;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsHeader(user: user),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  _SettingsMenuTile(
                    icon: Icons.person_outline_rounded,
                    iconColor: AppColors.primary,
                    title: 'Profile',
                    onTap: onOpenProfile ?? () {},
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  _SettingsMenuTile(
                    icon: Icons.credit_card_outlined,
                    iconColor: AppColors.primary,
                    title: 'Saved Cards',
                    trailing: cardsCount > 0 ? _CountBadge(cardsCount) : null,
                    onTap: onOpenSavedCards ?? () {},
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  _SettingsMenuTile(
                    icon: Icons.verified_user_outlined,
                    iconColor: AppColors.success,
                    title: 'SUCard & Security',
                    trailing: _ActiveBadge(
                      label: user?.sucardStatus ?? 'Active',
                      active: user?.isActive ?? true,
                    ),
                    onTap: onOpenSecurity ?? () {},
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  _SettingsMenuTile(
                    icon: isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    iconColor: navyAccent,
                    title: 'Dark Mode',
                    showChevron: false,
                    trailing: Switch.adaptive(
                      value: isDark,
                      activeTrackColor: AppColors.primary,
                      onChanged: (value) => ref
                          .read(themeModeProvider.notifier)
                          .setDarkMode(value),
                    ),
                    onTap: () => ref.read(themeModeProvider.notifier).toggle(),
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  _SettingsMenuTile(
                    icon: Icons.description_outlined,
                    iconColor: navyAccent,
                    title: 'Terms & Conditions',
                    onTap: onOpenTerms ?? () {},
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  _SettingsMenuTile(
                    icon: Icons.info_outline_rounded,
                    iconColor: navyAccent,
                    title: 'About SUSWallet',
                    onTap: onOpenAbout ?? () {},
                  ),
                  Divider(height: 1, indent: 64, color: palette.divider),
                  const _LogOutTile(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Log Out row; shows a spinner and ignores taps while logging out.
class _LogOutTile extends ConsumerStatefulWidget {
  const _LogOutTile();

  @override
  ConsumerState<_LogOutTile> createState() => _LogOutTileState();
}

class _LogOutTileState extends ConsumerState<_LogOutTile> {
  bool _loggingOut = false;

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Log out of SUSWallet?',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: const Text(
          'You will need your @sabanciuniv.edu email and password to sign back in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(96, 42),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    // The app then shows Login with "Logged out successfully.", and the
    // tabs go back to Home on their own (see shellTabProvider).
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    await ref.read(sessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _loggingOut,
      child: _SettingsMenuTile(
        icon: Icons.logout_rounded,
        iconColor: AppColors.danger,
        title: _loggingOut ? 'Logging out…' : 'Log Out',
        titleColor: AppColors.danger,
        showChevron: false,
        trailing: _loggingOut
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        )
            : null,
        onTap: _confirmLogout,
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.user});

  final UserProfile? user;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      color: context.palette.headerBackground,
      padding: EdgeInsets.fromLTRB(24, top + 20, 24, 28),
      child: Row(
        children: [
          UserAvatar(user: user, size: 68),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.fullName ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user?.email ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Student ID ${user?.studentId ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  const _SettingsMenuTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.titleColor,
    this.trailing,
    this.showChevron = true,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final Color? titleColor;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: titleColor ?? palette.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailing != null) ...[
              trailing!,
              if (showChevron) const SizedBox(width: 8),
            ],
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSubtle,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: context.palette.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active ? palette.successSoft : palette.dangerSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? AppColors.success : AppColors.danger,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}