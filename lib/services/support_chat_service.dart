import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/farm_models.dart';
import 'activity_log_service.dart';

class SupportChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _chatsCol => _firestore.collection('support_chats');

  /// Single-field ordered stream (`lastMessageAt` desc) with secondary filtering
  /// done in Dart so zero composite indexes are required.
  Stream<List<SupportChat>> streamSupportChats() {
    return _chatsCol
        .orderBy('lastMessageAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map(
            (doc) => SupportChat.fromMap(
              (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{},
              doc.id,
            ),
          )
          .toList();
    });
  }

  Stream<List<SupportMessage>> streamMessages(String chatId) {
    if (chatId.isEmpty) return Stream.value(const []);
    return _chatsCol
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map(
            (doc) => SupportMessage.fromMap(
              (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{},
              doc.id,
            ),
          )
          .toList();
    });
  }

  Future<({String uid, String name, String role})> _resolveSender({
    String? fallbackName,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'admin';
    String name = (fallbackName ?? user?.displayName ?? '').trim();
    String role = 'admin';
    if (user != null) {
      try {
        final doc = await _firestore.collection('users').doc(user.uid).get();
        final data = doc.data();
        if (data != null) {
          final dbName = (data['name'] ?? '').toString().trim();
          if (dbName.isNotEmpty) name = dbName;
          final rawRole = (data['role'] ?? 'admin').toString().toLowerCase();
          if (rawRole.contains('admin') || rawRole.contains('manager')) {
            role = 'admin';
          } else if (rawRole.contains('shareholder')) {
            role = 'shareholder';
          } else if (rawRole.contains('customer')) {
            role = 'customer';
          } else {
            role = 'staff';
          }
        }
      } catch (_) {}
    }
    if (name.isEmpty) {
      name = (user?.email ?? '').isNotEmpty
          ? user!.email!.split('@').first
          : 'Farm Admin';
    }
    return (uid: uid, name: name, role: role);
  }

  Future<String> createChat({
    required String title,
    required String category, // 'internal' | 'customer' | 'shareholder'
    List<String> participantIds = const [],
    Map<String, String> participantNames = const {},
    String initialMessage = '',
  }) async {
    final sender = await _resolveSender();
    final mergedIds = <String>{sender.uid, ...participantIds}.toList();
    final mergedNames = <String, String>{
      sender.uid: sender.name,
      ...participantNames,
    };

    final trimmedTitle = title.trim();
    final trimmedMsg = initialMessage.trim();

    final chatRef = _chatsCol.doc();
    final batch = _firestore.batch();

    batch.set(chatRef, {
      'title': trimmedTitle.isNotEmpty ? trimmedTitle : 'Support Thread',
      'category': category,
      'participantIds': mergedIds,
      'participantNames': mergedNames,
      'lastMessage': trimmedMsg.isNotEmpty ? trimmedMsg : 'Conversation started',
      'lastMessageSenderName': sender.name,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'unreadByAdmin': 0,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (trimmedMsg.isNotEmpty) {
      final msgRef = chatRef.collection('messages').doc();
      batch.set(msgRef, {
        'senderId': sender.uid,
        'senderName': sender.name,
        'senderRole': sender.role,
        'text': trimmedMsg,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': true,
      });
    }

    await batch.commit();

    unawaited(
      ActivityLogService.log(
        action: 'support_chat_created',
        category: 'Support',
        title: 'Support Chat Created',
        description: 'Started "$trimmedTitle" ($category)',
        targetId: chatRef.id,
        metadata: {
          'chatId': chatRef.id,
          'category': category,
          'participants': mergedNames.values.toList(),
        },
        performedByNameOverride: sender.name,
      ),
    );

    return chatRef.id;
  }

  Future<void> sendMessage({
    required String chatId,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final sender = await _resolveSender();
    final chatRef = _chatsCol.doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    final batch = _firestore.batch();
    batch.set(msgRef, {
      'senderId': sender.uid,
      'senderName': sender.name,
      'senderRole': sender.role,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': sender.role == 'admin',
    });

    batch.set(
      chatRef,
      {
        'lastMessage': trimmed,
        'lastMessageSenderName': sender.name,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'unreadByAdmin':
            sender.role == 'admin' ? 0 : FieldValue.increment(1),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  Future<void> markChatReadByAdmin(String chatId) async {
    if (chatId.isEmpty) return;
    try {
      await _chatsCol.doc(chatId).set(
        {'unreadByAdmin': 0},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  Future<void> updateChatStatus({
    required String chatId,
    required String chatTitle,
    required String newStatus, // 'open' | 'resolved'
  }) async {
    await _chatsCol.doc(chatId).set(
      {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    unawaited(
      ActivityLogService.log(
        action: newStatus == 'resolved'
            ? 'support_chat_resolved'
            : 'support_chat_reopened',
        category: 'Support',
        title: newStatus == 'resolved'
            ? 'Support Chat Resolved'
            : 'Support Chat Reopened',
        description: 'Marked "$chatTitle" as ${newStatus.toUpperCase()}',
        targetId: chatId,
        metadata: {'chatId': chatId, 'status': newStatus},
      ),
    );
  }
}
