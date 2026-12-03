import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_colors.dart';

class AdminUpdateCheckerService {
  AdminUpdateCheckerService._();

  static bool _isDialogShowing = false;

  /// Sanitizes version string:
  /// 1. Trims whitespace
  /// 2. Drops any `+buildNumber` suffix (e.g. "1.0.0+2" -> "1.0.0")
  /// 3. Strips any leading 'v' or 'V' (e.g. "v1.0.0" -> "1.0.0")
  @visibleForTesting
  static String sanitizeVersion(String rawVersion) {
    if (rawVersion.isEmpty) return '0.0.0';
    var cleaned = rawVersion.trim();
    // Drop +buildNumber suffix
    cleaned = cleaned.split('+').first.trim();
    // Strip leading 'v' or 'V'
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1).trim();
    }
    return cleaned;
  }

  /// Parses sanitized version string into an integer list padded to at least 3 parts (major.minor.patch).
  /// E.g. "1.0" -> [1, 0, 0], "1.0.1" -> [1, 0, 1]
  @visibleForTesting
  static List<int> parseVersionParts(String rawVersion) {
    final cleaned = sanitizeVersion(rawVersion);
    final parts = cleaned
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();

    while (parts.length < 3) {
      parts.add(0);
    }
    return parts;
  }

  /// Compares [remoteVersion] with [localVersion] semantically.
  /// Returns `true` ONLY if [remoteVersion] is strictly greater than [localVersion].
  /// Returns `false` if equal or if local is greater.
  @visibleForTesting
  static bool isVersionGreater(String remoteVersion, String localVersion) {
    try {
      final remoteParts = parseVersionParts(remoteVersion);
      final localParts = parseVersionParts(localVersion);

      final maxLength = remoteParts.length > localParts.length
          ? remoteParts.length
          : localParts.length;

      for (int i = 0; i < maxLength; i++) {
        final r = i < remoteParts.length ? remoteParts[i] : 0;
        final l = i < localParts.length ? localParts[i] : 0;

        if (r > l) return true;
        if (r < l) return false;
      }

      // If all components match identically, remote == local -> NO UPDATE NEEDED
      return false;
    } catch (e) {
      debugPrint('[AdminUpdateChecker] Error comparing versions ($remoteVersion vs $localVersion): $e');
      return false;
    }
  }

  /// Checks Firestore `farm_settings` document for latest admin release config.
  /// Prompts a corporate update dialog if a newer version is required or available.
  static Future<void> checkForUpdate(BuildContext context) async {
    if (_isDialogShowing) return;

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionRaw = packageInfo.version;
      final currentVersionClean = sanitizeVersion(currentVersionRaw);

      final firestore = FirebaseFirestore.instance;

      // Check app_config first, fallback to main_settings
      DocumentSnapshot<Map<String, dynamic>> doc =
          await firestore.collection('farm_settings').doc('app_config').get();

      if (!doc.exists ||
          doc.data() == null ||
          (doc.data()!['latestAdminVersion'] == null && doc.data()!['latestVersion'] == null)) {
        doc = await firestore.collection('farm_settings').doc('main_settings').get();
      }

      if (!doc.exists || doc.data() == null) {
        debugPrint('[AdminUpdateChecker] No farm_settings config document found.');
        return;
      }

      final data = doc.data()!;
      final latestVersionRaw = (data['latestAdminVersion'] ??
              data['latestVersion'] ??
              data['latestCustomerVersion'] ??
              '')
          .toString()
          .trim();
      final latestVersionClean = sanitizeVersion(latestVersionRaw);

      final updateUrl = (data['adminUpdateUrl'] ?? data['updateUrl'] ?? '').toString().trim();
      final forceUpdate = data['forceAdminUpdate'] == true || data['forceUpdate'] == true;
      final releaseNotes = (data['adminUpdateNotes'] ?? data['releaseNotes'] ?? '').toString();

      if (latestVersionClean.isEmpty || updateUrl.isEmpty) {
        return;
      }

      final updateNeeded = isVersionGreater(latestVersionRaw, currentVersionRaw);
      debugPrint('[AdminUpdateChecker] Current: "$currentVersionClean" (raw: "$currentVersionRaw"), '
          'Latest: "$latestVersionClean" (raw: "$latestVersionRaw") -> Update needed: $updateNeeded');

      if (!updateNeeded) {
        debugPrint('[AdminUpdateChecker] App is up to date ($currentVersionClean >= $latestVersionClean).');
        return;
      }

      if (!context.mounted) return;

      _isDialogShowing = true;

      await showDialog<void>(
        context: context,
        barrierDismissible: !forceUpdate,
        builder: (dialogCtx) {
          final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
          final cardBg = isDark ? const Color(0xFF0B1B3D) : const Color(0xFF16264C);

          return PopScope(
            canPop: !forceUpdate,
            child: AlertDialog(
              backgroundColor: cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: AppColors.darkPrimaryGold.withOpacity(0.5),
                  width: 1.5,
                ),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.darkPrimaryGold.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      color: AppColors.darkPrimaryGold,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      forceUpdate ? 'Mandatory Update' : 'New Update Available',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      forceUpdate
                          ? 'A critical update is required to continue using the Wimalasooriya Admin system.'
                          : 'A new version of the Wimalasooriya Admin application is available for download.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Debug visibility subtitle
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        'Installed: v$currentVersionClean  →  Available: v$latestVersionClean',
                        style: const TextStyle(
                          color: AppColors.darkPrimaryGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Current Version',
                                style: TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'v$currentVersionClean',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: AppColors.darkPrimaryGold,
                            size: 18,
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Latest Version',
                                style: TextStyle(color: AppColors.darkPrimaryGold, fontSize: 11),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'v$latestVersionClean',
                                style: const TextStyle(
                                  color: AppColors.darkPrimaryGold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (releaseNotes.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        "What's New:",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          releaseNotes.trim(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!forceUpdate)
                      TextButton(
                        onPressed: () {
                          Navigator.of(dialogCtx).pop();
                        },
                        child: const Text(
                          'Later',
                          style: TextStyle(color: Colors.white60),
                        ),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkPrimaryGold,
                        foregroundColor: const Color(0xFF0B1B3D),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text(
                        'Update Now',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      onPressed: () async {
                        try {
                          final uri = Uri.parse(updateUrl);
                          final launched = await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!launched) {
                            debugPrint('[AdminUpdateChecker] Could not launch $updateUrl');
                          }
                        } catch (e) {
                          debugPrint('[AdminUpdateChecker] Error launching update URL: $e');
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    } catch (e) {
      debugPrint('[AdminUpdateChecker] Error checking for updates: $e');
    } finally {
      _isDialogShowing = false;
    }
  }
}
