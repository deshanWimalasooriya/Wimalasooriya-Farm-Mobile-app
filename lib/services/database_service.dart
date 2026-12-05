import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'activity_log_service.dart';
import 'auth_service.dart';
import '../models/farm_models.dart';

class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection references
  CollectionReference get usersCollection => _firestore.collection('users');
  CollectionReference get farmMetricsCollection => _firestore.collection('farm_metrics');
  CollectionReference get flockLedgerCollection => _firestore.collection('flock_ledger');
  CollectionReference get eggLogsCollection => _firestore.collection('egg_logs');
  CollectionReference get feedMedicineCollection => _firestore.collection('feed_medicine_logs');
  CollectionReference get financialLedgerCollection => _firestore.collection('financial_ledger');
  CollectionReference get workersCollection => _firestore.collection('workers');
  CollectionReference get laborGroupsCollection => _firestore.collection('labor_groups');
  CollectionReference get salaryPaymentsCollection => _firestore.collection('salary_payments');
  CollectionReference get dailyTasksCollection => _firestore.collection('daily_tasks');
  CollectionReference get bulkOrdersCollection => _firestore.collection('bulk_orders');
  CollectionReference get vehiclesCollection => _firestore.collection('vehicles');
  CollectionReference get vehicleGroupsCollection => _firestore.collection('vehicle_groups');
  CollectionReference get farmSettingsCollection => _firestore.collection('farm_settings');
  CollectionReference get ordersCollection => _firestore.collection('orders');
  CollectionReference get eggBagClaimsCollection => _firestore.collection('egg_bag_claims');
  CollectionReference get notificationsCollection => _firestore.collection('notifications');

  // ==================== USER PROFILE ====================
  Stream<AppUser> streamCurrentUser([String? uid]) {
    final activeUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (activeUid == null || activeUid.isEmpty) {
      return Stream.value(
        AppUser(
          uid: 'unauthenticated',
          name: 'Guest User',
          email: '',
          role: 'Customer',
        ),
      );
    }

    return usersCollection.doc(activeUid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return AppUser.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }

      final authUser = FirebaseAuth.instance.currentUser;
      if (authUser != null && authUser.email == 'deshanwimalasooriya000@gmail.com') {
        return AppUser(
          uid: activeUid,
          name: 'Deshan Wimalasooriya',
          email: 'deshanwimalasooriya000@gmail.com',
          role: 'Admin / Manager',
          phone: '+94 77 123 4567',
          nic: '199214502341',
          farmBranch: 'Main Farm — Kurunegala',
        );
      }

      return AppUser(
        uid: activeUid,
        name: authUser?.displayName ?? (authUser?.email != null ? authUser!.email!.split('@').first : 'Customer'),
        email: authUser?.email ?? '',
        role: 'Customer',
        phone: authUser?.phoneNumber ?? '',
      );
    });
  }

  Future<void> ensureAdminProfileSeeded({required String uid, String? email}) async {
    final adminEmail = email ?? 'deshanwimalasooriya000@gmail.com';
    final userDoc = await usersCollection.doc(uid).get();
    if (!userDoc.exists) {
      await usersCollection.doc(uid).set({
        'email': adminEmail,
        'name': 'Deshan Wimalasooriya',
        'role': 'Admin / Manager',
        'phone': '+94 77 123 4567',
        'nic': '199214502341',
        'farmBranch': 'Main Farm — Kurunegala',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    // Keep 'current_user' synced
    final currentDoc = await usersCollection.doc('current_user').get();
    if (!currentDoc.exists) {
      await usersCollection.doc('current_user').set({
        'email': adminEmail,
        'name': 'Deshan Wimalasooriya',
        'role': 'Admin / Manager',
        'phone': '+94 77 123 4567',
        'nic': '199214502341',
        'farmBranch': 'Main Farm — Kurunegala',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> updateUserProfile(AppUser user) async {
    await usersCollection.doc(user.uid).set(user.toMap(), SetOptions(merge: true));
  }

  // ==================== FARM METRICS ====================
  Stream<FarmMetrics> streamFarmMetrics() {
    return farmMetricsCollection.doc('current').snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return FarmMetrics.fromMap(doc.data() as Map<String, dynamic>);
      }
      return FarmMetrics(
        currentHenCount: 0,
        todayEggCount: 0,
        feedPacketStock: 0,
        unitEggPrice: 40.0,
      );
    });
  }

  Future<void> updateUnitEggPrice(double price) async {
    await farmMetricsCollection.doc('current').set({
      'unitEggPrice': price,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==================== FLOCK LEDGER ====================
  Future<String> recordFlockChange({
    required String action, // 'add' | 'remove'
    required int count,
    required String reason,
    required String loggedBy,
  }) async {
    final batch = _firestore.batch();
    final newEntryRef = flockLedgerCollection.doc();

    batch.set(newEntryRef, {
      'action': action,
      'count': count,
      'reason': reason,
      'timestamp': FieldValue.serverTimestamp(),
      'loggedBy': loggedBy,
    });

    final metricsDoc = farmMetricsCollection.doc('current');
    final delta = action == 'add' ? count : -count;
    batch.set(
      metricsDoc,
      {
        'currentHenCount': FieldValue.increment(delta),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
    unawaited(
      ActivityLogService.log(
        action: action == 'add' ? 'flock_added' : 'flock_removed',
        category: 'Flock',
        title: action == 'add' ? 'Flock Added' : 'Flock Reduced',
        description:
            '${action == 'add' ? '+' : '-'}$count hens ($reason)',
        targetId: newEntryRef.id,
        metadata: {'action': action, 'count': count, 'reason': reason},
        performedByNameOverride: loggedBy,
      ),
    );
    return newEntryRef.id;
  }

  Future<void> resetHenCountToZero({required String loggedBy}) async {
    final batch = _firestore.batch();
    final newEntryRef = flockLedgerCollection.doc();

    batch.set(newEntryRef, {
      'action': 'remove',
      'count': 0,
      'reason': 'Reset to 0',
      'timestamp': FieldValue.serverTimestamp(),
      'loggedBy': loggedBy,
    });

    final metricsDoc = farmMetricsCollection.doc('current');
    batch.set(
      metricsDoc,
      {
        'currentHenCount': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
    unawaited(
      ActivityLogService.log(
        action: 'flock_reset',
        category: 'Flock',
        title: 'Flock Count Reset to 0',
        description: 'Live flock count reset to 0',
        targetId: newEntryRef.id,
        performedByNameOverride: loggedBy,
      ),
    );
  }

  Stream<List<FlockLedgerEntry>> streamFlockLedger() {
    return flockLedgerCollection
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return FlockLedgerEntry.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // ==================== EGG LOGS & PRODUCTION ====================
  Stream<List<EggLogEntry>> streamEggLogs() {
    return eggLogsCollection
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return EggLogEntry.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // ==================== UNIFIED EGG INVENTORY (farm_metrics/inventory) ====================
  Stream<int> streamTotalEggs() {
    return farmMetricsCollection.doc('inventory').snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final val = data['totalEggs'] ?? data['todayEggCount'];
        if (val != null) {
          return (val as num).toInt();
        }
      }
      return 0;
    });
  }

  Future<void> ensureEggInventoryInitialized() async {
    try {
      final inventoryDocRef = farmMetricsCollection.doc('inventory');
      final invSnap = await inventoryDocRef.get();
      if (invSnap.exists && invSnap.data() != null) {
        final data = invSnap.data() as Map<String, dynamic>;
        if (data['totalEggs'] != null) {
          return; // Already initialized!
        }
      }

      int producedSum = 0;
      int soldSum = 0;

      final eggLogsSnap = await eggLogsCollection.get();
      for (final doc in eggLogsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        producedSum += (data['producedCount'] as num?)?.toInt() ?? 0;
        soldSum += (data['soldCount'] as num?)?.toInt() ?? 0;
      }

      int calculatedStock = producedSum - soldSum;

      // Fallback: check if 'current' document has todayEggCount
      if (calculatedStock <= 0) {
        final currentSnap = await farmMetricsCollection.doc('current').get();
        if (currentSnap.exists && currentSnap.data() != null) {
          final cData = currentSnap.data() as Map<String, dynamic>;
          final cEggs = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
          if (cEggs > 0) {
            calculatedStock = cEggs;
          }
        }
      }

      if (calculatedStock < 0) calculatedStock = 0;

      await inventoryDocRef.set({
        'totalEggs': calculatedStock,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await farmMetricsCollection.doc('current').set({
        'todayEggCount': calculatedStock,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('[DatabaseService] Initialized farm_metrics/inventory.totalEggs = $calculatedStock');
    } catch (e) {
      debugPrint('[DatabaseService] ensureEggInventoryInitialized notice: $e');
    }
  }

  dynamic _resolveEntryTimestamp(DateTime? entryDate) {
    final now = DateTime.now();
    if (entryDate == null ||
        (entryDate.year == now.year &&
         entryDate.month == now.month &&
         entryDate.day == now.day)) {
      return FieldValue.serverTimestamp();
    } else {
      final combined = DateTime(
        entryDate.year,
        entryDate.month,
        entryDate.day,
        now.hour,
        now.minute,
        now.second,
      );
      return Timestamp.fromDate(combined);
    }
  }

  Future<String> recordEggProduction({
    required int producedCount,
    required String loggedBy,
    DateTime? entryDate,
  }) async {
    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');
    final eggLogRef = eggLogsCollection.doc();
    final logTimestamp = _resolveEntryTimestamp(entryDate);

    await _firestore.runTransaction((transaction) async {
      final invSnap = await transaction.get(inventoryDocRef);
      int currentTotal = 0;
      if (invSnap.exists && invSnap.data() != null) {
        final data = invSnap.data() as Map<String, dynamic>;
        currentTotal = (data['totalEggs'] as num?)?.toInt() ?? 0;
      } else {
        final curSnap = await transaction.get(currentMetricsDocRef);
        if (curSnap.exists && curSnap.data() != null) {
          final cData = curSnap.data() as Map<String, dynamic>;
          currentTotal = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
        }
      }

      final newTotal = currentTotal + producedCount;

      transaction.set(
        inventoryDocRef,
        {
          'totalEggs': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        currentMetricsDocRef,
        {
          'todayEggCount': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(eggLogRef, {
        'type': 'production',
        'count': producedCount,
        'producedCount': producedCount,
        'soldCount': 0,
        'revenue': 0.0,
        'timestamp': logTimestamp,
        'loggedBy': loggedBy,
      });
    });

    unawaited(
      ActivityLogService.log(
        action: 'egg_yield_logged',
        category: 'Flock',
        title: 'Egg Yield Logged',
        description: 'Added $producedCount eggs to live inventory',
        targetId: eggLogRef.id,
        metadata: {'producedCount': producedCount},
        performedByNameOverride: loggedBy,
      ),
    );

    return eggLogRef.id;
  }

  Future<String> logEggReduction({
    required String reasonType, // 'home_usage' | 'breakage'
    required int count,
    String? notes,
    DateTime? entryDate,
    String? loggedBy,
  }) async {
    if (count <= 0) {
      throw Exception('Quantity must be greater than zero.');
    }
    if (reasonType != 'home_usage' && reasonType != 'breakage') {
      throw Exception('Invalid egg reduction reason: $reasonType');
    }

    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');
    final eggLogRef = eggLogsCollection.doc();
    final logTimestamp = _resolveEntryTimestamp(entryDate);
    final cleanNotes = notes?.trim() ?? '';
    final actor = (loggedBy != null && loggedBy.trim().isNotEmpty)
        ? loggedBy.trim()
        : (reasonType == 'home_usage' ? 'Home Usage' : 'Breaked Eggs');

    await _firestore.runTransaction((transaction) async {
      final invSnap = await transaction.get(inventoryDocRef);
      int currentTotal = 0;
      if (invSnap.exists && invSnap.data() != null) {
        final data = invSnap.data() as Map<String, dynamic>;
        currentTotal = (data['totalEggs'] as num?)?.toInt() ?? 0;
      } else {
        final curSnap = await transaction.get(currentMetricsDocRef);
        if (curSnap.exists && curSnap.data() != null) {
          final cData = curSnap.data() as Map<String, dynamic>;
          currentTotal = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
        }
      }

      if (currentTotal < count) {
        throw Exception(
          'Insufficient egg stock: only $currentTotal eggs available to deduct $count eggs.',
        );
      }

      final newTotal = (currentTotal - count) < 0 ? 0 : (currentTotal - count);

      transaction.set(
        inventoryDocRef,
        {
          'totalEggs': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        currentMetricsDocRef,
        {
          'todayEggCount': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(eggLogRef, {
        'type': reasonType,
        'count': count,
        'notes': cleanNotes,
        'producedCount': 0,
        'soldCount': 0,
        'brokenCount': reasonType == 'breakage' ? count : 0,
        'spoiledCount': 0,
        'homeUsageCount': reasonType == 'home_usage' ? count : 0,
        'revenue': 0.0,
        'timestamp': logTimestamp,
        'loggedBy': actor,
      });
    });

    unawaited(
      ActivityLogService.log(
        action: reasonType == 'home_usage'
            ? 'egg_home_usage_logged'
            : 'egg_breakage_logged',
        category: 'Flock',
        title: reasonType == 'home_usage'
            ? 'Home Egg Usage Logged'
            : 'Breaked Eggs Logged',
        description:
            'Deducted $count eggs (${reasonType == 'home_usage' ? 'Home Usage' : 'Breakage'})${cleanNotes.isNotEmpty ? ' — $cleanNotes' : ''}',
        targetId: eggLogRef.id,
        metadata: {
          'reasonType': reasonType,
          'count': count,
          if (cleanNotes.isNotEmpty) 'notes': cleanNotes,
        },
        performedByNameOverride: actor,
      ),
    );

    return eggLogRef.id;
  }

  Future<String> recordEggSale({
    required int count,
    required double unitPrice,
    required String loggedBy,
    DateTime? entryDate,
    String description = '',
  }) async {
    final trimmedDescription = description.trim();
    final double calculatedIncome = count * unitPrice;
    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');
    final financeRef = financialLedgerCollection.doc();
    final eggLogRef = eggLogsCollection.doc();
    final saleTimestamp = _resolveEntryTimestamp(entryDate);

    await _firestore.runTransaction((transaction) async {
      final invSnap = await transaction.get(inventoryDocRef);
      int currentTotal = 0;
      if (invSnap.exists && invSnap.data() != null) {
        final data = invSnap.data() as Map<String, dynamic>;
        currentTotal = (data['totalEggs'] as num?)?.toInt() ?? 0;
      } else {
        final curSnap = await transaction.get(currentMetricsDocRef);
        if (curSnap.exists && curSnap.data() != null) {
          final cData = curSnap.data() as Map<String, dynamic>;
          currentTotal = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
        }
      }

      final newTotal = (currentTotal - count) < 0 ? 0 : (currentTotal - count);

      transaction.set(
        inventoryDocRef,
        {
          'totalEggs': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        currentMetricsDocRef,
        {
          'todayEggCount': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(financeRef, {
        'type': 'income',
        'category': 'Eggs',
        'amount': calculatedIncome,
        'description': 'Egg Sales ($count eggs @ Rs. ${unitPrice.toStringAsFixed(2)})',
        if (trimmedDescription.isNotEmpty) 'saleDescription': trimmedDescription,
        'eggQuantity': count,
        'timestamp': saleTimestamp,
      });

      transaction.set(eggLogRef, {
        'producedCount': 0,
        'soldCount': count,
        'revenue': calculatedIncome,
        if (trimmedDescription.isNotEmpty) 'description': trimmedDescription,
        'timestamp': saleTimestamp,
        'loggedBy': loggedBy,
      });
    });

    unawaited(
      ActivityLogService.log(
        action: 'egg_sale_recorded',
        category: 'Finance',
        title: 'Egg Sale Recorded',
        description:
            'Sold $count eggs @ Rs. ${unitPrice.toStringAsFixed(2)} (Rs. ${calculatedIncome.toStringAsFixed(2)})${trimmedDescription.isNotEmpty ? ' — $trimmedDescription' : ''}',
        targetId: financeRef.id,
        metadata: {
          'count': count,
          'unitPrice': unitPrice,
          'amount': calculatedIncome,
          if (trimmedDescription.isNotEmpty)
            'saleDescription': trimmedDescription,
        },
        performedByNameOverride: loggedBy,
      ),
    );

    return financeRef.id;
  }

  // ==================== UNDO / REVERSAL TRANSACTIONS ====================
  Future<void> undoEggReductionLog(String logId, int count) async {
    await undoEggYieldLog(logId, count);
  }

  Future<void> undoEggYieldLog(String logId, int producedCount) async {
    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');
    final eggLogRef = eggLogsCollection.doc(logId);

    await _firestore.runTransaction((transaction) async {
      final invSnap = await transaction.get(inventoryDocRef);
      final logSnap = await transaction.get(eggLogRef);
      int currentTotal = 0;
      if (invSnap.exists && invSnap.data() != null) {
        final data = invSnap.data() as Map<String, dynamic>;
        currentTotal = (data['totalEggs'] as num?)?.toInt() ?? 0;
      } else {
        final curSnap = await transaction.get(currentMetricsDocRef);
        if (curSnap.exists && curSnap.data() != null) {
          final cData = curSnap.data() as Map<String, dynamic>;
          currentTotal = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
        }
      }

      int newTotal;
      if (logSnap.exists && logSnap.data() != null) {
        final logData = logSnap.data() as Map<String, dynamic>;
        final logType = logData['type']?.toString() ?? '';
        final logCount = (logData['count'] as num?)?.toInt() ?? producedCount;
        final logProd = (logData['producedCount'] as num?)?.toInt() ?? producedCount;
        final logSold = (logData['soldCount'] as num?)?.toInt() ?? 0;

        if (logType == 'home_usage' || logType == 'breakage' || logType == 'sale' || logSold > 0) {
          // Undoing a reduction or sale adds eggs back into stock
          newTotal = currentTotal + logCount;
        } else {
          // Undoing an egg production log deducts the produced eggs
          final deducted = logProd > 0 ? logProd : producedCount;
          newTotal = (currentTotal - deducted) < 0 ? 0 : (currentTotal - deducted);
        }
      } else {
        newTotal = (currentTotal - producedCount) < 0 ? 0 : (currentTotal - producedCount);
      }

      transaction.set(
        inventoryDocRef,
        {
          'totalEggs': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        currentMetricsDocRef,
        {
          'todayEggCount': newTotal,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.delete(eggLogRef);
    });

    unawaited(
      ActivityLogService.log(
        action: 'egg_log_undone',
        category: 'Flock',
        title: 'Egg Log Reversed (Undo)',
        description: 'Undid egg log entry ($producedCount eggs)',
        targetId: logId,
        metadata: {'logId': logId, 'count': producedCount},
      ),
    );
  }

  Future<void> undoFlockLog(String logId, {String? action, int? count}) async {
    final metricsDoc = farmMetricsCollection.doc('current');
    final flockLogRef = flockLedgerCollection.doc(logId);

    await _firestore.runTransaction((transaction) async {
      final flockSnap = await transaction.get(flockLogRef);
      String act = action ?? 'add';
      int cnt = count ?? 0;

      if (flockSnap.exists && flockSnap.data() != null) {
        final data = flockSnap.data() as Map<String, dynamic>;
        act = data['action']?.toString() ?? act;
        cnt = (data['count'] as num?)?.toInt() ?? cnt;
      }

      final metricsSnap = await transaction.get(metricsDoc);
      int currentHens = 0;
      if (metricsSnap.exists && metricsSnap.data() != null) {
        currentHens = (metricsSnap.data() as Map<String, dynamic>)['currentHenCount'] ?? 0;
      }

      // If original log was 'add', undoing subtracts count; if 'remove', undoing adds count back
      int newHenCount = act == 'add' ? (currentHens - cnt) : (currentHens + cnt);
      if (newHenCount < 0) newHenCount = 0;

      transaction.update(metricsDoc, {
        'currentHenCount': newHenCount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.delete(flockLogRef);
    });

    unawaited(
      ActivityLogService.log(
        action: 'flock_log_undone',
        category: 'Flock',
        title: 'Flock Entry Reversed (Undo)',
        description: 'Undid flock log entry (${action ?? 'entry'} ${count ?? 0} hens)',
        targetId: logId,
        metadata: {'logId': logId, 'action': ?action, 'count': ?count},
      ),
    );
  }

  Future<void> undoFinanceTransaction(String transactionId, {String? category, int? eggQuantity}) async {
    final financeDoc = financialLedgerCollection.doc(transactionId);
    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');

    await _firestore.runTransaction((transaction) async {
      final docSnap = await transaction.get(financeDoc);
      String cat = category ?? '';
      int eggsToRestore = eggQuantity ?? 0;

      if (docSnap.exists && docSnap.data() != null) {
        final data = docSnap.data() as Map<String, dynamic>;
        cat = data['category']?.toString() ?? cat;
        if (eggsToRestore <= 0) {
          eggsToRestore = (data['eggQuantity'] as num?)?.toInt() ?? 
                          (data['eggsSold'] as num?)?.toInt() ?? 0;
          if (eggsToRestore <= 0 && data['description'] != null) {
            final match = RegExp(r'\((\d+)\s+eggs').firstMatch(data['description'].toString());
            if (match != null) {
              eggsToRestore = int.tryParse(match.group(1)!) ?? 0;
            }
          }
        }
      }

      if (cat == 'Eggs' && eggsToRestore > 0) {
        final invSnap = await transaction.get(inventoryDocRef);
        int currentTotal = 0;
        if (invSnap.exists && invSnap.data() != null) {
          final data = invSnap.data() as Map<String, dynamic>;
          currentTotal = (data['totalEggs'] as num?)?.toInt() ?? 0;
        } else {
          final curSnap = await transaction.get(currentMetricsDocRef);
          if (curSnap.exists && curSnap.data() != null) {
            final cData = curSnap.data() as Map<String, dynamic>;
            currentTotal = (cData['todayEggCount'] as num?)?.toInt() ?? 0;
          }
        }

        final newTotal = currentTotal + eggsToRestore;

        transaction.set(
          inventoryDocRef,
          {
            'totalEggs': newTotal,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          currentMetricsDocRef,
          {
            'todayEggCount': newTotal,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      transaction.delete(financeDoc);
    });

    unawaited(
      ActivityLogService.log(
        action: 'finance_transaction_undone',
        category: 'Finance',
        title: 'Finance Transaction Undone',
        description:
            'Reversed ${category ?? 'Finance'} entry${eggQuantity != null && eggQuantity > 0 ? ' (restored $eggQuantity eggs)' : ''}',
        targetId: transactionId,
        metadata: {
          'transactionId': transactionId,
          'category': ?category,
          'eggQuantity': ?eggQuantity,
        },
      ),
    );
  }

  // ==================== FINANCIAL LEDGER ====================
  Stream<List<FinancialTransaction>> streamTransactions({String? category}) {
    Query query;
    if (category != null && category.isNotEmpty && category != 'All') {
      query = financialLedgerCollection.where('category', isEqualTo: category);
    } else {
      query = financialLedgerCollection.orderBy('timestamp', descending: true).limit(100);
    }
    return query.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return FinancialTransaction.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list.take(100).toList();
    });
  }

  Future<void> recordTransaction({
    required String type, // 'income' | 'expense'
    required String category,
    required double amount,
    required String description,
  }) async {
    final ref = await financialLedgerCollection.add({
      'type': type,
      'category': category,
      'amount': amount,
      'description': description,
      'timestamp': FieldValue.serverTimestamp(),
    });
    unawaited(
      ActivityLogService.log(
        action: 'finance_transaction_added',
        category: 'Finance',
        title: type == 'income' ? 'Income Recorded' : 'Expense Recorded',
        description: '$category: Rs. ${amount.toStringAsFixed(2)} — $description',
        targetId: ref.id,
        metadata: {'type': type, 'category': category, 'amount': amount},
      ),
    );
  }

  Future<void> recordMaintenanceExpense({
    required String title,
    required double cost,
    required String notes,
  }) async {
    final desc = notes.isNotEmpty ? '$title ($notes)' : title;
    final ref = await financialLedgerCollection.add({
      'type': 'expense',
      'category': 'Maintenance',
      'amount': cost,
      'description': desc,
      'timestamp': FieldValue.serverTimestamp(),
    });
    unawaited(
      ActivityLogService.log(
        action: 'maintenance_expense_recorded',
        category: 'Finance',
        title: 'Maintenance Expense Recorded',
        description: '$desc (Rs. ${cost.toStringAsFixed(2)})',
        targetId: ref.id,
        metadata: {'category': 'Maintenance', 'amount': cost},
      ),
    );
  }

  Future<void> recordFeedOrMedicine({
    required String type, // 'feed' | 'medicine'
    required int packetCount,
    required double totalCost,
    required String description,
  }) async {
    final batch = _firestore.batch();

    final logRef = feedMedicineCollection.doc();
    batch.set(logRef, {
      'type': type,
      'packetCount': packetCount,
      'totalCost': totalCost,
      'description': description,
      'timestamp': FieldValue.serverTimestamp(),
    });

    final financeRef = financialLedgerCollection.doc();
    batch.set(financeRef, {
      'type': 'expense',
      'category': 'Food & Meds',
      'amount': totalCost,
      'description': type == 'feed'
          ? 'Feed Purchase ($packetCount packets — $description)'
          : 'Vet Medicine ($description)',
      'timestamp': FieldValue.serverTimestamp(),
    });

    if (type == 'feed' && packetCount > 0) {
      final metricsDoc = farmMetricsCollection.doc('current');
      batch.set(
        metricsDoc,
        {
          'feedPacketStock': FieldValue.increment(packetCount),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
    unawaited(
      ActivityLogService.log(
        action: 'feed_medicine_recorded',
        category: 'Finance',
        title: type == 'feed' ? 'Feed Purchase Recorded' : 'Medicine Purchase Recorded',
        description:
            '$description • Rs. ${totalCost.toStringAsFixed(2)}${packetCount > 0 ? ' ($packetCount packets)' : ''}',
        targetId: financeRef.id,
        metadata: {'type': type, 'packetCount': packetCount, 'amount': totalCost},
      ),
    );
  }

  Future<void> recordSalaryPayment({
    required String workerId,
    required String workerName,
    required double amount,
    required String monthYear,
    required String note,
  }) async {
    final batch = _firestore.batch();

    final salaryRef = salaryPaymentsCollection.doc();
    batch.set(salaryRef, {
      'workerId': workerId,
      'workerName': workerName,
      'amount': amount,
      'monthYear': monthYear,
      'note': note,
      'timestamp': FieldValue.serverTimestamp(),
    });

    final financeRef = financialLedgerCollection.doc();
    batch.set(financeRef, {
      'type': 'expense',
      'category': 'Salary Payments',
      'amount': amount,
      'description': note.isNotEmpty
          ? 'Salary: $workerName ($monthYear) — $note'
          : 'Salary: $workerName ($monthYear)',
      'timestamp': FieldValue.serverTimestamp(),
    });

    final workerRef = workersCollection.doc(workerId);
    batch.set(
      workerRef,
      {'lastPaidMonth': monthYear},
      SetOptions(merge: true),
    );

    await batch.commit();
    unawaited(
      ActivityLogService.log(
        action: 'salary_paid',
        category: 'Finance',
        title: 'Salary Payment Recorded',
        description: 'Paid $workerName Rs. ${amount.toStringAsFixed(2)} for $monthYear',
        targetId: salaryRef.id,
        metadata: {'workerId': workerId, 'amount': amount, 'monthYear': monthYear},
      ),
    );
  }

  Future<void> paySalary({
    required Worker worker,
    required String monthYear,
    String note = '',
  }) async {
    await recordSalaryPayment(
      workerId: worker.workerId,
      workerName: worker.name,
      amount: worker.monthlySalary,
      monthYear: monthYear,
      note: note,
    );
  }

  // ==================== DAILY TASKS ====================
  Stream<List<DailyTask>> streamDailyTasks() {
    return dailyTasksCollection
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return DailyTask.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> addNewTask(String title) async {
    final now = DateTime.now();
    final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await dailyTasksCollection.add({
      'title': title,
      'isCompleted': false,
      'date': dateStr,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteTask(String taskId) async {
    await dailyTasksCollection.doc(taskId).delete();
  }

  Future<void> toggleTaskCompletion(String taskId, bool isCompleted) async {
    await dailyTasksCollection.doc(taskId).update({
      'isCompleted': isCompleted,
    });
  }

  // ==================== WORKERS & LABOR GROUPS ====================
  Stream<List<Worker>> streamWorkers() {
    return workersCollection
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Worker.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> addWorker(Worker worker) async {
    await workersCollection.doc(worker.workerId).set(worker.toMap());
  }

  // Safe Employee Account Creation via Secondary Firebase App
  Future<Map<String, String>> createEmployeeWithAuth({
    required String name,
    required String email,
    required String role,
    required String phone,
    required String nic,
    int age = 28,
    required double monthlySalary,
    String? groupId,
    String? groupName,
    String? qrPayload,
    String? workerId,
    String? initialPassword,
  }) async {
    return AuthService().createEmployeeWithAuth(
      name: name,
      email: email,
      role: role,
      phone: phone,
      nic: nic,
      age: age,
      monthlySalary: monthlySalary,
      groupId: groupId,
      groupName: groupName,
      qrPayload: qrPayload,
      workerId: workerId,
      initialPassword: initialPassword,
    );
  }

  Future<void> deleteWorker(String workerId) async {
    final batch = _firestore.batch();
    batch.delete(workersCollection.doc(workerId));

    // Also remove from any labor groups
    final groupsSnap = await laborGroupsCollection.get();
    for (final doc in groupsSnap.docs) {
      final members = List<String>.from((doc.data() as Map)['memberWorkerIds'] ?? []);
      if (members.contains(workerId)) {
        members.remove(workerId);
        batch.update(doc.reference, {'memberWorkerIds': members});
      }
    }

    await batch.commit();
  }

  Stream<List<LaborGroup>> streamLaborGroups() {
    return laborGroupsCollection
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return LaborGroup.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> createLaborGroup(LaborGroup group) async {
    await laborGroupsCollection.doc(group.id).set(group.toMap());
  }

  Future<void> deleteLaborGroup(String groupId) async {
    final batch = _firestore.batch();
    batch.delete(laborGroupsCollection.doc(groupId));

    // Clear groupId on assigned workers
    final workersSnap = await workersCollection.where('groupId', isEqualTo: groupId).get();
    for (final doc in workersSnap.docs) {
      batch.update(doc.reference, {'groupId': null, 'groupName': null});
    }

    await batch.commit();
  }

  Future<void> assignWorkerToGroup({
    required String workerId,
    required String groupId,
    required String groupName,
  }) async {
    final batch = _firestore.batch();

    // 1. Update worker document
    final workerRef = workersCollection.doc(workerId);
    batch.update(workerRef, {
      'groupId': groupId,
      'groupName': groupName,
    });

    // 2. Add worker to group's memberWorkerIds list
    final groupRef = laborGroupsCollection.doc(groupId);
    batch.update(groupRef, {
      'memberWorkerIds': FieldValue.arrayUnion([workerId]),
    });

    await batch.commit();
  }

  Future<void> removeWorkerFromGroup({
    required String workerId,
    required String groupId,
  }) async {
    final batch = _firestore.batch();

    // 1. Clear worker's group
    final workerRef = workersCollection.doc(workerId);
    batch.update(workerRef, {
      'groupId': null,
      'groupName': null,
    });

    // 2. Remove from group's member list
    final groupRef = laborGroupsCollection.doc(groupId);
    batch.update(groupRef, {
      'memberWorkerIds': FieldValue.arrayRemove([workerId]),
    });

    await batch.commit();
  }

  // ==================== DYNAMIC ROLES ====================
  Stream<List<String>> streamRoles() {
    return farmMetricsCollection.doc('roles').snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        final raw = (doc.data() as Map)['roles'];
        if (raw is List) {
          final list = raw.map((e) => e.toString()).toList();
          if (list.isNotEmpty) return list;
        }
      }
      return ['Manager', 'Supervisor', 'Collector', 'Driver'];
    });
  }

  Future<void> addRole(String newRole) async {
    final cleanRole = newRole.trim();
    if (cleanRole.isEmpty) return;
    await farmMetricsCollection.doc('roles').set({
      'roles': FieldValue.arrayUnion([cleanRole]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==================== PASSWORD LIFECYCLE ====================
  Future<void> updateUserPassword({
    required String uid,
    required String newPassword,
    required bool isAdminReset,
  }) async {
    final Map<String, dynamic> updateData = {
      'hasChangedPassword': !isAdminReset,
      'visiblePassword': isAdminReset ? newPassword : null,
      'passwordUpdatedAt': FieldValue.serverTimestamp(),
    };

    await usersCollection.doc(uid).set(updateData, SetOptions(merge: true));
    await usersCollection.doc('current_user').set(updateData, SetOptions(merge: true));
  }

  Future<void> updateWorkerPassword({
    required String workerId,
    required String newPassword,
    required bool isAdminReset,
  }) async {
    final Map<String, dynamic> updateData = {
      'hasChangedPassword': !isAdminReset,
      'visiblePassword': isAdminReset ? newPassword : null,
      'passwordUpdatedAt': FieldValue.serverTimestamp(),
    };

    await workersCollection.doc(workerId).set(updateData, SetOptions(merge: true));
  }

  // ==================== BULK ORDERS & VEHICLES ====================
  Stream<List<BulkOrder>> streamBulkOrders() {
    return bulkOrdersCollection.orderBy('createdAt', descending: true).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return BulkOrder.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    await bulkOrdersCollection.doc(orderId).update({
      'status': newStatus,
    });
  }

  // ==================== VEHICLES & COMPLIANCE ====================
  Stream<List<Vehicle>> streamVehicles() {
    return vehiclesCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Vehicle.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> addVehicle(Vehicle vehicle) async {
    await vehiclesCollection.doc(vehicle.vehicleId).set(vehicle.toMap());
  }

  Future<void> updateVehicle(Vehicle vehicle) async {
    await vehiclesCollection.doc(vehicle.vehicleId).set(vehicle.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteVehicle(String vehicleId) async {
    await vehiclesCollection.doc(vehicleId).delete();
  }

  Stream<List<VehicleGroup>> streamVehicleGroups() {
    return vehicleGroupsCollection
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return VehicleGroup.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> createVehicleGroup(VehicleGroup group) async {
    await vehicleGroupsCollection.doc(group.id).set(group.toMap());
  }

  Future<void> deleteVehicleGroup(String groupId) async {
    final batch = _firestore.batch();
    batch.delete(vehicleGroupsCollection.doc(groupId));

    // Clear groupId on vehicles
    final vehiclesSnap = await vehiclesCollection.where('groupId', isEqualTo: groupId).get();
    for (final doc in vehiclesSnap.docs) {
      batch.update(doc.reference, {'groupId': null, 'groupName': null});
    }

    await batch.commit();
  }

  Future<void> assignVehicleToGroup({
    required String vehicleId,
    required String groupId,
    required String groupName,
  }) async {
    final batch = _firestore.batch();

    final vehicleRef = vehiclesCollection.doc(vehicleId);
    batch.update(vehicleRef, {
      'groupId': groupId,
      'groupName': groupName,
    });

    final groupRef = vehicleGroupsCollection.doc(groupId);
    batch.update(groupRef, {
      'vehicleIds': FieldValue.arrayUnion([vehicleId]),
    });

    await batch.commit();
  }

  Future<void> removeVehicleFromGroup({
    required String vehicleId,
    required String groupId,
  }) async {
    final batch = _firestore.batch();

    final vehicleRef = vehiclesCollection.doc(vehicleId);
    batch.update(vehicleRef, {
      'groupId': null,
      'groupName': null,
    });

    final groupRef = vehicleGroupsCollection.doc(groupId);
    batch.update(groupRef, {
      'vehicleIds': FieldValue.arrayRemove([vehicleId]),
    });

    await batch.commit();
  }

  // ==================== VEHICLE MAINTENANCE (DUAL WRITE) ====================
  Future<void> recordVehicleMaintenance({
    required VehicleMaintenanceLog log,
  }) async {
    final batch = _firestore.batch();

    // 1. Write to general financial_ledger
    final financeRef = financialLedgerCollection.doc();
    batch.set(financeRef, {
      'type': 'expense',
      'category': 'Maintenance',
      'amount': log.cost,
      'description': log.regNumber.isNotEmpty
          ? 'Vehicle Maintenance (${log.regNumber}) — ${log.description}'
          : 'Farm Maintenance — ${log.description}',
      'vehicleId': log.vehicleId,
      'regNumber': log.regNumber,
      'driverId': log.driverId,
      'driverName': log.driverName,
      'odometer': log.odometer,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // 2. Write to vehicle's specific maintenance_history subcollection
    if (log.vehicleId.isNotEmpty) {
      final logRef = vehiclesCollection.doc(log.vehicleId).collection('maintenance_history').doc();
      batch.set(logRef, log.toMap());
    }

    await batch.commit();
    unawaited(
      ActivityLogService.log(
        action: 'vehicle_maintenance_recorded',
        category: 'Finance',
        title: 'Vehicle Maintenance Recorded',
        description:
            '${log.regNumber.isNotEmpty ? '${log.regNumber}: ' : ''}${log.description} (Rs. ${log.cost.toStringAsFixed(2)})',
        targetId: financeRef.id,
        metadata: {'vehicleId': log.vehicleId, 'cost': log.cost},
      ),
    );
  }

  Stream<List<VehicleMaintenanceLog>> streamVehicleMaintenance(String vehicleId) {
    return vehiclesCollection
        .doc(vehicleId)
        .collection('maintenance_history')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return VehicleMaintenanceLog.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }

  // ==================== FARM SETTINGS ====================
  Stream<FarmSettings> streamFarmSettings() {
    return farmSettingsCollection.doc('main_settings').snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return FarmSettings.fromMap(doc.data() as Map<String, dynamic>);
      }
      return FarmSettings();
    });
  }

  Future<void> saveFarmSettings(FarmSettings settings) async {
    await farmSettingsCollection.doc('main_settings').set(settings.toMap(), SetOptions(merge: true));
    // Also keep unitEggPrice synced in farmMetricsCollection current doc
    await farmMetricsCollection.doc('current').set({
      'unitEggPrice': settings.unitEggPrice,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    unawaited(
      ActivityLogService.log(
        action: 'farm_settings_updated',
        category: 'Settings',
        title: 'Farm Settings Updated',
        description:
            'Egg Price: Rs. ${settings.unitEggPrice.toStringAsFixed(2)} • Max Capacity: ${settings.maxHenCapacity} hens',
        targetId: 'main_settings',
        metadata: {
          'unitEggPrice': settings.unitEggPrice,
          'maxHenCapacity': settings.maxHenCapacity,
        },
      ),
    );
  }

  // ==================== DANGER ZONE / ADMIN OPERATIONS ====================
  Future<void> clearAllDailyTasks() async {
    final snapshot = await dailyTasksCollection.get();
    final docs = snapshot.docs;
    for (var i = 0; i < docs.length; i += 400) {
      final end = (i + 400 < docs.length) ? i + 400 : docs.length;
      final batch = _firestore.batch();
      for (var j = i; j < end; j++) {
        batch.delete(docs[j].reference);
      }
      await batch.commit();
    }
  }

  Future<void> factoryResetDatabase() async {
    // List of farm operational collections to completely clear.
    // CRITICAL: NEVER delete the 'users' collection or Admin profile!
    final collectionsToClear = [
      flockLedgerCollection,
      eggLogsCollection,
      feedMedicineCollection,
      financialLedgerCollection,
      workersCollection,
      laborGroupsCollection,
      salaryPaymentsCollection,
      dailyTasksCollection,
      bulkOrdersCollection,
      vehiclesCollection,
      vehicleGroupsCollection,
      ordersCollection,
      notificationsCollection,
    ];

    for (final col in collectionsToClear) {
      final snapshot = await col.get();
      final docs = snapshot.docs;
      for (var i = 0; i < docs.length; i += 400) {
        final end = (i + 400 < docs.length) ? i + 400 : docs.length;
        final batch = _firestore.batch();
        for (var j = i; j < end; j++) {
          batch.delete(docs[j].reference);
        }
        await batch.commit();
      }
    }

    // Reset farm metrics to zero state
    await farmMetricsCollection.doc('current').set({
      'currentHenCount': 0,
      'todayEggCount': 0,
      'feedPacketStock': 0,
      'unitEggPrice': 40.0,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await farmMetricsCollection.doc('inventory').set({
      'totalEggs': 0,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==================== CUSTOMER & LOGISTICS ORDERS ====================
  Future<void> placeCustomerOrder(CustomerOrder order) async {
    final docRef = ordersCollection.doc(order.orderId.isNotEmpty ? order.orderId : null);
    final finalOrderId = docRef.id;
    final orderToSave = order.orderId.isEmpty ? order.copyWith(orderId: finalOrderId) : order;
    await docRef.set(orderToSave.toMap());

    // Task 4: Write real notification for Admin
    try {
      final senderTitle = orderToSave.shopName.isNotEmpty ? orderToSave.shopName : orderToSave.customerName;
      await notificationsCollection.add({
        'recipientId': 'admin',
        'title': 'New Bulk Order Received',
        'message': '$senderTitle placed an order for ${orderToSave.quantity} eggs.',
        'orderId': finalOrderId,
        'type': 'order_placed',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating admin notification: $e');
    }
  }

  Stream<List<CustomerOrder>> streamCustomerOrders(String customerId) {
    return ordersCollection
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return CustomerOrder.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<CustomerOrder>> streamAllOrders() {
    return ordersCollection.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return CustomerOrder.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Future<void> updateCustomerOrderStatus(String orderId, String newStatus) async {
    await ordersCollection.doc(orderId).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> acceptCustomerOrder(CustomerOrder order) async {
    await ordersCollection.doc(order.orderId).set({
      'status': 'Accepted',
      'acceptedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Task 3: Write notification to customer
    try {
      final shortId = order.orderId.length > 8 ? order.orderId.substring(0, 8) : order.orderId;
      await notificationsCollection.add({
        'recipientId': order.customerId,
        'title': 'Order Accepted!',
        'message': 'Your order #$shortId for ${order.quantity} eggs has been accepted by Wimalasooriya Farms.',
        'orderId': order.orderId,
        'type': 'order_accepted',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating customer acceptance notification: $e');
    }
  }

  Future<void> rejectCustomerOrder(CustomerOrder order, [String? reason]) async {
    await ordersCollection.doc(order.orderId).set({
      'status': 'Rejected',
      'rejectedAt': FieldValue.serverTimestamp(),
      if (reason != null && reason.isNotEmpty) 'rejectionReason': reason,
    }, SetOptions(merge: true));

    try {
      final shortId = order.orderId.length > 8 ? order.orderId.substring(0, 8) : order.orderId;
      await notificationsCollection.add({
        'recipientId': order.customerId,
        'title': 'Order Update',
        'message': 'Your order #$shortId could not be fulfilled at this time${reason != null && reason.isNotEmpty ? ": $reason" : "."}',
        'orderId': order.orderId,
        'type': 'order_rejected',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating customer rejection notification: $e');
    }
  }

  Future<void> dispatchCustomerOrder(CustomerOrder order) async {
    await ordersCollection.doc(order.orderId).set({
      'status': 'Dispatched',
      'dispatchedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    try {
      final shortId = order.orderId.length > 8 ? order.orderId.substring(0, 8) : order.orderId;
      await notificationsCollection.add({
        'recipientId': order.customerId,
        'title': 'Order Dispatched!',
        'message': 'Your order #$shortId for ${order.quantity} eggs has been dispatched and is on the way.',
        'orderId': order.orderId,
        'type': 'order_dispatched',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating customer dispatch notification: $e');
    }
  }

  Future<void> deliverCustomerOrder(CustomerOrder order) async {
    final orderRef = ordersCollection.doc(order.orderId);
    final customerRef =
        order.customerId.isNotEmpty ? usersCollection.doc(order.customerId) : null;

    int earnedBagEggsCredited = 0;

    await _firestore.runTransaction((transaction) async {
      final orderSnap = await transaction.get(orderRef);
      DocumentSnapshot? customerSnap;
      if (customerRef != null) {
        customerSnap = await transaction.get(customerRef);
      }

      final orderData = orderSnap.exists && orderSnap.data() != null
          ? orderSnap.data() as Map<String, dynamic>
          : <String, dynamic>{};

      final alreadyCredited = (orderData['loyaltyCredited'] as bool?) == true;
      final eggCount = (orderData['quantity'] as num?)?.toInt() ?? order.quantity;

      if (!alreadyCredited &&
          customerRef != null &&
          customerSnap != null &&
          customerSnap.exists &&
          eggCount > 0) {
        final customerData = customerSnap.data() != null
            ? customerSnap.data() as Map<String, dynamic>
            : <String, dynamic>{};

        final currentPoints = (customerData['loyaltyPoints'] as num?)?.toInt() ?? 0;
        final currentLifetime =
            (customerData['lifetimeEggsPurchased'] as num?)?.toInt() ?? 0;
        final currentCarryOver =
            (customerData['eggBagCarryOver'] as num?)?.toInt() ?? 0;
        final currentEggBagBalance =
            (customerData['eggBagBalance'] as num?)?.toInt() ?? 0;

        final newLifetime = currentLifetime + eggCount;
        final newPoints = currentPoints + eggCount;
        final newTier = calculateLoyaltyTier(newLifetime);
        final delta = computeEggBagDelta(
          currentCarryOver: currentCarryOver,
          purchasedEggs: eggCount,
        );
        earnedBagEggsCredited = delta.earnedBagEggs;
        final newEggBagBalance = currentEggBagBalance + delta.earnedBagEggs;

        transaction.set(
          customerRef,
          {
            'loyaltyPoints': newPoints,
            'lifetimeEggsPurchased': newLifetime,
            'loyaltyTier': newTier,
            'eggBagBalance': newEggBagBalance,
            'eggBagCarryOver': delta.newCarryOver,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          orderRef,
          {
            'status': 'Delivered',
            'deliveredAt': FieldValue.serverTimestamp(),
            'loyaltyCredited': true,
            'earnedBagEggs': delta.earnedBagEggs,
          },
          SetOptions(merge: true),
        );
      } else {
        transaction.set(
          orderRef,
          {
            'status': 'Delivered',
            'deliveredAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
    });

    try {
      final shortId = order.orderId.length > 8 ? order.orderId.substring(0, 8) : order.orderId;
      final bagSuffix = earnedBagEggsCredited > 0
          ? ' You earned $earnedBagEggsCredited free Egg Bag egg${earnedBagEggsCredited == 1 ? '' : 's'}!'
          : '';
      await notificationsCollection.add({
        'recipientId': order.customerId,
        'title': 'Order Delivered!',
        'message':
            'Your order #$shortId for ${order.quantity} eggs has been delivered successfully.$bagSuffix',
        'orderId': order.orderId,
        'type': 'order_delivered',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating customer delivery notification: $e');
    }

    unawaited(
      ActivityLogService.log(
        action: 'order_delivered',
        category: 'Orders',
        title: 'Order Delivered',
        description:
            'Delivered ${order.quantity} eggs to ${order.shopName.isNotEmpty ? order.shopName : order.customerName}${earnedBagEggsCredited > 0 ? ' (+$earnedBagEggsCredited Bag Eggs credited)' : ''}',
        targetId: order.orderId,
        metadata: {
          'orderId': order.orderId,
          'customerId': order.customerId,
          'quantity': order.quantity,
          'earnedBagEggs': earnedBagEggsCredited,
        },
      ),
    );
  }

  // ==================== EGG BAG CLAIMS (LOYALTY REWARDS) ====================
  Stream<List<EggBagClaim>> streamEggBagClaims() {
    return eggBagClaimsCollection.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return EggBagClaim.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        if (a.isPending != b.isPending) {
          return a.isPending ? -1 : 1;
        }
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<EggBagClaim>> streamCustomerEggBagClaims(String customerId) {
    if (customerId.isEmpty) return Stream.value([]);
    return eggBagClaimsCollection
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return EggBagClaim.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Future<void> fulfillEggBagClaim({
    required EggBagClaim claim,
    bool deductFromInventory = true,
  }) async {
    final claimRef = eggBagClaimsCollection.doc(claim.claimId);
    final inventoryDocRef = farmMetricsCollection.doc('inventory');
    final currentMetricsDocRef = farmMetricsCollection.doc('current');

    await _firestore.runTransaction((transaction) async {
      final claimSnap = await transaction.get(claimRef);
      if (!claimSnap.exists || claimSnap.data() == null) {
        throw Exception('Egg Bag claim record does not exist.');
      }

      final claimData = claimSnap.data() as Map<String, dynamic>;
      final statusStr = (claimData['status'] ?? 'pending').toString().toLowerCase();
      if (statusStr != 'pending') {
        throw Exception('This Egg Bag claim has already been fulfilled.');
      }

      final claimedCount =
          (claimData['claimedCount'] as num?)?.toInt() ?? claim.claimedCount;
      final customerId =
          (claimData['customerId'] ?? claim.customerId).toString();
      final totalClaimedRecorded =
          (claimData['totalClaimedRecorded'] ?? false) as bool;

      int currentTotalEggs = 0;
      if (deductFromInventory && claimedCount > 0) {
        final invSnap = await transaction.get(inventoryDocRef);
        if (invSnap.exists && invSnap.data() != null) {
          currentTotalEggs =
              ((invSnap.data() as Map<String, dynamic>)['totalEggs'] as num?)
                      ?.toInt() ??
                  0;
        } else {
          final curSnap = await transaction.get(currentMetricsDocRef);
          if (curSnap.exists && curSnap.data() != null) {
            currentTotalEggs =
                ((curSnap.data() as Map<String, dynamic>)['todayEggCount']
                            as num?)
                        ?.toInt() ??
                    0;
          }
        }
        if (currentTotalEggs < claimedCount) {
          throw Exception(
            'Insufficient egg stock ($currentTotalEggs available) to deduct $claimedCount free eggs.',
          );
        }
      }

      DocumentSnapshot? customerSnap;
      if (!totalClaimedRecorded && customerId.isNotEmpty && claimedCount > 0) {
        customerSnap = await transaction.get(usersCollection.doc(customerId));
      }

      transaction.set(
        claimRef,
        {
          'status': 'fulfilled',
          'fulfilledAt': FieldValue.serverTimestamp(),
          'deductedFromInventory': deductFromInventory && claimedCount > 0,
          'totalClaimedRecorded': true,
        },
        SetOptions(merge: true),
      );

      if (deductFromInventory && claimedCount > 0) {
        final newTotal = currentTotalEggs - claimedCount;
        transaction.set(
          inventoryDocRef,
          {
            'totalEggs': newTotal,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        transaction.set(
          currentMetricsDocRef,
          {
            'todayEggCount': newTotal,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      if (!totalClaimedRecorded &&
          customerSnap != null &&
          customerSnap.exists &&
          customerSnap.data() != null &&
          claimedCount > 0) {
        final cData = customerSnap.data() as Map<String, dynamic>;
        final prevClaimed =
            (cData['totalEggBagClaimed'] as num?)?.toInt() ?? 0;
        transaction.set(
          usersCollection.doc(customerId),
          {
            'totalEggBagClaimed': prevClaimed + claimedCount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
    });

    if (claim.customerId.isNotEmpty) {
      try {
        await notificationsCollection.add({
          'recipientId': claim.customerId,
          'title': 'Egg Bag Claim Fulfilled!',
          'message':
              'Your claim for ${claim.claimedCount} free egg${claim.claimedCount == 1 ? '' : 's'} has been fulfilled.',
          'type': 'egg_bag_fulfilled',
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Notice: Error creating Egg Bag claim notification: $e');
      }
    }

    unawaited(
      ActivityLogService.log(
        action: 'egg_bag_claim_fulfilled',
        category: 'Loyalty',
        title: 'Egg Bag Claim Fulfilled',
        description:
            'Fulfilled ${claim.claimedCount} free eggs for ${claim.customerName}${deductFromInventory ? ' (deducted from stock)' : ''}',
        targetId: claim.claimId,
        metadata: {
          'claimId': claim.claimId,
          'customerId': claim.customerId,
          'claimedCount': claim.claimedCount,
          'deductedFromInventory': deductFromInventory,
        },
      ),
    );
  }

  Future<String> remakeCustomerOrder({
    required CustomerOrder previousOrder,
    required double currentUnitPrice,
  }) async {
    final docRef = ordersCollection.doc();
    final newOrderId = docRef.id;
    final total = previousOrder.quantity * currentUnitPrice;

    final newOrder = CustomerOrder(
      orderId: newOrderId,
      customerId: previousOrder.customerId,
      customerName: previousOrder.customerName,
      customerPhone: previousOrder.customerPhone,
      shopName: previousOrder.shopName,
      shopAddress: previousOrder.shopAddress,
      latitude: previousOrder.latitude,
      longitude: previousOrder.longitude,
      quantity: previousOrder.quantity,
      unitPrice: currentUnitPrice,
      totalPrice: total,
      status: 'Pending',
      timestamp: DateTime.now(),
    );

    await docRef.set(newOrder.toMap());

    try {
      final senderTitle = newOrder.shopName.isNotEmpty ? newOrder.shopName : newOrder.customerName;
      await notificationsCollection.add({
        'recipientId': 'admin',
        'title': 'Re-Order Received',
        'message': '$senderTitle re-ordered ${newOrder.quantity} eggs.',
        'orderId': newOrderId,
        'type': 'order_placed',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notice: Error creating admin notification for re-order: $e');
    }

    return newOrderId;
  }

  Future<void> cancelCustomerOrder(String orderId) async {
    await updateCustomerOrderStatus(orderId, 'Cancelled');
  }

  Future<void> updateUserShopLocation({
    required String uid,
    required String shopName,
    required String shopAddress,
    required double latitude,
    required double longitude,
  }) async {
    await usersCollection.doc(uid).set({
      'shopName': shopName.trim(),
      'shopAddress': shopAddress.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==================== REGISTERED SHOPS ====================
  Stream<List<AppUser>> streamCustomerShops() {
    return usersCollection
        .where('role', isEqualTo: 'Customer')
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return AppUser.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => a.shopNameOrName.toLowerCase().compareTo(b.shopNameOrName.toLowerCase()));
      return list;
    });
  }

  // ==================== NOTIFICATIONS ====================
  Stream<List<FarmNotification>> streamAdminNotifications() {
    return notificationsCollection
        .where('recipientId', isEqualTo: 'admin')
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return FarmNotification.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<FarmNotification>> streamCustomerNotifications(String customerId) {
    if (customerId.isEmpty) return Stream.value([]);
    return notificationsCollection
        .where('recipientId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return FarmNotification.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    await notificationsCollection.doc(notificationId).set({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> markAllNotificationsAsRead(String recipientId) async {
    final snapshot = await notificationsCollection
        .where('recipientId', isEqualTo: recipientId)
        .where('isRead', isEqualTo: false)
        .get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true, 'readAt': FieldValue.serverTimestamp()});
    }
    await batch.commit();
  }

  // ==================== FOOD & MEDS CATALOG ====================
  Stream<Map<String, List<CatalogItem>>> streamCatalogs() {
    return farmSettingsCollection.doc('catalogs').snapshots().map((doc) {
      final defaultFeeds = [
        CatalogItem(name: 'Layer Mash - High Calcium', description: 'Optimal nutrition for egg-laying hens'),
        CatalogItem(name: 'Grower Mash', description: 'Balanced growth feed for pullets'),
        CatalogItem(name: 'Chick Starter', description: 'High protein starter crumbs for chicks'),
        CatalogItem(name: 'Broiler Finisher', description: 'Energy dense feed for mature flock'),
      ];
      final defaultMeds = [
        CatalogItem(name: 'Multivitamin ADE', description: 'Stress-relief and immunity booster'),
        CatalogItem(name: 'Electrolytes Soluble Powder', description: 'Hydration and heat stress prevention'),
        CatalogItem(name: 'Newcastle Vaccine (LaSota)', description: 'ND viral protection via drinking water'),
        CatalogItem(name: 'Gumboro (IBD) Vaccine', description: 'Infectious bursal disease protection'),
        CatalogItem(name: 'Antibiotic Oxytetracycline', description: 'Broad-spectrum bacterial treatment'),
      ];

      if (!doc.exists || doc.data() == null) {
        return {
          'feed': defaultFeeds,
          'medicine': defaultMeds,
        };
      }

      final data = doc.data() as Map<String, dynamic>;
      final rawFeeds = data['feedItems'] as List<dynamic>? ?? [];
      final rawMeds = data['medicineItems'] as List<dynamic>? ?? [];

      final feedList = rawFeeds.map((e) => CatalogItem.fromMap(Map<String, dynamic>.from(e as Map))).toList();
      final medList = rawMeds.map((e) => CatalogItem.fromMap(Map<String, dynamic>.from(e as Map))).toList();

      return {
        'feed': feedList.isNotEmpty ? feedList : defaultFeeds,
        'medicine': medList.isNotEmpty ? medList : defaultMeds,
      };
    });
  }

  Future<void> addCatalogItem({
    required String type, // 'feed' | 'medicine'
    required String name,
    required String description,
  }) async {
    final docRef = farmSettingsCollection.doc('catalogs');
    final doc = await docRef.get();
    final key = type.toLowerCase() == 'feed' ? 'feedItems' : 'medicineItems';

    final newItem = {'name': name.trim(), 'description': description.trim()};

    if (!doc.exists) {
      await docRef.set({
        key: [newItem],
      }, SetOptions(merge: true));
    } else {
      await docRef.update({
        key: FieldValue.arrayUnion([newItem]),
      });
    }
  }
}
