import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/farm_models.dart';

class ActivityLogEntry {
  final String id;
  final String action;
  final String category; // Flock | Finance | Orders | Loyalty | Equity | Support | Settings
  final String title;
  final String description;
  final String performedByUid;
  final String performedByName;
  final String? targetId;
  final Map<String, dynamic>? metadata;
  final DateTime? createdAt;

  const ActivityLogEntry({
    required this.id,
    required this.action,
    required this.category,
    required this.title,
    required this.description,
    this.performedByUid = '',
    this.performedByName = 'Admin',
    this.targetId,
    this.metadata,
    this.createdAt,
  });

  factory ActivityLogEntry.fromMap(Map<String, dynamic> data, String id) {
    final rawMeta = data['metadata'];
    Map<String, dynamic>? meta;
    if (rawMeta is Map) {
      meta = Map<String, dynamic>.from(rawMeta);
    }
    return ActivityLogEntry(
      id: id,
      action: (data['action'] ?? '').toString(),
      category: (data['category'] ?? 'Settings').toString(),
      title: (data['title'] ?? 'Activity').toString(),
      description: (data['description'] ?? '').toString(),
      performedByUid: (data['performedByUid'] ?? '').toString(),
      performedByName: (data['performedByName'] ?? 'Admin').toString(),
      targetId: data['targetId']?.toString(),
      metadata: meta,
      createdAt: parseDateTime(data['createdAt']),
    );
  }
}

class ActivityLogPage {
  final List<ActivityLogEntry> entries;
  final DocumentSnapshot? lastDocument;
  final bool hasMore;

  const ActivityLogPage({
    required this.entries,
    required this.lastDocument,
    required this.hasMore,
  });
}

/// Crash-proof audit trail logger backed by `activity_logs`.
/// Every write executes in a defensive `try/catch` so logging failures or
/// offline states never block or roll back primary farm operations.
class ActivityLogService {
  static FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  static CollectionReference get _logsCol =>
      _firestore.collection('activity_logs');

  static Future<void> log({
    required String action,
    required String category,
    required String title,
    required String description,
    String? targetId,
    Map<String, dynamic>? metadata,
    String? performedByNameOverride,
  }) async {
    try {
      final authUser = FirebaseAuth.instance.currentUser;
      final uid = authUser?.uid ?? 'system';

      String actorName = (performedByNameOverride ?? '').trim();
      if (actorName.isEmpty) {
        actorName = (authUser?.displayName ?? '').trim();
      }
      if (actorName.isEmpty && authUser != null) {
        try {
          final userSnap =
              await _firestore.collection('users').doc(authUser.uid).get();
          final uData = userSnap.data();
          if (uData != null) {
            final dbName = (uData['name'] ?? '').toString().trim();
            if (dbName.isNotEmpty) actorName = dbName;
          }
        } catch (_) {}
      }
      if (actorName.isEmpty) {
        actorName = (authUser?.email ?? '').trim().isNotEmpty
            ? authUser!.email!.split('@').first
            : 'Admin';
      }

      await _logsCol.add({
        'action': action,
        'category': category,
        'title': title,
        'description': description,
        'performedByUid': uid,
        'performedByName': actorName,
        if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
        if (metadata != null && metadata.isNotEmpty) 'metadata': metadata,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: ActivityLogService.log failed silently: $e');
    }
  }

  /// Paginated single-field query (`orderBy('createdAt', descending: true)`)
  /// requiring zero composite indexes.
  Future<ActivityLogPage> fetchPage({
    int pageSize = 50,
    DocumentSnapshot? startAfter,
  }) async {
    Query query =
        _logsCol.orderBy('createdAt', descending: true).limit(pageSize);
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.get();
    final entries = snapshot.docs
        .map(
          (doc) => ActivityLogEntry.fromMap(
            (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{},
            doc.id,
          ),
        )
        .toList();

    return ActivityLogPage(
      entries: entries,
      lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : startAfter,
      hasMore: snapshot.docs.length >= pageSize,
    );
  }
}
