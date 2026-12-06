import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import '../services/activity_log_service.dart';

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final _service = ActivityLogService();
  final _searchCtrl = TextEditingController();
  final _entries = <ActivityLogEntry>[];
  DocumentSnapshot? _lastDoc;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  String? _errorMsg;

  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedDateRange = 'All'; // Today | 7D | 30D | All

  static const List<String> _categories = [
    'All',
    'Flock',
    'Finance',
    'Orders',
    'Loyalty',
    'Equity',
    'Support',
    'Settings',
  ];

  static const List<String> _dateFilters = ['Today', '7D', '30D', 'All'];

  final _dateTimeFmt = DateFormat('MMM dd, yyyy • h:mm a');

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final page = await _service.fetchPage(pageSize: 50);
      if (!mounted) return;
      setState(() {
        _entries
          ..clear()
          ..addAll(page.entries);
        _lastDoc = page.lastDocument;
        _hasMore = page.hasMore;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || _lastDoc == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final page = await _service.fetchPage(
        pageSize: 50,
        startAfter: _lastDoc,
      );
      if (!mounted) return;
      setState(() {
        _entries.addAll(page.entries);
        _lastDoc = page.lastDocument;
        _hasMore = page.hasMore;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  ({Color color, IconData icon}) _categoryStyle(String cat) {
    switch (cat.toLowerCase()) {
      case 'flock':
        return (color: const Color(0xFF10B981), icon: Icons.egg_outlined);
      case 'finance':
        return (
          color: AppColors.darkPrimaryGold,
          icon: Icons.monetization_on_outlined,
        );
      case 'orders':
        return (
          color: const Color(0xFF0EA5E9),
          icon: Icons.shopping_cart_outlined,
        );
      case 'loyalty':
        return (
          color: const Color(0xFFF59E0B),
          icon: Icons.card_giftcard_rounded,
        );
      case 'equity':
        return (
          color: const Color(0xFFA855F7),
          icon: Icons.pie_chart_outline_rounded,
        );
      case 'support':
        return (
          color: const Color(0xFF14B8A6),
          icon: Icons.chat_bubble_outline_rounded,
        );
      case 'settings':
      default:
        return (
          color: const Color(0xFF94A3B8),
          icon: Icons.settings_outlined,
        );
    }
  }

  bool _matchesDateFilter(DateTime? dt) {
    if (_selectedDateRange == 'All') return true;
    if (dt == null) return false;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    if (_selectedDateRange == 'Today') {
      return !dt.isBefore(todayStart);
    }
    if (_selectedDateRange == '7D') {
      return !dt.isBefore(todayStart.subtract(const Duration(days: 7)));
    }
    if (_selectedDateRange == '30D') {
      return !dt.isBefore(todayStart.subtract(const Duration(days: 30)));
    }
    return true;
  }

  void _showMetadataSheet(ActivityLogEntry entry, bool isDark) {
    final meta = entry.metadata;
    if (meta == null || meta.isEmpty) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF0F1D3A) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                entry.description,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              const Divider(height: 20),
              ...meta.entries.map(
                (kv) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 130,
                        child: Text(
                          kv.key,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${kv.value}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = _searchQuery.toLowerCase();

    final filtered = _entries.where((e) {
      if (_selectedCategory != 'All' &&
          e.category.toLowerCase() != _selectedCategory.toLowerCase()) {
        return false;
      }
      if (!_matchesDateFilter(e.createdAt)) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.performedByName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
      appBar: AppBar(
        title: const Text(
          'Activity Logs',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.darkPrimaryGold),
            onPressed: _loadInitial,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Search action, details, or admin name...',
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
                    color: isDark
                        ? AppColors.darkCardBorder
                        : AppColors.lightCardBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: isDark
                        ? AppColors.darkCardBorder
                        : AppColors.lightCardBorder,
                  ),
                ),
              ),
            ),
          ),

          // Category Filter Chips
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (ctx, idx) {
                final cat = _categories[idx];
                final selected = _selectedCategory == cat;
                final style = _categoryStyle(cat);
                final accent =
                    cat == 'All' ? AppColors.darkPrimaryGold : style.color;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  visualDensity: VisualDensity.compact,
                  selectedColor: accent.withValues(alpha: 0.22),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: selected
                        ? accent
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 6),

          // Quick Date Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'Range:',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final d in _dateFilters)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(d),
                              selected: _selectedDateRange == d,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              selectedColor: const Color(0xFF10B981)
                                  .withValues(alpha: 0.22),
                              labelStyle: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _selectedDateRange == d
                                    ? const Color(0xFF10B981)
                                    : (isDark
                                        ? Colors.white60
                                        : Colors.black54),
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedDateRange = d),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Text(
                  '${filtered.length} logs',
                  style: TextStyle(
                    fontSize: 11,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.darkPrimaryGold),
                  )
                : _errorMsg != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Unable to load activity logs: $_errorMsg',
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadInitial,
                        color: AppColors.darkPrimaryGold,
                        child: filtered.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 80),
                                  Icon(
                                    Icons.fact_check_outlined,
                                    size: 52,
                                    color: isDark
                                        ? Colors.white24
                                        : Colors.black26,
                                  ),
                                  const SizedBox(height: 10),
                                  Center(
                                    child: Text(
                                      'No Activity Logs Found',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? Colors.white
                                            : AppColors.lightNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                itemCount:
                                    filtered.length + (_hasMore ? 1 : 0),
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (ctx, idx) {
                                  if (idx == filtered.length) {
                                    return Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        child: OutlinedButton(
                                          onPressed: _isLoadingMore
                                              ? null
                                              : _loadMore,
                                          child: Text(
                                            _isLoadingMore
                                                ? 'Loading...'
                                                : 'Load More',
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  final e = filtered[idx];
                                  final style = _categoryStyle(e.category);
                                  final timeStr = e.createdAt != null
                                      ? _dateTimeFmt.format(e.createdAt!)
                                      : 'Pending timestamp';
                                  final hasMeta = e.metadata != null &&
                                      e.metadata!.isNotEmpty;

                                  return InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: hasMeta
                                        ? () => _showMetadataSheet(e, isDark)
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkCardSurface
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isDark
                                              ? AppColors.darkCardBorder
                                              : AppColors.lightCardBorder,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              color: style.color
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              style.icon,
                                              color: style.color,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        e.title,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        maxLines: 1,
                                                        style: const TextStyle(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 7,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: style.color
                                                            .withValues(
                                                                alpha: 0.14),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        e.category,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: style.color,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  e.description,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: isDark
                                                        ? Colors.white70
                                                        : Colors.black87,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        'By: ${e.performedByName}',
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        maxLines: 1,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: isDark
                                                              ? Colors.white54
                                                              : Colors.black54,
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      timeStr,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures()
                                                        ],
                                                        color: isDark
                                                            ? Colors.white38
                                                            : Colors.black45,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}
