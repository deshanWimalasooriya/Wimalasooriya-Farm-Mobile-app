import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../constants/app_assets.dart';
import '../theme/app_colors.dart';
import '../../providers/farm_providers.dart';
import '../../screens/activity_log_screen.dart';
import '../../screens/support_chat_screen.dart';
import '../../screens/user_profile_screen.dart';
import '../../screens/admin_panel_screen.dart';

class CustomNavigationDrawer extends ConsumerWidget {
  final VoidCallback? onOpenTeamLabor;
  final VoidCallback? onOpenShops;
  final VoidCallback? onOpenBulkOrders;
  final VoidCallback? onOpenFleet;
  final VoidCallback? onOpenShareholders;
  final VoidCallback? onLogout;

  const CustomNavigationDrawer({
    super.key,
    this.onOpenTeamLabor,
    this.onOpenShops,
    this.onOpenBulkOrders,
    this.onOpenFleet,
    this.onOpenShareholders,
    this.onLogout,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserStreamProvider);
    final unreadSupportCount = ref.watch(supportUnreadCountProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final userName = (userAsync.value?.name.isNotEmpty == true)
        ? userAsync.value!.name
        : (FirebaseAuth.instance.currentUser?.displayName ?? 'Farm Staff');
    final userRole = (userAsync.value?.role.isNotEmpty == true)
        ? userAsync.value!.role
        : 'Operations';
    final isAdmin = userRole.toLowerCase().contains('admin');

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF0B1B3D) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Manager Profile Section (Clean, Compact Header)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MANAGER PROFILE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.darkPrimaryGold, width: 2),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            AppAssets.logo,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.darkPrimaryGold, width: 1),
                                color: const Color(0x1FD4AF37),
                              ),
                              child: Text(
                                userRole,
                                style: const TextStyle(
                                  color: AppColors.darkPrimaryGold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const Divider(color: Color(0x22FFFFFF), height: 1),

            // Navigation Links
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _DrawerTile(
                    icon: Icons.home_rounded,
                    label: 'Home Overview',
                    onTap: () {
                      Navigator.pop(context);
                      ref.read(activeNavTabProvider.notifier).state = 2;
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.grid_view_rounded,
                    label: 'Analytics Dashboard',
                    onTap: () {
                      Navigator.pop(context);
                      ref.read(activeNavTabProvider.notifier).state = 0;
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.egg_outlined,
                    label: 'Flock & Egg Yields',
                    onTap: () {
                      Navigator.pop(context);
                      ref.read(activeNavTabProvider.notifier).state = 1;
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.monetization_on_outlined,
                    label: 'Finance & Sales',
                    onTap: () {
                      Navigator.pop(context);
                      ref.read(activeNavTabProvider.notifier).state = 3;
                    },
                  ),
                  const Divider(color: Color(0x18FFFFFF), height: 12),
                  _DrawerTile(
                    icon: Icons.badge_outlined,
                    label: 'User Profile Details',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const UserProfileScreen()),
                      );
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'Admin Panel',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
                      );
                    },
                  ),
                  if (isAdmin)
                    _DrawerTile(
                      icon: Icons.pie_chart_outline_rounded,
                      label: 'Shareholders & Equity',
                      onTap: () {
                        Navigator.pop(context);
                        if (onOpenShareholders != null) onOpenShareholders!();
                      },
                    ),
                  _DrawerTile(
                    icon: Icons.groups_outlined,
                    label: 'Team & Labor',
                    onTap: () {
                      Navigator.pop(context);
                      if (onOpenTeamLabor != null) onOpenTeamLabor!();
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.storefront_rounded,
                    label: 'Shops',
                    onTap: () {
                      Navigator.pop(context);
                      if (onOpenShops != null) onOpenShops!();
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.shopping_cart_outlined,
                    label: 'Bulk Orders (B2B)',
                    onTap: () {
                      Navigator.pop(context);
                      if (onOpenBulkOrders != null) onOpenBulkOrders!();
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.local_shipping_outlined,
                    label: 'Fleet & Logistics',
                    onTap: () {
                      Navigator.pop(context);
                      if (onOpenFleet != null) onOpenFleet!();
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Support Chat',
                    trailing: unreadSupportCount > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$unreadSupportCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SupportChatInboxScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.fact_check_outlined,
                    label: 'Activity Logs',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ActivityLogScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.info_outline_rounded,
                    label: 'About & Info',
                    onTap: () async {
                      Navigator.pop(context);
                      final packageInfo = await PackageInfo.fromPlatform();
                      if (!context.mounted) return;
                      showAboutDialog(
                        context: context,
                        applicationName: 'Wimalasooriya Farms ERP',
                        applicationVersion: 'v${packageInfo.version} (Build ${packageInfo.buildNumber})',
                        applicationLegalese: '© 2026 Wimalasooriya Farms — Sri Lanka',
                      );
                    },
                  ),
                ],
              ),
            ),

            // Installed App Version Debug Info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              child: FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snapshot) {
                  final version = snapshot.data?.version ?? '...';
                  final build = snapshot.data?.buildNumber ?? '';
                  final buildText = build.isNotEmpty ? ' (Build $build)' : '';
                  return Text(
                    'Installed: v$version$buildText',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : AppColors.lightTextSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  );
                },
              ),
            ),

            // Logout Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: InkWell(
                onTap: () {
                  Navigator.pop(context);
                  if (onLogout != null) onLogout!();
                },
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 26),
                      SizedBox(width: 14),
                      Text(
                        'LOG OUT',
                        style: TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  final VoidCallback onTap;

  const _DrawerTile({
    required this.icon,
    required this.label,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.darkPrimaryGold, size: 24),
      title: Text(
        label,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
    );
  }
}
