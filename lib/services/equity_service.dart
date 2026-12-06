import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../firebase_options.dart';
import '../models/equity_models.dart';
import 'activity_log_service.dart';

class EquityService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get equityDocRef =>
      _firestore.collection('farm_settings').doc('equity');

  DocumentReference<Map<String, dynamic>> get shareholderSummaryRef =>
      _firestore.collection('farm_metrics').doc('shareholder_summary');

  CollectionReference<Map<String, dynamic>> get equityConfigHistoryCol =>
      _firestore.collection('equity_config_history');

  CollectionReference<Map<String, dynamic>> get shareholdersCol =>
      _firestore.collection('shareholders');

  CollectionReference<Map<String, dynamic>> get shareTransactionsCol =>
      _firestore.collection('share_transactions');

  CollectionReference<Map<String, dynamic>> get monthlyProfitLogsCol =>
      _firestore.collection('monthly_profit_logs');

  CollectionReference<Map<String, dynamic>> get shareholderMonthlyDividendsCol =>
      _firestore.collection('shareholder_monthly_dividends');

  CollectionReference<Map<String, dynamic>> get dividendSettlementsCol =>
      _firestore.collection('dividend_settlements');

  CollectionReference<Map<String, dynamic>> get dividendCyclesCol =>
      _firestore.collection('dividend_cycles');

  CollectionReference<Map<String, dynamic>> get dividendPayoutsCol =>
      _firestore.collection('dividend_payouts');

  CollectionReference<Map<String, dynamic>> get shareRequestsCol =>
      _firestore.collection('share_requests');

  CollectionReference<Map<String, dynamic>> get usersCol =>
      _firestore.collection('users');

  // ==================== STREAMS ====================

  Stream<EquityConfig> streamEquityConfig() {
    return equityDocRef.snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return EquityConfig.fromMap(doc.data()!);
      }
      return const EquityConfig();
    });
  }

  Stream<List<ShareholderProfile>> streamShareholders() {
    return shareholdersCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ShareholderProfile.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
        final sharesCmp = b.sharesOwned.compareTo(a.sharesOwned);
        if (sharesCmp != 0) return sharesCmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list;
    });
  }

  Stream<List<ShareTransaction>> streamShareTransactions() {
    return shareTransactionsCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ShareTransaction.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<MonthlyProfitLog>> streamMonthlyProfitLogs() {
    return monthlyProfitLogsCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => MonthlyProfitLog.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.monthKey.compareTo(a.monthKey));
      return list;
    });
  }

  Stream<List<ShareholderMonthlyDividend>> streamShareholderMonthlyDividends(
    String uid,
  ) {
    return shareholderMonthlyDividendsCol
        .where('shareholderUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ShareholderMonthlyDividend.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.monthKey.compareTo(a.monthKey));
      return list;
    });
  }

  Stream<List<ShareholderMonthlyDividend>> streamAllMonthlyDividends() {
    return shareholderMonthlyDividendsCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ShareholderMonthlyDividend.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.monthKey.compareTo(a.monthKey));
      return list;
    });
  }

  Stream<List<DividendSettlement>> streamShareholderSettlements(String uid) {
    return dividendSettlementsCol
        .where('shareholderUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DividendSettlement.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aT = a.paidAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bT = b.paidAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bT.compareTo(aT);
      });
      return list;
    });
  }

  Stream<List<DividendSettlement>> streamAllSettlements() {
    return dividendSettlementsCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DividendSettlement.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aT = a.paidAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bT = b.paidAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bT.compareTo(aT);
      });
      return list;
    });
  }

  Stream<List<DividendCycle>> streamDividendCycles() {
    return dividendCyclesCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DividendCycle.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aTime = a.declaredAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.declaredAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<DividendPayout>> streamPayoutsForCycle(String cycleId) {
    return dividendPayoutsCol
        .where('cycleId', isEqualTo: cycleId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DividendPayout.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.sharesSnapshot.compareTo(a.sharesSnapshot));
      return list;
    });
  }

  Stream<List<ShareRequest>> streamShareRequests() {
    return shareRequestsCol.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ShareRequest.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// Streams self-registered investor accounts using a single-field query
  /// (`role == 'shareholder'`) and filters/sorts pending entries in Dart to
  /// avoid any missing composite-index errors.
  Stream<List<PendingShareholderSignup>> streamPendingShareholders() {
    return usersCol
        .where('role', isEqualTo: 'shareholder')
        .snapshots()
        .map((snapshot) {
      final candidates = snapshot.docs
          .map((doc) => PendingShareholderSignup.fromMap(doc.data(), doc.id));
      return filterAndSortPendingShareholders(
        candidates: candidates,
        activeShareholderUids: const {},
      );
    });
  }

  // ==================== INITIALIZATION & EQUITY SETTINGS ====================

  Future<void> ensureEquityConfigInitialized() async {
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(equityDocRef);
      if (!snap.exists || snap.data() == null) {
        transaction.set(
          equityDocRef,
          {
            'companyValuationLkr': 5000000,
            'investorPoolPercent': 20.0,
            'sharePriceLkr': 100,
            'totalShares': 50000,
            'founderShares': 40000,
            'investorPoolLimit': 10000,
            'allocatedInvestorShares': 0,
            'maxShareholders': 49,
            'activeShareholderCount': 0,
            'minDividendPayoutLkr': 5000,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } else {
        // Ensure newer dynamic fields exist on legacy config docs without overwriting live counters
        final data = snap.data()!;
        if (data['companyValuationLkr'] == null ||
            data['investorPoolPercent'] == null ||
            data['minDividendPayoutLkr'] == null) {
          final existing = EquityConfig.fromMap(data);
          transaction.set(
            equityDocRef,
            {
              'companyValuationLkr': existing.companyValuationLkr,
              'investorPoolPercent': existing.investorPoolPercent,
              'minDividendPayoutLkr': existing.minDividendPayoutLkr,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
      }
    });
  }

  Future<void> updateEquityConfig({
    required double companyValuationLkr,
    required double investorPoolPercent,
    required double sharePriceLkr,
    double minDividendPayoutLkr = 5000.0,
    String notes = '',
  }) async {
    if (companyValuationLkr <= 0) {
      throw Exception('Company valuation must be greater than zero.');
    }
    if (sharePriceLkr <= 0) {
      throw Exception('Share price must be greater than zero.');
    }
    if (investorPoolPercent <= 0 || investorPoolPercent > 100) {
      throw Exception('Dedicated shareholder percentage must be between 0% and 100%.');
    }
    if (minDividendPayoutLkr < 0) {
      throw Exception('Minimum payout threshold cannot be negative.');
    }

    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(equityDocRef);
      final current = snap.exists && snap.data() != null
          ? EquityConfig.fromMap(snap.data()!)
          : const EquityConfig();

      final newTotalShares = (companyValuationLkr / sharePriceLkr).round();
      if (newTotalShares <= 0) {
        throw Exception('Resulting total shares must be at least 1.');
      }

      final newPoolLimit =
          (newTotalShares * (investorPoolPercent / 100.0)).round();
      final newFounderShares = newTotalShares - newPoolLimit;

      if (newPoolLimit < current.allocatedInvestorShares) {
        throw Exception(
          'Cannot save: New investor pool limit ($newPoolLimit shares) is below the ${current.allocatedInvestorShares} shares already allocated to investors.',
        );
      }

      transaction.set(
        equityDocRef,
        {
          'companyValuationLkr': companyValuationLkr,
          'investorPoolPercent': investorPoolPercent,
          'sharePriceLkr': sharePriceLkr,
          'totalShares': newTotalShares,
          'investorPoolLimit': newPoolLimit,
          'founderShares': newFounderShares,
          'minDividendPayoutLkr': minDividendPayoutLkr,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final histRef = equityConfigHistoryCol.doc();
      transaction.set(histRef, {
        'previousValuationLkr': current.companyValuationLkr,
        'newValuationLkr': companyValuationLkr,
        'previousInvestorPoolPercent': current.investorPoolPercent,
        'newInvestorPoolPercent': investorPoolPercent,
        'previousSharePriceLkr': current.sharePriceLkr,
        'newSharePriceLkr': sharePriceLkr,
        'previousTotalShares': current.totalShares,
        'newTotalShares': newTotalShares,
        'previousInvestorPoolLimit': current.investorPoolLimit,
        'newInvestorPoolLimit': newPoolLimit,
        'minDividendPayoutLkr': minDividendPayoutLkr,
        'notes': notes.trim(),
        'updatedBy': adminUid,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });

    unawaited(
      ActivityLogService.log(
        action: 'equity_config_updated',
        category: 'Equity',
        title: 'Equity Settings Updated',
        description:
            'Valuation: LKR ${companyValuationLkr.toStringAsFixed(0)} • Pool: ${investorPoolPercent.toStringAsFixed(1)}% • Share: LKR ${sharePriceLkr.toStringAsFixed(0)}',
        targetId: 'equity',
        metadata: {
          'companyValuationLkr': companyValuationLkr,
          'investorPoolPercent': investorPoolPercent,
          'sharePriceLkr': sharePriceLkr,
          'minDividendPayoutLkr': minDividendPayoutLkr,
        },
      ),
    );
  }

  Future<void> syncShareholderSummary() async {
    try {
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);

      final currentSnap =
          await _firestore.collection('farm_metrics').doc('current').get();
      final inventorySnap =
          await _firestore.collection('farm_metrics').doc('inventory').get();
      final ledgerSnap = await _firestore.collection('financial_ledger').get();
      final eggLogsSnap = await _firestore.collection('egg_logs').get();

      final activeHens =
          (currentSnap.data()?['currentHenCount'] as num?)?.toInt() ?? 0;
      final totalEggs =
          (inventorySnap.data()?['totalEggs'] as num?)?.toInt() ??
              (currentSnap.data()?['todayEggCount'] as num?)?.toInt() ??
              0;

      double monthRevenue = 0.0;
      double monthExpenses = 0.0;
      for (final doc in ledgerSnap.docs) {
        final data = doc.data();
        final ts = parseEquityDateTime(data['timestamp']);
        if (ts == null || ts.isBefore(monthStart)) continue;
        final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
        final type = (data['type'] ?? '').toString().toLowerCase();
        if (type == 'income') {
          monthRevenue += amount;
        } else if (type == 'expense') {
          monthExpenses += amount;
        }
      }

      int monthEggYield = 0;
      for (final doc in eggLogsSnap.docs) {
        final data = doc.data();
        final ts = parseEquityDateTime(data['timestamp']);
        if (ts == null || ts.isBefore(monthStart)) continue;
        monthEggYield += (data['producedCount'] as num?)?.toInt() ?? 0;
      }

      await shareholderSummaryRef.set(
        {
          'activeHens': activeHens,
          'totalEggs': totalEggs,
          'currentMonthRevenue': monthRevenue,
          'currentMonthExpenses': monthExpenses,
          'currentMonthEggYield': monthEggYield,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('[EquityService] Error syncing shareholder_summary: $e');
    }
  }

  // ==================== SHAREHOLDER REGISTRATION & DELETION ====================

  Future<String> registerShareholderWithAuth({
    required String name,
    required String email,
    required String tempPassword,
    required String phone,
    required String nic,
    required String bankName,
    required String bankBranch,
    required String accountNumber,
    required String accountHolderName,
    required int initialShares,
    required String certificateNo,
    String notes = 'Initial private equity allocation',
    bool sendPasswordResetEmail = false,
  }) async {
    final cleanEmail = email.trim();
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw Exception('Shareholder name is required.');
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw Exception('Valid email address is required.');
    }
    if (tempPassword.length < 6) {
      throw Exception('Temporary password must be at least 6 characters.');
    }
    if (initialShares < 0) {
      throw Exception('Initial shares cannot be negative.');
    }

    final preCheckSnap = await equityDocRef.get();
    final preConfig = preCheckSnap.exists && preCheckSnap.data() != null
        ? EquityConfig.fromMap(preCheckSnap.data()!)
        : const EquityConfig();

    if (preConfig.activeShareholderCount + 1 > preConfig.maxShareholders) {
      throw Exception(
        'Cannot add shareholder: Pvt Ltd legal limit of ${preConfig.maxShareholders} shareholders reached.',
      );
    }
    if (preConfig.allocatedInvestorShares + initialShares >
        preConfig.investorPoolLimit) {
      throw Exception(
        'Allocation exceeds remaining ${preConfig.investorPoolPercent.toStringAsFixed(1)}% investor pool (${preConfig.availableInvestorShares} shares available).',
      );
    }

    const provisionerName = 'ShareholderProvisioner';
    for (final app in Firebase.apps) {
      if (app.name == provisionerName) {
        await app.delete();
      }
    }

    FirebaseApp? secondaryApp;
    User? createdAuthUser;
    try {
      secondaryApp = await Firebase.initializeApp(
        name: provisionerName,
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: tempPassword,
      );
      createdAuthUser = cred.user;
      if (createdAuthUser == null) {
        throw Exception('Failed to provision shareholder authentication.');
      }

      if (cleanName.isNotEmpty) {
        await createdAuthUser.updateDisplayName(cleanName);
      }

      if (sendPasswordResetEmail) {
        await secondaryAuth.sendPasswordResetEmail(email: cleanEmail);
      }

      final uid = createdAuthUser.uid;
      final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
      final cert = certificateNo.trim().isNotEmpty
          ? certificateNo.trim()
          : 'CERT-${DateTime.now().year}-${uid.substring(0, math.min(6, uid.length)).toUpperCase()}';

      try {
        await _firestore.runTransaction((transaction) async {
          final eqSnap = await transaction.get(equityDocRef);
          final config = eqSnap.exists && eqSnap.data() != null
              ? EquityConfig.fromMap(eqSnap.data()!)
              : const EquityConfig();

          if (config.activeShareholderCount + 1 > config.maxShareholders) {
            throw Exception(
              'Pvt Ltd limit reached: maximum ${config.maxShareholders} active shareholders allowed.',
            );
          }
          if (config.allocatedInvestorShares + initialShares >
              config.investorPoolLimit) {
            throw Exception(
              'Insufficient shares in investor pool (${config.availableInvestorShares} remaining).',
            );
          }

          final totalValue = initialShares * config.sharePriceLkr;

          transaction.set(
            equityDocRef,
            {
              'companyValuationLkr': config.companyValuationLkr,
              'investorPoolPercent': config.investorPoolPercent,
              'totalShares': config.totalShares,
              'founderShares': config.founderShares,
              'investorPoolLimit': config.investorPoolLimit,
              'allocatedInvestorShares':
                  config.allocatedInvestorShares + initialShares,
              'sharePriceLkr': config.sharePriceLkr,
              'maxShareholders': config.maxShareholders,
              'activeShareholderCount': config.activeShareholderCount + 1,
              'minDividendPayoutLkr': config.minDividendPayoutLkr,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );

          transaction.set(
            usersCol.doc(uid),
            {
              'uid': uid,
              'name': cleanName,
              'email': cleanEmail,
              'role': 'Shareholder',
              'phone': phone.trim(),
              'nic': nic.trim(),
              'farmBranch': 'Investor Relations',
              'createdAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );

          transaction.set(
            shareholdersCol.doc(uid),
            {
              'uid': uid,
              'name': cleanName,
              'email': cleanEmail,
              'phone': phone.trim(),
              'nic': nic.trim(),
              'bankName': bankName.trim(),
              'bankBranch': bankBranch.trim(),
              'accountNumber': accountNumber.trim(),
              'accountHolderName': accountHolderName.trim().isNotEmpty
                  ? accountHolderName.trim()
                  : cleanName,
              'sharesOwned': initialShares,
              'totalInvestedLkr': totalValue,
              'certificateNo': cert,
              'status': 'active',
              'unpaidDividendBalanceLkr': 0.0,
              'totalDividendsEarnedLkr': 0.0,
              'totalDividendsPaidLkr': 0.0,
              'joinedAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );

          if (initialShares > 0) {
            final txRef = shareTransactionsCol.doc();
            transaction.set(txRef, {
              'type': 'issue',
              'shareholderUid': uid,
              'shareholderName': cleanName,
              'shares': initialShares,
              'pricePerShare': config.sharePriceLkr,
              'totalValueLkr': totalValue,
              'certificateRef': cert,
              'notes': notes.trim().isNotEmpty
                  ? notes.trim()
                  : 'Initial share allocation',
              'performedBy': adminUid,
              'timestamp': FieldValue.serverTimestamp(),
            });
          }
        });
      } catch (txError) {
        try {
          await createdAuthUser.delete();
        } catch (_) {}
        rethrow;
      }

      unawaited(
        ActivityLogService.log(
          action: 'shareholder_added',
          category: 'Equity',
          title: 'Shareholder Registered',
          description:
              'Added $cleanName with $initialShares shares (Cert: $cert)',
          targetId: uid,
          metadata: {'uid': uid, 'shares': initialShares, 'certificateNo': cert},
        ),
      );

      return uid;
    } finally {
      if (secondaryApp != null) {
        try {
          await secondaryApp.delete();
        } catch (_) {}
      }
    }
  }

  /// Atomically approves a self-registered investor from `users/{uid}`:
  /// 1. Creates `shareholders/{uid}` with exact schema fields (default 0 shares).
  /// 2. Updates `equityDocRef` (`farm_settings/equity`) counters & share pool.
  /// 3. Marks `users/{uid}` as `'active'` with `approvedAt`.
  /// 4. Optionally logs an initial `share_transactions` issue if `initialShares > 0`.
  /// 5. Writes a crash-proof audit entry to `activity_logs`.
  Future<void> approvePendingShareholder({
    required PendingShareholderSignup applicant,
    int initialShares = 0,
    String certificateNo = '',
    String notes = 'Self-registered shareholder approved by admin',
  }) async {
    final uid = applicant.uid.trim();
    if (uid.isEmpty) {
      throw Exception('Invalid applicant user ID.');
    }
    if (initialShares < 0) {
      throw Exception('Initial shares cannot be negative.');
    }

    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    String approvedName = applicant.name.trim();
    String approvedEmail = applicant.email.trim();

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(uid);
      final holderSnap = await transaction.get(holderRef);
      final userRef = usersCol.doc(uid);
      final userSnap = await transaction.get(userRef);

      if (holderSnap.exists && holderSnap.data() != null) {
        final existingStatus =
            (holderSnap.data()!['status'] ?? 'active').toString().toLowerCase();
        if (existingStatus == 'active') {
          throw Exception(
            '${approvedName.isNotEmpty ? approvedName : approvedEmail} is already an active shareholder.',
          );
        }
      }

      final userData = userSnap.data() ?? const <String, dynamic>{};
      final cleanName =
          (userData['name'] ?? applicant.name).toString().trim();
      final cleanEmail =
          (userData['email'] ?? applicant.email).toString().trim();
      final cleanPhone =
          (userData['phone'] ?? applicant.phone).toString().trim();
      final cleanNic = (userData['nic'] ?? applicant.nic).toString().trim();
      final cleanBankName = (userData['bankName'] ?? '').toString().trim();
      final cleanBankBranch = (userData['bankBranch'] ?? '').toString().trim();
      final cleanAccountNo =
          (userData['accountNumber'] ?? '').toString().trim();
      final cleanAccountHolder =
          (userData['accountHolderName'] ?? '').toString().trim();

      if (cleanName.isNotEmpty) approvedName = cleanName;
      if (cleanEmail.isNotEmpty) approvedEmail = cleanEmail;

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();

      if (config.activeShareholderCount + 1 > config.maxShareholders) {
        throw Exception(
          'Cannot approve: Pvt Ltd legal limit of ${config.maxShareholders} active shareholders reached.',
        );
      }
      if (initialShares > 0 &&
          config.allocatedInvestorShares + initialShares >
              config.investorPoolLimit) {
        throw Exception(
          'Allocation exceeds remaining ${config.investorPoolPercent.toStringAsFixed(1)}% investor pool (${config.availableInvestorShares} shares available).',
        );
      }

      final totalValue = initialShares * config.sharePriceLkr;
      final cert = certificateNo.trim().isNotEmpty
          ? certificateNo.trim()
          : (initialShares > 0
              ? 'CERT-${DateTime.now().year}-${uid.substring(0, math.min(6, uid.length)).toUpperCase()}'
              : '');

      transaction.set(
        equityDocRef,
        {
          'companyValuationLkr': config.companyValuationLkr,
          'investorPoolPercent': config.investorPoolPercent,
          'totalShares': config.totalShares,
          'founderShares': config.founderShares,
          'investorPoolLimit': config.investorPoolLimit,
          'allocatedInvestorShares':
              config.allocatedInvestorShares + initialShares,
          'sharePriceLkr': config.sharePriceLkr,
          'maxShareholders': config.maxShareholders,
          'activeShareholderCount': config.activeShareholderCount + 1,
          'minDividendPayoutLkr': config.minDividendPayoutLkr,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        holderRef,
        {
          'uid': uid,
          'name': approvedName,
          'email': approvedEmail,
          'phone': cleanPhone,
          'nic': cleanNic,
          'bankName': cleanBankName,
          'bankBranch': cleanBankBranch,
          'accountNumber': cleanAccountNo,
          'accountHolderName':
              cleanAccountHolder.isNotEmpty ? cleanAccountHolder : approvedName,
          'sharesOwned': initialShares,
          'totalInvestedLkr': totalValue,
          'certificateNo': cert,
          'status': 'active',
          'unpaidDividendBalanceLkr': 0.0,
          'totalDividendsEarnedLkr': 0.0,
          'totalDividendsPaidLkr': 0.0,
          'joinedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        userRef,
        {
          'status': 'active',
          'approvedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (initialShares > 0) {
        final txRef = shareTransactionsCol.doc();
        transaction.set(txRef, {
          'type': 'issue',
          'shareholderUid': uid,
          'shareholderName': approvedName,
          'shares': initialShares,
          'pricePerShare': config.sharePriceLkr,
          'totalValueLkr': totalValue,
          'certificateRef': cert,
          'notes': notes.trim().isNotEmpty
              ? notes.trim()
              : 'Initial share allocation on approval',
          'performedBy': adminUid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    });

    unawaited(
      ActivityLogService.log(
        action: 'shareholder_approved',
        category: 'Equity',
        title: 'Shareholder Sign-Up Approved',
        description:
            'Approved $approvedName ($approvedEmail) as Shareholder with $initialShares initial shares',
        targetId: uid,
        metadata: {
          'uid': uid,
          'email': approvedEmail,
          'shares': initialShares,
        },
      ),
    );
  }

  /// Marks a self-registered investor account in `users/{uid}` as `'rejected'`
  /// without creating a `shareholders/{uid}` document.
  Future<void> rejectPendingShareholder({
    required PendingShareholderSignup applicant,
  }) async {
    final uid = applicant.uid.trim();
    if (uid.isEmpty) {
      throw Exception('Invalid applicant user ID.');
    }

    await usersCol.doc(uid).set(
      {
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    unawaited(
      ActivityLogService.log(
        action: 'shareholder_rejected',
        category: 'Equity',
        title: 'Shareholder Sign-Up Rejected',
        description:
            'Rejected self-registered investor ${applicant.name} (${applicant.email})',
        targetId: uid,
        metadata: {
          'uid': uid,
          'email': applicant.email,
        },
      ),
    );
  }

  Future<void> deleteShareholder({
    required String uid,
    String reason = '',
  }) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(uid);
      final holderSnap = await transaction.get(holderRef);

      if (!holderSnap.exists || holderSnap.data() == null) {
        throw Exception('Shareholder record not found.');
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();
      final holder = ShareholderProfile.fromMap(holderSnap.data()!, uid);

      final newAllocated =
          math.max(0, config.allocatedInvestorShares - holder.sharesOwned);
      final newActiveCount = holder.isActive
          ? math.max(0, config.activeShareholderCount - 1)
          : config.activeShareholderCount;

      transaction.set(
        equityDocRef,
        {
          'allocatedInvestorShares': newAllocated,
          'activeShareholderCount': newActiveCount,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final txRef = shareTransactionsCol.doc();
      transaction.set(txRef, {
        'type': 'shareholder_deleted',
        'shareholderUid': uid,
        'shareholderName': holder.name,
        'shares': holder.sharesOwned,
        'pricePerShare': config.sharePriceLkr,
        'totalValueLkr': holder.totalInvestedLkr,
        'certificateRef': holder.certificateNo,
        'notes':
            'Shareholder deleted. Removed ${holder.sharesOwned} shares; final unpaid dividend balance was LKR ${holder.unpaidDividendBalanceLkr.toStringAsFixed(2)}.${reason.trim().isNotEmpty ? " Reason: ${reason.trim()}" : ""}',
        'performedBy': adminUid,
        'timestamp': FieldValue.serverTimestamp(),
      });

      transaction.delete(holderRef);
      transaction.set(
        usersCol.doc(uid),
        {
          'role': 'revoked',
          'status': 'deleted',
          'revokedBy': adminUid,
          'revokedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  // ==================== SHARE ISSUE & BUYBACK (ATOMIC) ====================

  Future<void> issueAdditionalShares({
    required String shareholderUid,
    required int shares,
    required String certificateRef,
    String notes = '',
  }) async {
    if (shares <= 0) {
      throw Exception('Share quantity must be greater than zero.');
    }
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(shareholderUid);
      final holderSnap = await transaction.get(holderRef);

      if (!holderSnap.exists || holderSnap.data() == null) {
        throw Exception('Shareholder record not found.');
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();
      final holder =
          ShareholderProfile.fromMap(holderSnap.data()!, shareholderUid);

      if (config.allocatedInvestorShares + shares > config.investorPoolLimit) {
        throw Exception(
          'Cannot issue $shares shares: only ${config.availableInvestorShares} shares left in investor pool.',
        );
      }

      final reactivating = holder.status != 'active';
      if (reactivating &&
          config.activeShareholderCount + 1 > config.maxShareholders) {
        throw Exception(
          'Cannot reactivate shareholder: max ${config.maxShareholders} shareholders reached.',
        );
      }

      final txValue = shares * config.sharePriceLkr;
      final newOwned = holder.sharesOwned + shares;
      final newInvested = holder.totalInvestedLkr + txValue;
      final cert = certificateRef.trim().isNotEmpty
          ? certificateRef.trim()
          : holder.certificateNo;

      transaction.set(
        equityDocRef,
        {
          'allocatedInvestorShares': config.allocatedInvestorShares + shares,
          'activeShareholderCount': reactivating
              ? config.activeShareholderCount + 1
              : config.activeShareholderCount,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        holderRef,
        {
          'sharesOwned': newOwned,
          'totalInvestedLkr': newInvested,
          'certificateNo': cert,
          'status': 'active',
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final txRef = shareTransactionsCol.doc();
      transaction.set(txRef, {
        'type': 'issue',
        'shareholderUid': shareholderUid,
        'shareholderName': holder.name,
        'shares': shares,
        'pricePerShare': config.sharePriceLkr,
        'totalValueLkr': txValue,
        'certificateRef': cert,
        'notes': notes.trim().isNotEmpty
            ? notes.trim()
            : 'Additional share issue',
        'performedBy': adminUid,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> buybackShares({
    required String shareholderUid,
    required int shares,
    required String certificateRef,
    String notes = '',
  }) async {
    if (shares <= 0) {
      throw Exception('Buy-back share count must be greater than zero.');
    }
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(shareholderUid);
      final holderSnap = await transaction.get(holderRef);

      if (!holderSnap.exists || holderSnap.data() == null) {
        throw Exception('Shareholder record not found.');
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();
      final holder =
          ShareholderProfile.fromMap(holderSnap.data()!, shareholderUid);

      if (shares > holder.sharesOwned) {
        throw Exception(
          'Cannot buy back $shares shares: shareholder only owns ${holder.sharesOwned} shares.',
        );
      }

      final txValue = shares * config.sharePriceLkr;
      final newOwned = holder.sharesOwned - shares;
      final newInvested = math.max(0.0, holder.totalInvestedLkr - txValue);
      final isFullExit = newOwned == 0;
      final newActiveCount = (isFullExit && holder.isActive)
          ? math.max(0, config.activeShareholderCount - 1)
          : config.activeShareholderCount;

      transaction.set(
        equityDocRef,
        {
          'allocatedInvestorShares':
              math.max(0, config.allocatedInvestorShares - shares),
          'activeShareholderCount': newActiveCount,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        holderRef,
        {
          'sharesOwned': newOwned,
          'totalInvestedLkr': newInvested,
          'status': isFullExit ? 'exited' : holder.status,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final txRef = shareTransactionsCol.doc();
      transaction.set(txRef, {
        'type': 'buyback',
        'shareholderUid': shareholderUid,
        'shareholderName': holder.name,
        'shares': shares,
        'pricePerShare': config.sharePriceLkr,
        'totalValueLkr': txValue,
        'certificateRef': certificateRef.trim().isNotEmpty
            ? certificateRef.trim()
            : holder.certificateNo,
        'notes': notes.trim().isNotEmpty
            ? notes.trim()
            : (isFullExit ? 'Full share buy-back & exit' : 'Partial share buy-back'),
        'performedBy': adminUid,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateShareholderDetails({
    required String uid,
    required String name,
    required String phone,
    required String nic,
    required String bankName,
    required String bankBranch,
    required String accountNumber,
    required String accountHolderName,
    required String certificateNo,
  }) async {
    await shareholdersCol.doc(uid).set(
      {
        'name': name.trim(),
        'phone': phone.trim(),
        'nic': nic.trim(),
        'bankName': bankName.trim(),
        'bankBranch': bankBranch.trim(),
        'accountNumber': accountNumber.trim(),
        'accountHolderName': accountHolderName.trim(),
        'certificateNo': certificateNo.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await usersCol.doc(uid).set(
      {
        'name': name.trim(),
        'phone': phone.trim(),
        'nic': nic.trim(),
      },
      SetOptions(merge: true),
    );
  }

  // ==================== MONTHLY & QUARTERLY PROFIT CALCULATION ====================

  Future<CycleFinancialCalculation> calculateMonthlyLedger(
    int year,
    int month,
  ) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0);
    return calculateCycleFinancials(start, end);
  }

  Future<QuarterlyLedgerCalculation> calculateQuarterlyLedger(
    int year,
    int quarter,
  ) async {
    final startMonth = (quarter - 1) * 3 + 1;
    final ledgerSnap = await _firestore.collection('financial_ledger').get();

    final revByMonth = {0: 0.0, 1: 0.0, 2: 0.0};
    final expByMonth = {0: 0.0, 1: 0.0, 2: 0.0};

    for (final doc in ledgerSnap.docs) {
      final data = doc.data();
      final ts = parseEquityDateTime(data['timestamp']);
      if (ts == null || ts.year != year) continue;
      final offset = ts.month - startMonth;
      if (offset < 0 || offset > 2) continue;

      final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
      final type = (data['type'] ?? '').toString().toLowerCase();
      if (type == 'income') {
        revByMonth[offset] = (revByMonth[offset] ?? 0.0) + amount;
      } else if (type == 'expense') {
        expByMonth[offset] = (expByMonth[offset] ?? 0.0) + amount;
      }
    }

    final months = List.generate(3, (i) {
      final m = startMonth + i;
      final mKey = '$year-${m.toString().padLeft(2, '0')}';
      final mLabel = DateFormat('MMMM yyyy').format(DateTime(year, m));
      return QuarterlyMonthBreakdown(
        year: year,
        month: m,
        monthKey: mKey,
        monthLabel: mLabel,
        revenue: revByMonth[i] ?? 0.0,
        expenses: expByMonth[i] ?? 0.0,
      );
    });

    final totalRev = months.fold<double>(0.0, (s, m) => s + m.revenue);
    final totalExp = months.fold<double>(0.0, (s, m) => s + m.expenses);

    return QuarterlyLedgerCalculation(
      year: year,
      quarter: quarter,
      months: months,
      totalRevenue: totalRev,
      totalExpenses: totalExp,
    );
  }

  /// Checks whether a quarter (or any of its 3 covered months) already has a confirmed payout record.
  static MonthlyProfitLog? findLockingRecordForQuarter({
    required List<MonthlyProfitLog> logs,
    required int year,
    required int quarter,
  }) {
    final qKey = quarterKey(year, quarter);
    final covered = coveredMonthsForQuarter(year, quarter);
    for (final log in logs) {
      if (!log.isConfirmed) continue;
      if (log.monthKey == qKey || log.period == qKey) return log;
      if (covered.contains(log.monthKey)) return log;
      if (log.coveredMonths.any((m) => covered.contains(m))) return log;
    }
    return null;
  }

  /// Checks whether a specific month (via legacy monthly log or its parent quarter) has paid/confirmed dividends.
  static MonthlyProfitLog? findLockingRecordForMonth({
    required List<MonthlyProfitLog> logs,
    required int year,
    required int month,
  }) {
    final mKey = '$year-${month.toString().padLeft(2, '0')}';
    final q = quarterForMonth(month);
    final qKey = quarterKey(year, q);
    for (final log in logs) {
      if (!log.isConfirmed) continue;
      if (log.monthKey == mKey || log.monthKey == qKey || log.period == qKey) {
        return log;
      }
      if (log.coveredMonths.contains(mKey)) return log;
    }
    return null;
  }

  Future<CycleFinancialCalculation> calculateCycleFinancials(
    DateTime start,
    DateTime end,
  ) async {
    final startBoundary = DateTime(start.year, start.month, start.day, 0, 0, 0);
    final endBoundary =
        DateTime(end.year, end.month, end.day, 23, 59, 59, 999);

    final ledgerSnap = await _firestore.collection('financial_ledger').get();
    final eggSnap = await _firestore.collection('egg_logs').get();

    double grossRevenue = 0.0;
    double operatingExpenses = 0.0;

    for (final doc in ledgerSnap.docs) {
      final data = doc.data();
      final ts = parseEquityDateTime(data['timestamp']);
      if (ts == null) continue;
      if (ts.isBefore(startBoundary) || ts.isAfter(endBoundary)) continue;
      final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
      final type = (data['type'] ?? '').toString().toLowerCase();
      if (type == 'income') {
        grossRevenue += amount;
      } else if (type == 'expense') {
        operatingExpenses += amount;
      }
    }

    int eggYield = 0;
    for (final doc in eggSnap.docs) {
      final data = doc.data();
      final ts = parseEquityDateTime(data['timestamp']);
      if (ts == null) continue;
      if (ts.isBefore(startBoundary) || ts.isAfter(endBoundary)) continue;
      eggYield += (data['producedCount'] as num?)?.toInt() ?? 0;
    }

    return CycleFinancialCalculation(
      grossRevenue: grossRevenue,
      operatingExpenses: operatingExpenses,
      eggYield: eggYield,
    );
  }

  /// Exact proportional formula:
  /// shareholderMonthlyDividend = max(0, confirmedProfit) * (investorPoolPercent / 100.0) * (sharesOwned / investorPoolLimit)
  static double calculateProportionalMonthlyDividend({
    required double confirmedMonthlyProfit,
    required double investorPoolPercent,
    required int sharesOwned,
    required int investorPoolLimit,
  }) {
    if (confirmedMonthlyProfit <= 0 ||
        investorPoolPercent <= 0 ||
        sharesOwned <= 0 ||
        investorPoolLimit <= 0) {
      return 0.0;
    }
    return confirmedMonthlyProfit *
        (investorPoolPercent / 100.0) *
        (sharesOwned / investorPoolLimit);
  }

  Future<void> confirmMonthlyProfitAndDistribute({
    required int year,
    required int month,
    required double systemRevenue,
    required double systemExpenses,
    required double confirmedProfit,
    String adjustmentReason = '',
  }) async {
    final monthKey = '$year-${month.toString().padLeft(2, '0')}';
    final periodLabel = DateFormat('MMMM yyyy').format(DateTime(year, month));
    final systemProfit = systemRevenue - systemExpenses;
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    // Query active shareholders prior to transaction (no composite index!)
    final holdersSnap =
        await shareholdersCol.where('status', isEqualTo: 'active').get();
    final activeIds = holdersSnap.docs.map((d) => d.id).toList();

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final logRef = monthlyProfitLogsCol.doc(monthKey);
      final logSnap = await transaction.get(logRef);

      if (logSnap.exists && logSnap.data()?['status'] == 'confirmed') {
        throw Exception(
          '$periodLabel ($monthKey) has already been confirmed and distributed.',
        );
      }

      // Read all active shareholder docs FIRST inside transaction
      final List<ShareholderProfile> liveHolders = [];
      for (final uid in activeIds) {
        final hSnap = await transaction.get(shareholdersCol.doc(uid));
        if (hSnap.exists && hSnap.data() != null) {
          final profile = ShareholderProfile.fromMap(hSnap.data()!, uid);
          if (profile.isActive && profile.sharesOwned > 0) {
            liveHolders.add(profile);
          }
        }
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();

      double totalAllocatedInvestorPayout = 0.0;

      for (final holder in liveHolders) {
        final dividendAmount = calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: confirmedProfit,
          investorPoolPercent: config.investorPoolPercent,
          sharesOwned: holder.sharesOwned,
          investorPoolLimit: config.investorPoolLimit,
        );
        final ownershipPct = holder.ownershipPercentage(config.totalShares);
        totalAllocatedInvestorPayout += dividendAmount;

        final divRef =
            shareholderMonthlyDividendsCol.doc('${monthKey}_${holder.uid}');
        transaction.set(
          divRef,
          {
            'monthKey': monthKey,
            'year': year,
            'periodLabel': periodLabel,
            'shareholderUid': holder.uid,
            'shareholderName': holder.name,
            'sharesSnapshot': holder.sharesOwned,
            'ownershipPctSnapshot': ownershipPct,
            'confirmedMonthlyProfitSnapshot': confirmedProfit,
            'dividendAmountLkr': dividendAmount,
            'payoutStatus': 'unpaid',
            'settlementId': null,
            'createdAt': FieldValue.serverTimestamp(),
            'paidAt': null,
          },
          SetOptions(merge: true),
        );

        transaction.set(
          shareholdersCol.doc(holder.uid),
          {
            'unpaidDividendBalanceLkr':
                holder.unpaidDividendBalanceLkr + dividendAmount,
            'totalDividendsEarnedLkr':
                holder.totalDividendsEarnedLkr + dividendAmount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      transaction.set(
        logRef,
        {
          'monthKey': monthKey,
          'period': monthKey,
          'periodType': 'monthly',
          'year': year,
          'month': month,
          'periodLabel': periodLabel,
          'systemCalculatedRevenue': systemRevenue,
          'systemCalculatedExpenses': systemExpenses,
          'systemCalculatedProfit': systemProfit,
          'confirmedProfit': confirmedProfit,
          'totalProfit': confirmedProfit,
          'adjustmentReason': adjustmentReason.trim(),
          'companyValuationSnapshot': config.companyValuationLkr,
          'investorPoolPercentSnapshot': config.investorPoolPercent,
          'investorPoolLimitSnapshot': config.investorPoolLimit,
          'totalAllocatedInvestorPayout': totalAllocatedInvestorPayout,
          'dividendPool': totalAllocatedInvestorPayout,
          'status': 'confirmed',
          'confirmedBy': adminUid,
          'confirmedAt': FieldValue.serverTimestamp(),
          'paidAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });

    await syncShareholderSummary();
  }

  /// Atomic Quarterly Dividend Distribution with strict duplicate-payment lock
  /// across both `yyyy-QQ` and its 3 `yyyy-MM` documents.
  Future<void> confirmQuarterlyProfitAndDistribute({
    required int year,
    required int quarter,
    required double systemRevenue,
    required double systemExpenses,
    required double confirmedProfit,
    String adjustmentReason = '',
  }) async {
    if (quarter < 1 || quarter > 4) {
      throw Exception('Invalid quarter ($quarter). Must be Q1–Q4.');
    }
    if (confirmedProfit <= 0) {
      throw Exception(
        'Quarterly profit must be greater than zero before distributing shareholder dividends.',
      );
    }

    final qKey = quarterKey(year, quarter);
    final coveredMonths = coveredMonthsForQuarter(year, quarter);
    final periodLabel = quarterDisplayLabel(year, quarter);
    final startMonth = (quarter - 1) * 3 + 1;
    final systemProfit = systemRevenue - systemExpenses;
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    // Query active shareholders prior to transaction (no composite index)
    final holdersSnap =
        await shareholdersCol.where('status', isEqualTo: 'active').get();
    final activeIds = holdersSnap.docs.map((d) => d.id).toList();

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final quarterRef = monthlyProfitLogsCol.doc(qKey);
      final quarterSnap = await transaction.get(quarterRef);

      if (quarterSnap.exists && quarterSnap.data()?['status'] == 'confirmed') {
        throw Exception(
          'Dividends for Q$quarter $year ($qKey) have already been distributed. Re-distribution is locked.',
        );
      }

      // Guard against overlapping legacy monthly distributions inside this quarter
      for (final mKey in coveredMonths) {
        final mSnap = await transaction.get(monthlyProfitLogsCol.doc(mKey));
        if (mSnap.exists && mSnap.data()?['status'] == 'confirmed') {
          throw Exception(
            'Cannot distribute $qKey: month $mKey inside Q$quarter $year was already confirmed/paid.',
          );
        }
      }

      // Read all active shareholder docs FIRST inside transaction
      final List<ShareholderProfile> liveHolders = [];
      for (final uid in activeIds) {
        final hSnap = await transaction.get(shareholdersCol.doc(uid));
        if (hSnap.exists && hSnap.data() != null) {
          final profile = ShareholderProfile.fromMap(hSnap.data()!, uid);
          if (profile.isActive && profile.sharesOwned > 0) {
            liveHolders.add(profile);
          }
        }
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();

      double totalAllocatedInvestorPayout = 0.0;

      for (final holder in liveHolders) {
        final dividendAmount = calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: confirmedProfit,
          investorPoolPercent: config.investorPoolPercent,
          sharesOwned: holder.sharesOwned,
          investorPoolLimit: config.investorPoolLimit,
        );
        final ownershipPct = holder.ownershipPercentage(config.totalShares);
        totalAllocatedInvestorPayout += dividendAmount;

        final divRef =
            shareholderMonthlyDividendsCol.doc('${qKey}_${holder.uid}');
        transaction.set(
          divRef,
          {
            'monthKey': qKey,
            'period': qKey,
            'periodType': 'quarterly',
            'year': year,
            'quarter': quarter,
            'coveredMonths': coveredMonths,
            'periodLabel': periodLabel,
            'shareholderUid': holder.uid,
            'shareholderName': holder.name,
            'sharesSnapshot': holder.sharesOwned,
            'ownershipPctSnapshot': ownershipPct,
            'confirmedMonthlyProfitSnapshot': confirmedProfit,
            'dividendAmountLkr': dividendAmount,
            'payoutStatus': 'unpaid',
            'settlementId': null,
            'createdAt': FieldValue.serverTimestamp(),
            'paidAt': null,
          },
          SetOptions(merge: true),
        );

        transaction.set(
          shareholdersCol.doc(holder.uid),
          {
            'unpaidDividendBalanceLkr':
                holder.unpaidDividendBalanceLkr + dividendAmount,
            'totalDividendsEarnedLkr':
                holder.totalDividendsEarnedLkr + dividendAmount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      transaction.set(
        quarterRef,
        {
          'monthKey': qKey,
          'period': qKey,
          'periodType': 'quarterly',
          'year': year,
          'month': startMonth,
          'quarter': quarter,
          'coveredMonths': coveredMonths,
          'periodLabel': periodLabel,
          'systemCalculatedRevenue': systemRevenue,
          'systemCalculatedExpenses': systemExpenses,
          'systemCalculatedProfit': systemProfit,
          'confirmedProfit': confirmedProfit,
          'totalProfit': confirmedProfit,
          'adjustmentReason': adjustmentReason.trim(),
          'companyValuationSnapshot': config.companyValuationLkr,
          'investorPoolPercentSnapshot': config.investorPoolPercent,
          'investorPoolLimitSnapshot': config.investorPoolLimit,
          'totalAllocatedInvestorPayout': totalAllocatedInvestorPayout,
          'dividendPool': totalAllocatedInvestorPayout,
          'status': 'confirmed',
          'confirmedBy': adminUid,
          'confirmedAt': FieldValue.serverTimestamp(),
          'paidAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });

    await syncShareholderSummary();

    unawaited(
      ActivityLogService.log(
        action: 'quarterly_dividend_confirmed',
        category: 'Equity',
        title: 'Quarterly Dividend Distributed ($qKey)',
        description:
            'Confirmed $periodLabel profit: LKR ${confirmedProfit.toStringAsFixed(2)}',
        targetId: qKey,
        metadata: {
          'periodKey': qKey,
          'confirmedProfit': confirmedProfit,
          'systemProfit': systemProfit,
        },
      ),
    );
  }

  // ==================== YEAR-END MANUAL BANK PAYOUT SETTLEMENT ====================

  Future<String> markShareholderDividendsAsPaid({
    required String shareholderUid,
    required String paymentReference,
    required DateTime paidDate,
    String notes = '',
    bool allowBelowMinimumOverride = false,
  }) async {
    final refText = paymentReference.trim();
    if (refText.isEmpty) {
      throw Exception('Bank transfer reference / slip number is required.');
    }

    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    // Query this user's monthly dividend docs prior to transaction (filter unpaid in Dart)
    final divSnap = await shareholderMonthlyDividendsCol
        .where('shareholderUid', isEqualTo: shareholderUid)
        .get();
    final unpaidDocIds = divSnap.docs
        .where((d) => (d.data()['payoutStatus'] ?? 'unpaid') == 'unpaid')
        .map((d) => d.id)
        .toList();

    final settlementRef = dividendSettlementsCol.doc();

    await _firestore.runTransaction((transaction) async {
      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(shareholderUid);
      final holderSnap = await transaction.get(holderRef);

      if (!holderSnap.exists || holderSnap.data() == null) {
        throw Exception('Shareholder record not found.');
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();
      final holder =
          ShareholderProfile.fromMap(holderSnap.data()!, shareholderUid);

      // Read all unpaid monthly dividend docs inside transaction
      final List<ShareholderMonthlyDividend> unpaidLogs = [];
      for (final id in unpaidDocIds) {
        final dSnap =
            await transaction.get(shareholderMonthlyDividendsCol.doc(id));
        if (dSnap.exists && dSnap.data() != null) {
          final log = ShareholderMonthlyDividend.fromMap(dSnap.data()!, id);
          if (!log.isPaid) unpaidLogs.add(log);
        }
      }

      final double logsSum =
          unpaidLogs.fold<double>(0.0, (s, l) => s + l.dividendAmountLkr);
      final double amountPaid =
          unpaidLogs.isNotEmpty ? logsSum : holder.unpaidDividendBalanceLkr;

      if (amountPaid <= 0) {
        throw Exception('This shareholder has no unpaid dividend balance.');
      }

      if (!allowBelowMinimumOverride &&
          amountPaid < config.minDividendPayoutLkr) {
        throw Exception(
          'Unpaid balance (LKR ${amountPaid.toStringAsFixed(2)}) is below the minimum year-end payout threshold (LKR ${config.minDividendPayoutLkr.toStringAsFixed(0)}).',
        );
      }

      final includedMonthKeys = unpaidLogs.map((l) => l.monthKey).toList()..sort();
      final paidTimestamp = Timestamp.fromDate(paidDate);

      transaction.set(settlementRef, {
        'shareholderUid': shareholderUid,
        'shareholderName': holder.name,
        'fiscalYear': paidDate.year,
        'amountPaidLkr': amountPaid,
        'includedMonthKeys': includedMonthKeys,
        'bankName': holder.bankName,
        'bankBranch': holder.bankBranch,
        'accountNumber': holder.accountNumber,
        'accountHolderName': holder.accountHolderName,
        'paymentReference': refText,
        'notes': notes.trim(),
        'paidBy': adminUid,
        'paidAt': paidTimestamp,
      });

      for (final log in unpaidLogs) {
        transaction.set(
          shareholderMonthlyDividendsCol.doc(log.id),
          {
            'payoutStatus': 'paid',
            'settlementId': settlementRef.id,
            'paidAt': paidTimestamp,
          },
          SetOptions(merge: true),
        );
      }

      transaction.set(
        holderRef,
        {
          'unpaidDividendBalanceLkr': 0.0,
          'totalDividendsPaidLkr': holder.totalDividendsPaidLkr + amountPaid,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });

    return settlementRef.id;
  }

  // ==================== LEGACY / REQUEST RESOLUTION ====================

  Future<void> declareDividendCycle({
    required String cycleId,
    required String periodLabel,
    required DateTime startDate,
    required DateTime endDate,
    required double grossRevenue,
    required double operatingExpenses,
    required double directorSalary,
    required double retainedReserve,
    required double taxAndAuditProvision,
  }) async {
    final cleanId = cycleId.trim();
    if (cleanId.isEmpty) throw Exception('Cycle ID is required.');

    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    final holdersSnap =
        await shareholdersCol.where('status', isEqualTo: 'active').get();
    final eligibleHolders = holdersSnap.docs
        .map((d) => ShareholderProfile.fromMap(d.data(), d.id))
        .where((h) => h.sharesOwned > 0)
        .toList();

    final distributableProfit = math.max(
      0.0,
      grossRevenue -
          operatingExpenses -
          directorSalary -
          retainedReserve -
          taxAndAuditProvision,
    );

    await _firestore.runTransaction((transaction) async {
      final cycleRef = dividendCyclesCol.doc(cleanId);
      final cycleSnap = await transaction.get(cycleRef);
      if (cycleSnap.exists) {
        throw Exception(
          'A dividend cycle with ID "$cleanId" already exists.',
        );
      }

      final eqSnap = await transaction.get(equityDocRef);
      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();

      final poolPct = config.investorPoolPercent;
      final investorPoolPayout = distributableProfit * (poolPct / 100.0);
      final dividendPerShare = config.investorPoolLimit > 0
          ? investorPoolPayout / config.investorPoolLimit
          : 0.0;

      transaction.set(
        cycleRef,
        {
          'periodLabel': periodLabel.trim(),
          'startDate': Timestamp.fromDate(startDate),
          'endDate': Timestamp.fromDate(endDate),
          'grossRevenue': grossRevenue,
          'operatingExpenses': operatingExpenses,
          'directorSalary': directorSalary,
          'retainedReserve': retainedReserve,
          'taxAndAuditProvision': taxAndAuditProvision,
          'distributableProfit': distributableProfit,
          'investorPoolPercent': poolPct,
          'investorPoolPayout': investorPoolPayout,
          'dividendPerShare': dividendPerShare,
          'status': eligibleHolders.isEmpty ? 'completed' : 'declared',
          'declaredAt': FieldValue.serverTimestamp(),
          'declaredBy': adminUid,
        },
        SetOptions(merge: true),
      );

      for (final holder in eligibleHolders) {
        final ownershipPct = holder.ownershipPercentage(config.totalShares);
        final payoutAmount = calculateProportionalMonthlyDividend(
          confirmedMonthlyProfit: distributableProfit,
          investorPoolPercent: poolPct,
          sharesOwned: holder.sharesOwned,
          investorPoolLimit: config.investorPoolLimit,
        );
        final payoutRef = dividendPayoutsCol.doc('${cleanId}_${holder.uid}');

        transaction.set(
          payoutRef,
          {
            'cycleId': cleanId,
            'periodLabel': periodLabel.trim(),
            'shareholderUid': holder.uid,
            'shareholderName': holder.name,
            'sharesSnapshot': holder.sharesOwned,
            'ownershipPct': ownershipPct,
            'payoutAmountLkr': payoutAmount,
            'status': 'pending',
            'paymentReference': '',
            'paidAt': null,
          },
          SetOptions(merge: true),
        );
      }
    });

    await syncShareholderSummary();
  }

  Future<void> markPayoutAsPaid({
    required String payoutId,
    required String paymentReference,
  }) async {
    final payoutRef = dividendPayoutsCol.doc(payoutId);
    final initialSnap = await payoutRef.get();
    if (!initialSnap.exists || initialSnap.data() == null) {
      throw Exception('Payout record not found.');
    }
    final cycleId = (initialSnap.data()!['cycleId'] ?? '').toString();

    final cyclePayoutsSnap =
        await dividendPayoutsCol.where('cycleId', isEqualTo: cycleId).get();

    await _firestore.runTransaction((transaction) async {
      final pSnap = await transaction.get(payoutRef);
      if (!pSnap.exists) throw Exception('Payout record not found.');

      transaction.set(
        payoutRef,
        {
          'status': 'paid',
          'paymentReference': paymentReference.trim(),
          'paidAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final remainingUnpaid = cyclePayoutsSnap.docs.where((d) {
        if (d.id == payoutId) return false;
        return (d.data()['status'] ?? 'pending') != 'paid';
      }).isNotEmpty;

      if (!remainingUnpaid && cycleId.isNotEmpty) {
        transaction.set(
          dividendCyclesCol.doc(cycleId),
          {'status': 'completed'},
          SetOptions(merge: true),
        );
      }
    });
  }

  Future<void> resolveShareRequest({
    required String requestId,
    required bool approve,
    required String adminNote,
    String certificateRef = '',
  }) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    final requestRef = shareRequestsCol.doc(requestId);

    await _firestore.runTransaction((transaction) async {
      final reqSnap = await transaction.get(requestRef);
      if (!reqSnap.exists || reqSnap.data() == null) {
        throw Exception('Share request not found.');
      }

      final req = ShareRequest.fromMap(reqSnap.data()!, reqSnap.id);
      if (!req.isPending) {
        throw Exception('This request has already been ${req.status}.');
      }

      if (!approve) {
        transaction.set(
          requestRef,
          {
            'status': 'rejected',
            'adminResponseNote': adminNote.trim(),
            'resolvedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        return;
      }

      final eqSnap = await transaction.get(equityDocRef);
      final holderRef = shareholdersCol.doc(req.shareholderUid);
      final holderSnap = await transaction.get(holderRef);

      if (!holderSnap.exists || holderSnap.data() == null) {
        throw Exception('Shareholder record not found.');
      }

      final config = eqSnap.exists && eqSnap.data() != null
          ? EquityConfig.fromMap(eqSnap.data()!)
          : const EquityConfig();
      final holder =
          ShareholderProfile.fromMap(holderSnap.data()!, req.shareholderUid);

      if (req.requestedShares <= 0) {
        throw Exception('Requested shares must be greater than zero.');
      }

      if (req.isBuyMore) {
        if (config.allocatedInvestorShares + req.requestedShares >
            config.investorPoolLimit) {
          throw Exception(
            'Cannot approve: only ${config.availableInvestorShares} shares available in investor pool.',
          );
        }

        final reactivating = !holder.isActive;
        if (reactivating &&
            config.activeShareholderCount + 1 > config.maxShareholders) {
          throw Exception(
            'Cannot reactivate shareholder: max ${config.maxShareholders} active shareholders reached.',
          );
        }

        final txValue = req.requestedShares * config.sharePriceLkr;
        final cert = certificateRef.trim().isNotEmpty
            ? certificateRef.trim()
            : holder.certificateNo;

        transaction.set(
          equityDocRef,
          {
            'allocatedInvestorShares':
                config.allocatedInvestorShares + req.requestedShares,
            'activeShareholderCount': reactivating
                ? config.activeShareholderCount + 1
                : config.activeShareholderCount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          holderRef,
          {
            'sharesOwned': holder.sharesOwned + req.requestedShares,
            'totalInvestedLkr': holder.totalInvestedLkr + txValue,
            'certificateNo': cert,
            'status': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        final txRef = shareTransactionsCol.doc();
        transaction.set(txRef, {
          'type': 'issue',
          'shareholderUid': req.shareholderUid,
          'shareholderName': holder.name,
          'shares': req.requestedShares,
          'pricePerShare': config.sharePriceLkr,
          'totalValueLkr': txValue,
          'certificateRef': cert,
          'notes': adminNote.trim().isNotEmpty
              ? 'Approved buy-more request: ${adminNote.trim()}'
              : 'Approved shareholder buy-more request',
          'performedBy': adminUid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      } else {
        if (req.requestedShares > holder.sharesOwned) {
          throw Exception(
            'Cannot approve buy-back: shareholder owns ${holder.sharesOwned} shares.',
          );
        }

        final txValue = req.requestedShares * config.sharePriceLkr;
        final newOwned = holder.sharesOwned - req.requestedShares;
        final newInvested = math.max(0.0, holder.totalInvestedLkr - txValue);
        final isFullExit = newOwned == 0;
        final cert = certificateRef.trim().isNotEmpty
            ? certificateRef.trim()
            : holder.certificateNo;

        transaction.set(
          equityDocRef,
          {
            'allocatedInvestorShares':
                math.max(0, config.allocatedInvestorShares - req.requestedShares),
            'activeShareholderCount': (isFullExit && holder.isActive)
                ? math.max(0, config.activeShareholderCount - 1)
                : config.activeShareholderCount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          holderRef,
          {
            'sharesOwned': newOwned,
            'totalInvestedLkr': newInvested,
            'status': isFullExit ? 'exited' : holder.status,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        final txRef = shareTransactionsCol.doc();
        transaction.set(txRef, {
          'type': 'buyback',
          'shareholderUid': req.shareholderUid,
          'shareholderName': holder.name,
          'shares': req.requestedShares,
          'pricePerShare': config.sharePriceLkr,
          'totalValueLkr': txValue,
          'certificateRef': cert,
          'notes': adminNote.trim().isNotEmpty
              ? 'Approved buy-back request: ${adminNote.trim()}'
              : 'Approved shareholder buy-back request',
          'performedBy': adminUid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }

      transaction.set(
        requestRef,
        {
          'status': 'approved',
          'adminResponseNote': adminNote.trim(),
          'resolvedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }
}
