import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme/app_colors.dart';
import '../models/farm_models.dart';
import '../providers/farm_providers.dart';
import '../utils/app_snackbar.dart';
import '../utils/phone_call_helper.dart';
import '../widgets/loyalty_badge_guide_sheet.dart';
import '../widgets/loyalty_badge_icon.dart';
import '../widgets/map_north_lock_button.dart';

Future<void> _showFulfillClaimDialog({
  required BuildContext context,
  required WidgetRef ref,
  required EggBagClaim claim,
}) async {
  bool deductInventory = true;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: isDark ? AppColors.darkCardSurface : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.card_giftcard_rounded, color: AppColors.darkPrimaryGold),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Fulfill Egg Bag Claim',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Customer: ${claim.customerName.isNotEmpty ? claim.customerName : claim.customerId}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Free Eggs Claimed: ${claim.claimedCount} eggs',
                style: const TextStyle(
                  color: AppColors.darkPrimaryGold,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.darkPrimaryGold,
                value: deductInventory,
                onChanged: (val) {
                  setDlgState(() => deductInventory = val ?? true);
                },
                title: Text(
                  'Also deduct ${claim.claimedCount} eggs from live farm inventory',
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Updates farm_metrics/inventory.totalEggs safely (>= 0)',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'MARK FULFILLED',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    },
  );

  if (confirmed != true) return;

  try {
    await ref.read(databaseServiceProvider).fulfillEggBagClaim(
          claim: claim,
          deductFromInventory: deductInventory,
        );
    if (context.mounted) {
      AppSnackBar.showSuccess(
        context,
        'Fulfilled ${claim.claimedCount} free eggs for ${claim.customerName}.',
      );
    }
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.showError(
        context,
        e.toString().replaceAll('Exception:', '').trim(),
      );
    }
  }
}

class AdminShopsScreen extends ConsumerStatefulWidget {
  const AdminShopsScreen({super.key});

  @override
  ConsumerState<AdminShopsScreen> createState() => _AdminShopsScreenState();
}

class _AdminShopsScreenState extends ConsumerState<AdminShopsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final MapController _mapController;
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedShopUid;
  String _searchQuery = '';
  String _selectedTierFilter = 'All';
  bool _showMap = true;
  bool _isNorthLocked = true;

  final _intFmt = NumberFormat('#,##0');
  final _dateTimeFmt = DateFormat('MMM dd, yyyy • hh:mm a');

  // Default center: Kurunegala / Sri Lanka central region
  static final LatLng _defaultCenter = LatLng(7.4863, 80.3623);

  static const List<String> _tierFilters = [
    'All',
    'Platinum',
    'Gold',
    'Silver',
    'Bronze',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _mapController = MapController();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _mapController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _focusShop(AppUser shop) {
    setState(() {
      _selectedShopUid = shop.uid;
      if (!_showMap) _showMap = true;
    });

    if (shop.hasGps) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        safeMoveMap(
          _mapController,
          LatLng(shop.latitude!, shop.longitude!),
          15.0,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(customerShopsStreamProvider);
    final claimsAsync = ref.watch(eggBagClaimsStreamProvider);
    final claims = claimsAsync.value ?? [];
    final pendingClaims = claims.where((c) => c.isPending).toList();
    final pendingClaimsByCustomer = <String, int>{};
    for (final c in pendingClaims) {
      pendingClaimsByCustomer[c.customerId] =
          (pendingClaimsByCustomer[c.customerId] ?? 0) + c.claimedCount;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
      appBar: AppBar(
        title: const Text(
          'Shops & Loyalty',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Badge Guide',
            icon: const Icon(
              Icons.info_outline_rounded,
              color: AppColors.darkPrimaryGold,
            ),
            onPressed: () => showLoyaltyBadgeGuideSheet(context),
          ),
          IconButton(
            tooltip: _showMap ? 'Hide Map' : 'Show Map',
            icon: Icon(
              _showMap ? Icons.map_rounded : Icons.map_outlined,
              color: AppColors.darkPrimaryGold,
            ),
            onPressed: () => setState(() => _showMap = !_showMap),
          ),
          shopsAsync.maybeWhen(
            data: (shops) => Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.darkPrimaryGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.darkPrimaryGold, width: 1),
                  ),
                  child: Text(
                    '${shops.length} Shops',
                    style: const TextStyle(
                      color: AppColors.darkPrimaryGold,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.darkPrimaryGold,
          indicatorWeight: 3,
          labelColor: AppColors.darkPrimaryGold,
          unselectedLabelColor: isDark ? Colors.white70 : Colors.black54,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            const Tab(text: 'All Shops / Customers'),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(
                    child: Text(
                      'Pending Claims',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  if (pendingClaims.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${pendingClaims.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAllShopsTab(
            shopsAsync: shopsAsync,
            pendingClaimsByCustomer: pendingClaimsByCustomer,
            isDark: isDark,
          ),
          _buildPendingClaimsTab(
            claimsAsync: claimsAsync,
            pendingClaims: pendingClaims,
            shopById: {
              for (final s in (shopsAsync.value ?? <AppUser>[])) s.uid: s,
            },
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildAllShopsTab({
    required AsyncValue<List<AppUser>> shopsAsync,
    required Map<String, int> pendingClaimsByCustomer,
    required bool isDark,
  }) {
    return shopsAsync.when(
      data: (shops) {
        final q = _searchQuery.toLowerCase();
        final filteredShops = shops.where((s) {
          final tierMatch = _selectedTierFilter == 'All' ||
              s.effectiveLoyaltyTier.toLowerCase() == _selectedTierFilter.toLowerCase();
          if (!tierMatch) return false;
          if (q.isEmpty) return true;
          return s.shopNameOrName.toLowerCase().contains(q) ||
              s.name.toLowerCase().contains(q) ||
              (s.shopAddress ?? '').toLowerCase().contains(q) ||
              s.phone.toLowerCase().contains(q);
        }).toList();

        final shopsWithGps = filteredShops.where((s) => s.hasGps).toList();

        return Column(
          children: [
            // 1. Collapsible Interactive GPS Map
            if (_showMap)
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.28,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: shopsWithGps.isNotEmpty
                            ? LatLng(shopsWithGps.first.latitude!, shopsWithGps.first.longitude!)
                            : _defaultCenter,
                        initialZoom: 11.5,
                        interactionOptions: northLockInteractionOptions(_isNorthLocked),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.wimalasooriya.wimalasooriya_farm',
                        ),
                        MarkerLayer(
                          markers: shopsWithGps.map((shop) {
                            final isSelected = shop.uid == _selectedShopUid;
                            return Marker(
                              point: LatLng(shop.latitude!, shop.longitude!),
                              width: isSelected ? 60 : 44,
                              height: isSelected ? 60 : 44,
                              child: GestureDetector(
                                onTap: () => _focusShop(shop),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.darkPrimaryGold
                                        : const Color(0xFF0B1B3D),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.darkPrimaryGold,
                                      width: isSelected ? 3 : 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.storefront_rounded,
                                    size: isSelected ? 30 : 22,
                                    color: isSelected
                                        ? const Color(0xFF0B1B3D)
                                        : AppColors.darkPrimaryGold,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                    Positioned(
                      top: 10,
                      left: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B1B3D).withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.darkPrimaryGold.withValues(alpha: 0.7),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.pin_drop_rounded,
                                color: AppColors.darkPrimaryGold, size: 15),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${shopsWithGps.length} of ${filteredShops.length} Mapped on GPS',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (shopsWithGps.isNotEmpty)
                              InkWell(
                                onTap: () {
                                  if (!mounted) return;
                                  safeMoveMap(
                                    _mapController,
                                    LatLng(shopsWithGps.first.latitude!,
                                        shopsWithGps.first.longitude!),
                                    11.5,
                                  );
                                  if (_isNorthLocked) {
                                    safeRotateMapToNorth(_mapController);
                                  }
                                },
                                child: const Text(
                                  'Reset View',
                                  style: TextStyle(
                                    color: AppColors.darkPrimaryGold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // Floating North-Up Lock Toggle
                    Positioned(
                      top: 54,
                      right: 14,
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: MapNorthLockButton(
                          isNorthLocked: _isNorthLocked,
                          onToggle: () {
                            if (!mounted) return;
                            final nextLocked = !_isNorthLocked;
                            setState(() => _isNorthLocked = nextLocked);
                            if (nextLocked) {
                              safeRotateMapToNorth(_mapController);
                            }
                            AppSnackBar.showInfo(
                              context,
                              nextLocked
                                  ? 'Map locked to North (0°)'
                                  : 'Map rotation unlocked',
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 2. Search Box
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: 'Search by shop name, customer, or phone...',
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: AppColors.darkPrimaryGold, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? AppColors.darkCardSurface : Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                    ),
                  ),
                ),
              ),
            ),

            // 3. Loyalty Badge Filter Chips
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _tierFilters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final tier = _tierFilters[idx];
                  final selected = _selectedTierFilter == tier;
                  final accent = tier == 'All'
                      ? AppColors.darkPrimaryGold
                      : loyaltyTierAccentColor(tier);
                  return ChoiceChip(
                    label: Text(tier),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedTierFilter = tier),
                    selectedColor: accent.withValues(alpha: 0.22),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? accent
                          : (isDark ? Colors.white70 : Colors.black87),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),

            // 4. Scrollable Shop & Loyalty List
            Expanded(
              child: filteredShops.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.store_mall_directory_outlined,
                                size: 48,
                                color: isDark ? Colors.white24 : Colors.black26),
                            const SizedBox(height: 10),
                            Text(
                              _searchQuery.isNotEmpty || _selectedTierFilter != 'All'
                                  ? 'No shops match the current search/badge filter'
                                  : 'No customer shops registered yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: filteredShops.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final shop = filteredShops[idx];
                        final isSelected = shop.uid == _selectedShopUid;
                        final tier = shop.effectiveLoyaltyTier;
                        final tierAccent = loyaltyTierAccentColor(tier);
                        final tierName = normalizeLoyaltyTier(tier);
                        final pendingEggs = pendingClaimsByCustomer[shop.uid] ?? 0;

                        return InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _ShopCustomerDetailScreen(
                                  shopUid: shop.uid,
                                  initialShop: shop,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkCardSurface : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.darkPrimaryGold
                                    : (pendingEggs > 0
                                        ? const Color(0xFFF59E0B).withValues(alpha: 0.65)
                                        : (isDark
                                            ? AppColors.darkCardBorder
                                            : AppColors.lightCardBorder)),
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withValues(alpha: isDark ? 0.2 : 0.04),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.darkPrimaryGold.withValues(alpha: 0.2)
                                            : (isDark
                                                ? const Color(0xFF1E293B)
                                                : const Color(0xFFF1F5F9)),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.storefront_rounded,
                                        size: 22,
                                        color: isSelected
                                            ? AppColors.darkPrimaryGold
                                            : (isDark ? Colors.white70 : Colors.black87),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  shop.shopNameOrName,
                                                  overflow: TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 7, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: tierAccent
                                                      .withValues(alpha: 0.14),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: tierAccent
                                                        .withValues(alpha: 0.55),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    LoyaltyBadgeIcon(
                                                      tier: tier,
                                                      size: LoyaltyBadgeSize.small,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      tierName,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: tierAccent,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (shop.name.isNotEmpty &&
                                              shop.name != shop.shopName) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              'Owner: ${shop.name}',
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isDark
                                                    ? Colors.white60
                                                    : Colors.black54,
                                              ),
                                            ),
                                          ],
                                          if (shop.phone.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const Icon(Icons.phone_outlined,
                                                    size: 13,
                                                    color: AppColors.darkPrimaryGold),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    shop.phone,
                                                    overflow: TextOverflow.ellipsis,
                                                    maxLines: 1,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: isDark
                                                          ? Colors.white70
                                                          : Colors.black87,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Call Customer',
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: Icon(
                                            Icons.call_rounded,
                                            size: 19,
                                            color: PhoneCallHelper.sanitizePhone(shop.phone) != null
                                                ? const Color(0xFF22C55E)
                                                : (isDark ? Colors.white24 : Colors.black26),
                                          ),
                                          onPressed: () => PhoneCallHelper.callNumber(
                                            context,
                                            shop.phone,
                                          ),
                                        ),
                                        if (shop.hasGps) ...[
                                          const SizedBox(height: 8),
                                          IconButton(
                                            tooltip: 'Focus on Map',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: const Icon(Icons.gps_fixed_rounded,
                                                size: 18, color: AppColors.darkPrimaryGold),
                                            onPressed: () => _focusShop(shop),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Loyalty & Egg Bag Summary Strip
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0B1B3D)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white10
                                          : AppColors.lightCardBorder,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${_intFmt.format(shop.lifetimeEggsPurchased)} Eggs • ${_intFmt.format(shop.loyaltyPoints)} pts',
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isDark
                                                ? Colors.white70
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF22C55E)
                                              .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${shop.eggBagBalance} Free Eggs',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF22C55E),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                if (pendingEggs > 0) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFF59E0B)
                                            .withValues(alpha: 0.55),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.card_giftcard_rounded,
                                            size: 14, color: Color(0xFFF59E0B)),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Pending Egg Bag Claim: $pendingEggs free eggs awaiting handover',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFF59E0B),
                                            ),
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded,
                                            size: 16, color: Color(0xFFF59E0B)),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Error loading shops: $err',
              style: const TextStyle(color: Colors.redAccent)),
        ),
      ),
    );
  }

  Widget _buildPendingClaimsTab({
    required AsyncValue<List<EggBagClaim>> claimsAsync,
    required List<EggBagClaim> pendingClaims,
    required Map<String, AppUser> shopById,
    required bool isDark,
  }) {
    return claimsAsync.when(
      data: (_) {
        if (pendingClaims.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.card_giftcard_rounded,
                      size: 56,
                      color: isDark ? Colors.white24 : Colors.black26),
                  const SizedBox(height: 12),
                  Text(
                    'No Pending Egg Bag Claims',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.lightNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'When a customer claims free eggs from their Egg Bag in the Customer App, it will appear here for fulfillment.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: pendingClaims.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (ctx, idx) {
            final claim = pendingClaims[idx];
            final shopPhone = shopById[claim.customerId]?.phone;
            final createdStr = claim.createdAt != null
                ? _dateTimeFmt.format(claim.createdAt!)
                : 'Just now';

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCardSurface : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded,
                          color: AppColors.darkPrimaryGold, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          claim.customerName.isNotEmpty
                              ? claim.customerName
                              : claim.customerId,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Call Customer',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          Icons.call_rounded,
                          size: 19,
                          color: PhoneCallHelper.sanitizePhone(shopPhone) != null
                              ? const Color(0xFF22C55E)
                              : (isDark ? Colors.white24 : Colors.black26),
                        ),
                        onPressed: () =>
                            PhoneCallHelper.callNumber(context, shopPhone),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFF59E0B)),
                        ),
                        child: const Text(
                          'PENDING',
                          style: TextStyle(
                            color: Color(0xFFF59E0B),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Claimed: ${claim.claimedCount} Free Eggs',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: AppColors.darkPrimaryGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Text(
                        createdStr,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22C55E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _showFulfillClaimDialog(
                        context: context,
                        ref: ref,
                        claim: claim,
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                      label: const Text(
                        'Mark Fulfilled',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.darkPrimaryGold),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Error loading Egg Bag claims: $err',
              style: const TextStyle(color: Colors.redAccent)),
        ),
      ),
    );
  }
}

class _ShopCustomerDetailScreen extends ConsumerWidget {
  final String shopUid;
  final AppUser initialShop;

  const _ShopCustomerDetailScreen({
    required this.shopUid,
    required this.initialShop,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shops = ref.watch(customerShopsStreamProvider).value ?? [];
    final shop = shops.cast<AppUser?>().firstWhere(
          (s) => s?.uid == shopUid,
          orElse: () => initialShop,
        ) ??
        initialShop;

    final ordersAsync = ref.watch(specificCustomerOrdersStreamProvider(shopUid));
    final claimsAsync =
        ref.watch(specificCustomerEggBagClaimsStreamProvider(shopUid));
    final claims = claimsAsync.value ?? [];
    final pendingClaims = claims.where((c) => c.isPending).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tier = shop.effectiveLoyaltyTier;
    final tierAccent = loyaltyTierAccentColor(tier);
    final tierName = normalizeLoyaltyTier(tier);
    final intFmt = NumberFormat('#,##0');
    final dateTimeFmt = DateFormat('MMM dd, yyyy • hh:mm a');

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
        appBar: AppBar(
          title: Text(
            shop.shopNameOrName,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: Column(
          children: [
            // Top Loyalty & Egg Bag Summary
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCardSurface : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkCardBorder
                            : AppColors.lightCardBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shop.shopNameOrName,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (shop.name.isNotEmpty &&
                                      shop.name != shop.shopName)
                                    Text(
                                      'Owner: ${shop.name}',
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.white60
                                            : Colors.black54,
                                      ),
                                    ),
                                  if (shop.phone.isNotEmpty)
                                    Text(
                                      shop.phone,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Call Customer',
                              icon: Icon(
                                Icons.call_rounded,
                                color: PhoneCallHelper.sanitizePhone(shop.phone) !=
                                        null
                                    ? const Color(0xFF22C55E)
                                    : (isDark ? Colors.white24 : Colors.black26),
                              ),
                              onPressed: () => PhoneCallHelper.callNumber(
                                context,
                                shop.phone,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => showLoyaltyBadgeGuideSheet(
                                context,
                                lifetimeEggsPurchased:
                                    shop.lifetimeEggsPurchased,
                                currentTier: tier,
                                eggBagBalance: shop.eggBagBalance,
                                eggBagCarryOver: shop.eggBagCarryOver,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: tierAccent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: tierAccent),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    LoyaltyBadgeIcon(
                                      tier: tier,
                                      size: LoyaltyBadgeSize.small,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tierName,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: tierAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _detailMetricBox(
                                isDark: isDark,
                                label: 'Loyalty Points',
                                value: intFmt.format(shop.loyaltyPoints),
                                accent: AppColors.darkPrimaryGold,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _detailMetricBox(
                                isDark: isDark,
                                label: 'Lifetime Eggs',
                                value: intFmt.format(shop.lifetimeEggsPurchased),
                                accent: const Color(0xFF22C55E),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Egg Bag Summary Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0E2920) : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF1F513B)
                            : const Color(0xFF86EFAC),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.card_giftcard_rounded,
                                color: Color(0xFF6EE7B7), size: 18),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Egg Bag Rewards (1 Free per 100 Eggs)',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF6EE7B7),
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => showLoyaltyBadgeGuideSheet(
                                context,
                                lifetimeEggsPurchased:
                                    shop.lifetimeEggsPurchased,
                                currentTier: tier,
                                eggBagBalance: shop.eggBagBalance,
                                eggBagCarryOver: shop.eggBagCarryOver,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.info_outline_rounded,
                                        size: 13, color: Color(0xFF6EE7B7)),
                                    SizedBox(width: 4),
                                    Text(
                                      'Badge Guide',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF6EE7B7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Claimable: ${shop.eggBagBalance} Free Eggs',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF065F46),
                                ),
                              ),
                            ),
                            Text(
                              'Claimed: ${shop.totalEggBagClaimed}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (shop.eggBagCarryOver.clamp(0, 100)) / 100.0,
                            minHeight: 7,
                            backgroundColor: isDark
                                ? Colors.black.withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.8),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF22C55E),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Carry-over progress toward next free egg: ${shop.eggBagCarryOver} / 100 eggs',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        if (pendingClaims.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF22C55E),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _showFulfillClaimDialog(
                                context: context,
                                ref: ref,
                                claim: pendingClaims.first,
                              ),
                              icon: const Icon(Icons.check_circle_outline_rounded,
                                  size: 16),
                              label: Text(
                                'Fulfill Pending Claim (${pendingClaims.first.claimedCount} eggs)',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Inner Tabs: Orders & Egg Bag History
            TabBar(
              indicatorColor: AppColors.darkPrimaryGold,
              labelColor: AppColors.darkPrimaryGold,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              tabs: const [
                Tab(text: 'Orders'),
                Tab(text: 'Egg Bag History'),
              ],
            ),

            Expanded(
              child: TabBarView(
                children: [
                  // Orders Tab
                  ordersAsync.when(
                    data: (orders) {
                      if (orders.isEmpty) {
                        return Center(
                          child: Text(
                            'No orders placed by this customer yet.',
                            style: TextStyle(
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final o = orders[idx];
                          final shortId = o.orderId.length > 8
                              ? o.orderId.substring(0, 8)
                              : o.orderId;
                          final dtStr = o.timestamp != null
                              ? dateTimeFmt.format(o.timestamp!)
                              : 'Unknown date';
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkCardSurface : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.darkCardBorder
                                    : AppColors.lightCardBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Order #$shortId',
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.darkPrimaryGold
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        o.status,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.darkPrimaryGold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  dtStr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark ? Colors.white54 : Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${intFmt.format(o.quantity)} Eggs',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Rs. ${intFmt.format(o.totalPrice.round())}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Color(0xFF22C55E),
                                      ),
                                    ),
                                  ],
                                ),
                                if (o.loyaltyCredited) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      o.earnedBagEggs > 0
                                          ? '+${intFmt.format(o.quantity)} pts • +${o.earnedBagEggs} Bag Egg${o.earnedBagEggs == 1 ? '' : 's'}'
                                          : '+${intFmt.format(o.quantity)} pts credited',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF22C55E),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.darkPrimaryGold),
                    ),
                    error: (e, _) => Center(
                      child: Text('Error loading orders: $e',
                          style: const TextStyle(color: Colors.redAccent)),
                    ),
                  ),

                  // Egg Bag History Tab
                  claimsAsync.when(
                    data: (claimList) {
                      if (claimList.isEmpty) {
                        return Center(
                          child: Text(
                            'No Egg Bag claims recorded for this customer yet.',
                            style: TextStyle(
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: claimList.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final c = claimList[idx];
                          final createdStr = c.createdAt != null
                              ? dateTimeFmt.format(c.createdAt!)
                              : 'Pending timestamp';
                          final fulfilledStr = c.fulfilledAt != null
                              ? dateTimeFmt.format(c.fulfilledAt!)
                              : null;

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkCardSurface : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: c.isPending
                                    ? const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.55)
                                    : (isDark
                                        ? AppColors.darkCardBorder
                                        : AppColors.lightCardBorder),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${c.claimedCount} Free Egg${c.claimedCount == 1 ? '' : 's'} Claimed',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: (c.isPending
                                                ? const Color(0xFFF59E0B)
                                                : const Color(0xFF22C55E))
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        c.isPending ? 'PENDING' : 'FULFILLED',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: c.isPending
                                              ? const Color(0xFFF59E0B)
                                              : const Color(0xFF22C55E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Requested: $createdStr',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark ? Colors.white54 : Colors.black54,
                                  ),
                                ),
                                if (fulfilledStr != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Fulfilled: $fulfilledStr${c.deductedFromInventory ? ' (deducted from stock)' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF22C55E),
                                    ),
                                  ),
                                ],
                                if (c.isPending) ...[
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _showFulfillClaimDialog(
                                        context: context,
                                        ref: ref,
                                        claim: c,
                                      ),
                                      icon: const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Mark Fulfilled'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.darkPrimaryGold),
                    ),
                    error: (e, _) => Center(
                      child: Text('Error loading claims: $e',
                          style: const TextStyle(color: Colors.redAccent)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailMetricBox({
    required bool isDark,
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B1B3D) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
