import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import '../models/farm_models.dart';
import '../providers/farm_providers.dart';
import '../utils/app_snackbar.dart';

class SupportChatInboxScreen extends ConsumerStatefulWidget {
  const SupportChatInboxScreen({super.key});

  @override
  ConsumerState<SupportChatInboxScreen> createState() =>
      _SupportChatInboxScreenState();
}

class _SupportChatInboxScreenState
    extends ConsumerState<SupportChatInboxScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All';

  static const List<String> _filters = [
    'All',
    'Internal',
    'Customers',
    'Shareholders',
    'Open',
    'Resolved',
  ];

  final _timeFmt = DateFormat('MMM d • h:mm a');

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  ({Color color, IconData icon, String label}) _categoryMeta(String category) {
    switch (category.toLowerCase()) {
      case 'customer':
        return (
          color: const Color(0xFF0EA5E9),
          icon: Icons.storefront_rounded,
          label: 'Customer',
        );
      case 'shareholder':
        return (
          color: AppColors.darkPrimaryGold,
          icon: Icons.pie_chart_outline_rounded,
          label: 'Shareholder',
        );
      case 'internal':
      default:
        return (
          color: const Color(0xFF10B981),
          icon: Icons.groups_outlined,
          label: 'Internal',
        );
    }
  }

  bool _matchesFilter(SupportChat chat) {
    switch (_selectedFilter) {
      case 'Internal':
        return chat.category.toLowerCase() == 'internal';
      case 'Customers':
        return chat.category.toLowerCase() == 'customer';
      case 'Shareholders':
        return chat.category.toLowerCase() == 'shareholder';
      case 'Open':
        return !chat.isResolved;
      case 'Resolved':
        return chat.isResolved;
      case 'All':
      default:
        return true;
    }
  }

  Future<void> _showNewChatDialog() async {
    final shops = ref.read(customerShopsStreamProvider).value ?? [];
    final holders = ref.read(shareholdersStreamProvider).value ?? [];

    String category = 'internal';
    String? selectedTargetUid;
    String? selectedTargetName;
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    bool isCreating = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor:
                  isDark ? const Color(0xFF16264C) : Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.add_comment_rounded,
                      color: AppColors.darkPrimaryGold),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'New Support Chat',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: math.min(MediaQuery.of(ctx).size.width - 40, 420),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Channel Category',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final item in const [
                            ('internal', 'Internal Team'),
                            ('customer', 'Customer'),
                            ('shareholder', 'Shareholder'),
                          ])
                            ChoiceChip(
                              label: Text(item.$2),
                              selected: category == item.$1,
                              selectedColor: const Color(0xFF10B981),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: category == item.$1
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white70
                                        : AppColors.lightNavy),
                              ),
                              onSelected: (_) {
                                setDlgState(() {
                                  category = item.$1;
                                  selectedTargetUid = null;
                                  selectedTargetName = null;
                                  if (category == 'internal' &&
                                      titleCtrl.text.isEmpty) {
                                    titleCtrl.text = '';
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (category == 'customer' && shops.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          initialValue: selectedTargetUid,
                          isExpanded: true,
                          dropdownColor:
                              isDark ? const Color(0xFF0F1D3A) : Colors.white,
                          decoration: InputDecoration(
                            labelText: 'Select Customer / Shop',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: shops
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.uid,
                                  child: Text(
                                    s.shopNameOrName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (uid) {
                            if (uid == null) return;
                            final match =
                                shops.firstWhere((s) => s.uid == uid);
                            setDlgState(() {
                              selectedTargetUid = uid;
                              selectedTargetName = match.shopNameOrName;
                              titleCtrl.text = '${match.shopNameOrName} • Support';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                      ] else if (category == 'shareholder' &&
                          holders.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          initialValue: selectedTargetUid,
                          isExpanded: true,
                          dropdownColor:
                              isDark ? const Color(0xFF0F1D3A) : Colors.white,
                          decoration: InputDecoration(
                            labelText: 'Select Shareholder',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: holders
                              .map(
                                (h) => DropdownMenuItem(
                                  value: h.uid,
                                  child: Text(
                                    h.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (uid) {
                            if (uid == null) return;
                            final match =
                                holders.firstWhere((h) => h.uid == uid);
                            setDlgState(() {
                              selectedTargetUid = uid;
                              selectedTargetName = match.name;
                              titleCtrl.text = '${match.name} • Investor Desk';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                      ] else if (category == 'internal') ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final topic in const [
                              'Feed Delivery',
                              'Flock Health & Issue',
                              'Dispatch & Fleet',
                            ])
                              ActionChip(
                                label: Text(topic, style: const TextStyle(fontSize: 11)),
                                onPressed: () {
                                  setDlgState(() => titleCtrl.text = topic);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      TextField(
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          labelText: 'Chat Title / Topic',
                          hintText: 'e.g., Delivery Team Chat',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: messageCtrl,
                        maxLines: 3,
                        minLines: 2,
                        decoration: InputDecoration(
                          labelText: 'First Message (Optional)',
                          hintText: 'Write an opening note...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isCreating ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isCreating
                      ? null
                      : () async {
                          final rawTitle = titleCtrl.text.trim();
                          if (rawTitle.isEmpty) {
                            AppSnackBar.showError(
                                ctx, 'Please enter a chat title.');
                            return;
                          }
                          setDlgState(() => isCreating = true);
                          try {
                            final chatId = await ref
                                .read(supportChatServiceProvider)
                                .createChat(
                                  title: rawTitle,
                                  category: category,
                                  participantIds: selectedTargetUid != null
                                      ? [selectedTargetUid!]
                                      : const [],
                                  participantNames: (selectedTargetUid != null &&
                                          selectedTargetName != null)
                                      ? {selectedTargetUid!: selectedTargetName!}
                                      : const {},
                                  initialMessage: messageCtrl.text,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              final createdChat = SupportChat(
                                chatId: chatId,
                                title: rawTitle,
                                category: category,
                                participantNames: (selectedTargetUid != null &&
                                        selectedTargetName != null)
                                    ? {selectedTargetUid!: selectedTargetName!}
                                    : const {},
                              );
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SupportChatThreadScreen(chat: createdChat),
                                ),
                              );
                            }
                          } catch (e) {
                            setDlgState(() => isCreating = false);
                            if (ctx.mounted) {
                              AppSnackBar.showError(
                                ctx,
                                'Unable to create chat: $e',
                              );
                            }
                          }
                        },
                  child: Text(isCreating ? 'Starting...' : 'Start Chat'),
                ),
              ],
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    messageCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatsAsync = ref.watch(supportChatsStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
      appBar: AppBar(
        title: const Text(
          'Internal Support Chat',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF10B981),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text(
          'New Chat',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        onPressed: _showNewChatDialog,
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
                hintText: 'Search chats, participants, or messages...',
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

          // Filter Chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final f = _filters[idx];
                final selected = _selectedFilter == f;
                return ChoiceChip(
                  label: Text(f),
                  selected: selected,
                  selectedColor: const Color(0xFF10B981).withValues(alpha: 0.22),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: selected
                        ? const Color(0xFF10B981)
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                  onSelected: (_) => setState(() => _selectedFilter = f),
                );
              },
            ),
          ),
          const SizedBox(height: 6),

          Expanded(
            child: chatsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Color(0xFF10B981)),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Error loading support chats: $err',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              ),
              data: (chats) {
                final q = _searchQuery.toLowerCase();
                final filtered = chats.where((c) {
                  if (!_matchesFilter(c)) return false;
                  if (q.isEmpty) return true;
                  return c.title.toLowerCase().contains(q) ||
                      c.lastMessage.toLowerCase().contains(q) ||
                      c.lastMessageSenderName.toLowerCase().contains(q) ||
                      c.participantNames.values
                          .any((name) => name.toLowerCase().contains(q));
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 52,
                            color: isDark ? Colors.white24 : Colors.black26,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _searchQuery.isNotEmpty || _selectedFilter != 'All'
                                ? 'No chats match your filter'
                                : 'No Support Conversations Yet',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.lightNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap "New Chat" to message delivery staff, customers, or shareholders.',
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
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final chat = filtered[idx];
                    final meta = _categoryMeta(chat.category);
                    final hasUnread = chat.unreadByAdmin > 0;
                    final timeText = chat.lastMessageAt != null
                        ? _timeFmt.format(chat.lastMessageAt!)
                        : '';

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SupportChatThreadScreen(chat: chat),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCardSurface : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: hasUnread
                                ? const Color(0xFF10B981).withValues(alpha: 0.65)
                                : (isDark
                                    ? AppColors.darkCardBorder
                                    : AppColors.lightCardBorder),
                            width: hasUnread ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: meta.color.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(meta.icon, color: meta.color, size: 22),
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
                                          chat.title,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: hasUnread
                                                ? FontWeight.w800
                                                : FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (timeText.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          timeText,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
                                            color: isDark
                                                ? Colors.white54
                                                : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    chat.lastMessageSenderName.isNotEmpty
                                        ? '${chat.lastMessageSenderName}: ${chat.lastMessage}'
                                        : chat.lastMessage,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: hasUnread
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: meta.color.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          meta.label,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: meta.color,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (chat.isResolved
                                                  ? const Color(0xFF64748B)
                                                  : const Color(0xFF10B981))
                                              .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          chat.isResolved ? 'RESOLVED' : 'OPEN',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: chat.isResolved
                                                ? const Color(0xFF94A3B8)
                                                : const Color(0xFF10B981),
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (hasUnread)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEF4444),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${chat.unreadByAdmin} new',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class SupportChatThreadScreen extends ConsumerStatefulWidget {
  final SupportChat chat;

  const SupportChatThreadScreen({super.key, required this.chat});

  @override
  ConsumerState<SupportChatThreadScreen> createState() =>
      _SupportChatThreadScreenState();
}

class _SupportChatThreadScreenState
    extends ConsumerState<SupportChatThreadScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _isSending = false;
  bool _isTogglingStatus = false;

  final _msgTimeFmt = DateFormat('h:mm a');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(supportChatServiceProvider).markChatReadByAdmin(widget.chat.chatId);
    });
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      await ref.read(supportChatServiceProvider).sendMessage(
            chatId: widget.chat.chatId,
            text: text,
          );
      _msgCtrl.clear();
      if (_scrollCtrl.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          'Could not send message. Check connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _toggleStatus(SupportChat liveChat) async {
    if (_isTogglingStatus) return;
    final nextStatus = liveChat.isResolved ? 'open' : 'resolved';
    setState(() => _isTogglingStatus = true);
    try {
      await ref.read(supportChatServiceProvider).updateChatStatus(
            chatId: liveChat.chatId,
            chatTitle: liveChat.title,
            newStatus: nextStatus,
          );
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          nextStatus == 'resolved'
              ? 'Thread marked Resolved'
              : 'Thread reopened',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update status: $e');
      }
    } finally {
      if (mounted) setState(() => _isTogglingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chats = ref.watch(supportChatsStreamProvider).value ?? [];
    final liveChat = chats.cast<SupportChat?>().firstWhere(
          (c) => c?.chatId == widget.chat.chatId,
          orElse: () => widget.chat,
        ) ??
        widget.chat;

    if (liveChat.unreadByAdmin > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(supportChatServiceProvider)
              .markChatReadByAdmin(liveChat.chatId);
        }
      });
    }

    final messagesAsync =
        ref.watch(supportMessagesStreamProvider(widget.chat.chatId));
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackgroundWarm,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              liveChat.title,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${liveChat.category.toUpperCase()} • ${liveChat.isResolved ? 'RESOLVED' : 'OPEN'}',
              style: TextStyle(
                fontSize: 10,
                color: liveChat.isResolved
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF6EE7B7),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _isTogglingStatus ? null : () => _toggleStatus(liveChat),
            icon: Icon(
              liveChat.isResolved
                  ? Icons.refresh_rounded
                  : Icons.check_circle_outline_rounded,
              size: 18,
              color: liveChat.isResolved
                  ? AppColors.darkPrimaryGold
                  : const Color(0xFF6EE7B7),
            ),
            label: Text(
              liveChat.isResolved ? 'Reopen' : 'Resolve',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: liveChat.isResolved
                    ? AppColors.darkPrimaryGold
                    : const Color(0xFF6EE7B7),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Color(0xFF10B981)),
              ),
              error: (e, _) => Center(
                child: Text(
                  'Error loading messages: $e',
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'No messages yet. Send the first message below.',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                    ),
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollCtrl.hasClients) {
                    _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
                  }
                });

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  itemCount: messages.length,
                  itemBuilder: (ctx, idx) {
                    final m = messages[idx];
                    final isMine = (m.senderId == currentUid &&
                            currentUid.isNotEmpty) ||
                        m.senderRole == 'admin';
                    final timeStr = m.createdAt != null
                        ? _msgTimeFmt.format(m.createdAt!)
                        : 'Sending...';

                    return Align(
                      alignment:
                          isMine ? Alignment.centerRight : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMine
                                ? (isDark
                                    ? const Color(0xFF0E2920)
                                    : const Color(0xFF16A34A))
                                : (isDark
                                    ? AppColors.darkCardSurface
                                    : Colors.white),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(14),
                              topRight: const Radius.circular(14),
                              bottomLeft: Radius.circular(isMine ? 14 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 14),
                            ),
                            border: Border.all(
                              color: isMine
                                  ? const Color(0xFF1F513B)
                                  : (isDark
                                      ? AppColors.darkCardBorder
                                      : AppColors.lightCardBorder),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      m.senderName,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isMine
                                            ? const Color(0xFF86EFAC)
                                            : AppColors.darkPrimaryGold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    m.senderRole.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: isMine
                                          ? Colors.white70
                                          : (isDark
                                              ? Colors.white54
                                              : Colors.black45),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                m.text,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.35,
                                  color: isMine
                                      ? Colors.white
                                      : (isDark
                                          ? Colors.white
                                          : AppColors.lightNavy),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  color: isMine
                                      ? Colors.white60
                                      : (isDark
                                          ? Colors.white38
                                          : Colors.black45),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Input Bar
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F1D3A) : Colors.white,
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? AppColors.darkCardBorder
                      : AppColors.lightCardBorder,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        minLines: 1,
                        maxLines: 4,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Write a message...',
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF0B1B3D)
                              : const Color(0xFFF1F5F9),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _msgCtrl,
                      builder: (_, val, _) {
                        final canSend =
                            val.text.trim().isNotEmpty && !_isSending;
                        return IconButton.filled(
                          onPressed: canSend ? _sendMessage : null,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            disabledBackgroundColor: isDark
                                ? Colors.white12
                                : Colors.black12,
                          ),
                          icon: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded,
                                  color: Colors.white),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
