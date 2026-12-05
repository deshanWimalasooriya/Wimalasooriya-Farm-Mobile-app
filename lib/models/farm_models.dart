import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}

/// Calculates the customer's loyalty tier based on lifetime eggs purchased.
String calculateLoyaltyTier(int lifetimeEggs) {
  if (lifetimeEggs >= 15000) return 'Platinum';
  if (lifetimeEggs >= 5000) return 'Gold';
  if (lifetimeEggs >= 1000) return 'Silver';
  if (lifetimeEggs >= 1) return 'Bronze';
  return 'None';
}

/// Computes newly earned Egg Bag free eggs (1 per 100) and updated remainder
/// carry-over (`0..99`) from `currentCarryOver + purchasedEggs`.
({int earnedBagEggs, int newCarryOver}) computeEggBagDelta({
  required int currentCarryOver,
  required int purchasedEggs,
}) {
  final safeCarry = currentCarryOver < 0 ? 0 : currentCarryOver;
  final safePurchased = purchasedEggs < 0 ? 0 : purchasedEggs;
  final totalEligible = safeCarry + safePurchased;
  return (
    earnedBagEggs: totalEligible ~/ 100,
    newCarryOver: totalEligible % 100,
  );
}

class AppUser {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String phone;
  final String nic;
  final String farmBranch;
  final String? shopName;
  final String? shopAddress;
  final double? latitude;
  final double? longitude;
  final String? avatarUrl;
  final String? visiblePassword;
  final bool hasChangedPassword;
  final DateTime? createdAt;
  final int loyaltyPoints;
  final int lifetimeEggsPurchased;
  final String loyaltyTier;
  final int eggBagBalance;
  final int eggBagCarryOver;
  final int totalEggBagClaimed;

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.nic = '',
    this.farmBranch = 'Main Farm — Kurunegala',
    this.shopName,
    this.shopAddress,
    this.latitude,
    this.longitude,
    this.avatarUrl,
    this.visiblePassword,
    this.hasChangedPassword = false,
    this.createdAt,
    this.loyaltyPoints = 0,
    this.lifetimeEggsPurchased = 0,
    this.loyaltyTier = 'None',
    this.eggBagBalance = 0,
    this.eggBagCarryOver = 0,
    this.totalEggBagClaimed = 0,
  });

  String get shopNameOrName => (shopName != null && shopName!.trim().isNotEmpty) ? shopName!.trim() : name;
  bool get hasGps => latitude != null && longitude != null;
  String get effectiveLoyaltyTier {
    final trimmed = loyaltyTier.trim();
    if (trimmed.isEmpty) return calculateLoyaltyTier(lifetimeEggsPurchased);
    return trimmed;
  }

  factory AppUser.fromMap(Map<String, dynamic> data, String id) {
    final lifetime = (data['lifetimeEggsPurchased'] as num?)?.toInt() ?? 0;
    final rawTier = data['loyaltyTier']?.toString().trim() ?? '';
    return AppUser(
      uid: id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      role: data['role'] ?? 'Customer',
      phone: data['phone'] ?? '',
      nic: data['nic'] ?? '',
      farmBranch: data['farmBranch'] ?? 'Main Farm — Kurunegala',
      shopName: data['shopName'],
      shopAddress: data['shopAddress'],
      latitude: data['latitude'] != null ? (data['latitude'] as num).toDouble() : null,
      longitude: data['longitude'] != null ? (data['longitude'] as num).toDouble() : null,
      avatarUrl: data['avatarUrl'],
      visiblePassword: data['visiblePassword'],
      hasChangedPassword: (data['hasChangedPassword'] ?? false) as bool,
      createdAt: parseDateTime(data['createdAt']),
      loyaltyPoints: (data['loyaltyPoints'] as num?)?.toInt() ?? 0,
      lifetimeEggsPurchased: lifetime,
      loyaltyTier: rawTier.isNotEmpty ? rawTier : calculateLoyaltyTier(lifetime),
      eggBagBalance: (data['eggBagBalance'] as num?)?.toInt() ?? 0,
      eggBagCarryOver: (data['eggBagCarryOver'] as num?)?.toInt() ?? 0,
      totalEggBagClaimed: (data['totalEggBagClaimed'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'phone': phone,
      'nic': nic,
      'farmBranch': farmBranch,
      'shopName': shopName,
      'shopAddress': shopAddress,
      'latitude': latitude,
      'longitude': longitude,
      'avatarUrl': avatarUrl,
      'visiblePassword': visiblePassword,
      'hasChangedPassword': hasChangedPassword,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'loyaltyPoints': loyaltyPoints,
      'lifetimeEggsPurchased': lifetimeEggsPurchased,
      'loyaltyTier': loyaltyTier,
      'eggBagBalance': eggBagBalance,
      'eggBagCarryOver': eggBagCarryOver,
      'totalEggBagClaimed': totalEggBagClaimed,
    };
  }

  AppUser copyWith({
    String? uid,
    String? name,
    String? email,
    String? role,
    String? phone,
    String? nic,
    String? farmBranch,
    String? shopName,
    String? shopAddress,
    double? latitude,
    double? longitude,
    String? avatarUrl,
    String? visiblePassword,
    bool? hasChangedPassword,
    DateTime? createdAt,
    int? loyaltyPoints,
    int? lifetimeEggsPurchased,
    String? loyaltyTier,
    int? eggBagBalance,
    int? eggBagCarryOver,
    int? totalEggBagClaimed,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      nic: nic ?? this.nic,
      farmBranch: farmBranch ?? this.farmBranch,
      shopName: shopName ?? this.shopName,
      shopAddress: shopAddress ?? this.shopAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      visiblePassword: visiblePassword ?? this.visiblePassword,
      hasChangedPassword: hasChangedPassword ?? this.hasChangedPassword,
      createdAt: createdAt ?? this.createdAt,
      loyaltyPoints: loyaltyPoints ?? this.loyaltyPoints,
      lifetimeEggsPurchased: lifetimeEggsPurchased ?? this.lifetimeEggsPurchased,
      loyaltyTier: loyaltyTier ?? this.loyaltyTier,
      eggBagBalance: eggBagBalance ?? this.eggBagBalance,
      eggBagCarryOver: eggBagCarryOver ?? this.eggBagCarryOver,
      totalEggBagClaimed: totalEggBagClaimed ?? this.totalEggBagClaimed,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUser && runtimeType == other.runtimeType && uid == other.uid;

  @override
  int get hashCode => uid.hashCode;
}

class FarmMetrics {
  final int currentHenCount;
  final int todayEggCount;
  final int feedPacketStock;
  final double unitEggPrice;
  final DateTime? updatedAt;

  FarmMetrics({
    required this.currentHenCount,
    required this.todayEggCount,
    required this.feedPacketStock,
    required this.unitEggPrice,
    this.updatedAt,
  });

  factory FarmMetrics.fromMap(Map<String, dynamic> data) {
    return FarmMetrics(
      currentHenCount: (data['currentHenCount'] ?? 0) as int,
      todayEggCount: (data['todayEggCount'] ?? 0) as int,
      feedPacketStock: (data['feedPacketStock'] ?? 0) as int,
      unitEggPrice: ((data['unitEggPrice'] ?? 40.0) as num).toDouble(),
      updatedAt: parseDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'currentHenCount': currentHenCount,
      'todayEggCount': todayEggCount,
      'feedPacketStock': feedPacketStock,
      'unitEggPrice': unitEggPrice,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class FlockLedgerEntry {
  final String id;
  final String action; // 'add' | 'remove'
  final int count;
  final String reason; // 'New Batch', 'Remove', 'Natural Death', 'Culled', 'Sold', 'Reset to 0'
  final DateTime? timestamp;
  final String loggedBy;

  FlockLedgerEntry({
    required this.id,
    required this.action,
    required this.count,
    required this.reason,
    this.timestamp,
    required this.loggedBy,
  });

  factory FlockLedgerEntry.fromMap(Map<String, dynamic> data, String id) {
    return FlockLedgerEntry(
      id: id,
      action: data['action'] ?? 'add',
      count: (data['count'] ?? 0) as int,
      reason: data['reason'] ?? '',
      timestamp: parseDateTime(data['timestamp']),
      loggedBy: data['loggedBy'] ?? 'Staff',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'action': action,
      'count': count,
      'reason': reason,
      'timestamp': FieldValue.serverTimestamp(),
      'loggedBy': loggedBy,
    };
  }
}

class EggLogEntry {
  final String id;
  final String type; // 'production' | 'sale' | 'home_usage' | 'breakage'
  final int count;
  final int producedCount;
  final int soldCount;
  final int brokenCount;
  final int spoiledCount;
  final String notes;
  final String loggedBy;
  final DateTime? timestamp;

  EggLogEntry({
    required this.id,
    this.type = 'production',
    int? count,
    required this.producedCount,
    this.soldCount = 0,
    this.brokenCount = 0,
    this.spoiledCount = 0,
    this.notes = '',
    required this.loggedBy,
    this.timestamp,
  }) : count = count ??
            (producedCount > 0
                ? producedCount
                : (soldCount > 0 ? soldCount : brokenCount));

  bool get isReduction => type == 'home_usage' || type == 'breakage';

  factory EggLogEntry.fromMap(Map<String, dynamic> data, String id) {
    final prod = (data['producedCount'] as num?)?.toInt() ?? 0;
    final sold = (data['soldCount'] as num?)?.toInt() ?? 0;
    final broken = (data['brokenCount'] as num?)?.toInt() ?? 0;
    final rawType = data['type']?.toString() ?? '';
    final resolvedType = rawType.isNotEmpty
        ? rawType
        : (sold > 0
            ? 'sale'
            : (broken > 0 ? 'breakage' : 'production'));
    final resolvedCount = (data['count'] as num?)?.toInt() ??
        (prod > 0 ? prod : (sold > 0 ? sold : broken));

    return EggLogEntry(
      id: id,
      type: resolvedType,
      count: resolvedCount,
      producedCount: prod,
      soldCount: sold,
      brokenCount: broken,
      spoiledCount: (data['spoiledCount'] as num?)?.toInt() ?? 0,
      notes: (data['notes'] ?? '').toString(),
      loggedBy: data['loggedBy'] ?? 'Staff',
      timestamp: parseDateTime(data['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'count': count,
      'producedCount': producedCount,
      'soldCount': soldCount,
      'brokenCount': brokenCount,
      'spoiledCount': spoiledCount,
      'notes': notes,
      'loggedBy': loggedBy,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

class FeedMedicineLog {
  final String id;
  final String type; // 'feed' | 'medicine'
  final int packetCount;
  final double totalCost;
  final String description;
  final DateTime? timestamp;

  FeedMedicineLog({
    required this.id,
    required this.type,
    this.packetCount = 0,
    required this.totalCost,
    required this.description,
    this.timestamp,
  });

  factory FeedMedicineLog.fromMap(Map<String, dynamic> data, String id) {
    return FeedMedicineLog(
      id: id,
      type: data['type'] ?? 'feed',
      packetCount: (data['packetCount'] ?? 0) as int,
      totalCost: ((data['totalCost'] ?? 0.0) as num).toDouble(),
      description: data['description'] ?? '',
      timestamp: parseDateTime(data['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'packetCount': packetCount,
      'totalCost': totalCost,
      'description': description,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

class FinancialTransaction {
  final String id;
  final String type; // 'income' | 'expense'
  final String category; // 'Eggs' | 'Salary Payments' | 'Maintenance' | 'Food & Meds' | 'Other'
  final double amount;
  final String description;
  final String? vehicleId;
  final String? regNumber;
  final String? driverId;
  final String? driverName;
  final int? odometer;
  final int? eggQuantity;
  final String? saleDescription;
  final DateTime? timestamp;

  FinancialTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.amount,
    required this.description,
    this.vehicleId,
    this.regNumber,
    this.driverId,
    this.driverName,
    this.odometer,
    this.eggQuantity,
    this.saleDescription,
    this.timestamp,
  });

  factory FinancialTransaction.fromMap(Map<String, dynamic> data, String id) {
    final rawSaleDesc = data['saleDescription']?.toString().trim();
    return FinancialTransaction(
      id: id,
      type: data['type'] ?? 'income',
      category: data['category'] ?? 'Eggs',
      amount: ((data['amount'] ?? 0.0) as num).toDouble(),
      description: data['description'] ?? '',
      vehicleId: data['vehicleId'],
      regNumber: data['regNumber'],
      driverId: data['driverId'],
      driverName: data['driverName'],
      odometer: data['odometer'] != null ? (data['odometer'] as num).toInt() : null,
      eggQuantity: (data['eggQuantity'] as num?)?.toInt() ?? (data['eggsSold'] as num?)?.toInt(),
      saleDescription: (rawSaleDesc != null && rawSaleDesc.isNotEmpty) ? rawSaleDesc : null,
      timestamp: parseDateTime(data['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'category': category,
      'amount': amount,
      'description': description,
      'vehicleId': vehicleId,
      'regNumber': regNumber,
      'driverId': driverId,
      'driverName': driverName,
      'odometer': odometer,
      if (eggQuantity != null) 'eggQuantity': eggQuantity,
      if (saleDescription != null && saleDescription!.isNotEmpty) 'saleDescription': saleDescription,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

class Worker {
  final String workerId;
  final String name;
  final int age;
  final String nic;
  final String phone;
  final String role; // Manager, Collector, Driver, Supervisor, or dynamic role
  final double monthlySalary;
  final String? groupId;
  final String? groupName;
  final String qrPayload;
  final String? photoUrl;
  final bool isActive;
  final String? lastPaidMonth;
  final String? visiblePassword;
  final bool hasChangedPassword;
  final DateTime? joinedDate;
  final DateTime? createdAt;

  Worker({
    required this.workerId,
    required this.name,
    this.age = 30,
    this.nic = '',
    this.phone = '',
    required this.role,
    required this.monthlySalary,
    this.groupId,
    this.groupName,
    required this.qrPayload,
    this.photoUrl,
    this.isActive = true,
    this.lastPaidMonth,
    this.visiblePassword,
    this.hasChangedPassword = false,
    this.joinedDate,
    this.createdAt,
  });

  factory Worker.fromMap(Map<String, dynamic> data, String id) {
    return Worker(
      workerId: id,
      name: data['name'] ?? '',
      age: (data['age'] ?? 30) as int,
      nic: data['nic'] ?? '',
      phone: data['phone'] ?? '',
      role: data['role'] ?? 'Collector',
      monthlySalary: ((data['monthlySalary'] ?? 0.0) as num).toDouble(),
      groupId: data['groupId'],
      groupName: data['groupName'],
      qrPayload: data['qrPayload'] ?? id,
      photoUrl: data['photoUrl'],
      isActive: (data['isActive'] ?? true) as bool,
      lastPaidMonth: data['lastPaidMonth'],
      visiblePassword: data['visiblePassword'],
      hasChangedPassword: (data['hasChangedPassword'] ?? false) as bool,
      joinedDate: parseDateTime(data['joinedDate']),
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'workerId': workerId,
      'name': name,
      'age': age,
      'nic': nic,
      'phone': phone,
      'role': role,
      'monthlySalary': monthlySalary,
      'groupId': groupId,
      'groupName': groupName,
      'qrPayload': qrPayload,
      'photoUrl': photoUrl,
      'isActive': isActive,
      'lastPaidMonth': lastPaidMonth,
      'visiblePassword': visiblePassword,
      'hasChangedPassword': hasChangedPassword,
      'joinedDate': joinedDate != null ? Timestamp.fromDate(joinedDate!) : FieldValue.serverTimestamp(),
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Worker && runtimeType == other.runtimeType && workerId == other.workerId;

  @override
  int get hashCode => workerId.hashCode;
}

class LaborGroup {
  final String id;
  final String name;
  final String supervisor;
  final String description;
  final List<String> memberWorkerIds;
  final DateTime? createdAt;

  LaborGroup({
    required this.id,
    required this.name,
    required this.supervisor,
    this.description = '',
    this.memberWorkerIds = const [],
    this.createdAt,
  });

  factory LaborGroup.fromMap(Map<String, dynamic> data, String id) {
    final rawMembers = data['memberWorkerIds'];
    List<String> members = [];
    if (rawMembers is List) {
      members = rawMembers.map((e) => e.toString()).toList();
    }
    return LaborGroup(
      id: id,
      name: data['name'] ?? '',
      supervisor: data['supervisor'] ?? '',
      description: data['description'] ?? '',
      memberWorkerIds: members,
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'supervisor': supervisor,
      'description': description,
      'memberWorkerIds': memberWorkerIds,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LaborGroup && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class DailyTask {
  final String id;
  final String title;
  final bool isCompleted;
  final String date;
  final DateTime? createdAt;

  DailyTask({
    required this.id,
    required this.title,
    required this.isCompleted,
    required this.date,
    this.createdAt,
  });

  factory DailyTask.fromMap(Map<String, dynamic> data, String id) {
    return DailyTask(
      id: id,
      title: data['title'] ?? '',
      isCompleted: (data['isCompleted'] ?? false) as bool,
      date: data['date'] ?? '',
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'isCompleted': isCompleted,
      'date': date,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyTask && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class BulkOrder {
  final String id;
  final String clientName;
  final int eggQuantity;
  final double totalPrice;
  final String status; // 'Pending' | 'Processing' | 'Dispatched'
  final DateTime? createdAt;

  BulkOrder({
    required this.id,
    required this.clientName,
    required this.eggQuantity,
    required this.totalPrice,
    required this.status,
    this.createdAt,
  });

  factory BulkOrder.fromMap(Map<String, dynamic> data, String id) {
    return BulkOrder(
      id: id,
      clientName: data['clientName'] ?? '',
      eggQuantity: (data['eggQuantity'] ?? 0) as int,
      totalPrice: ((data['totalPrice'] ?? 0.0) as num).toDouble(),
      status: data['status'] ?? 'Pending',
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientName': clientName,
      'eggQuantity': eggQuantity,
      'totalPrice': totalPrice,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

class Vehicle {
  final String vehicleId;
  final String regNumber; // e.g. CP CAA-1234
  final String vehicleType; // Lorry, Tractor, Van, Bike, Three-Wheeler
  final String makeModel;
  final String chassisNo;
  final String fuelType; // Diesel, Petrol, Electric
  final String? groupId;
  final String? groupName;

  // Sri Lankan Legal Compliance Documents
  final String insurancePolicyNo;
  final String insuranceType; // Comprehensive, Third Party
  final DateTime? insuranceExpiryDate;
  final String revenueLicenseNo;
  final DateTime? revenueLicenseExpiryDate;
  final String ecoTestNo;
  final DateTime? ecoTestExpiryDate;
  final String fitnessCertNo;
  final DateTime? fitnessCertExpiryDate;

  // Operational State
  final String status; // 'Active', 'Inactive', 'Under Maintenance'
  final bool manualStatusOverride;
  final List<String> assignedDriverIds;
  final List<String> assignedDriverNames;
  final DateTime? createdAt;

  Vehicle({
    required this.vehicleId,
    required this.regNumber,
    this.vehicleType = 'Lorry',
    this.makeModel = '',
    this.chassisNo = '',
    this.fuelType = 'Diesel',
    this.groupId,
    this.groupName,
    this.insurancePolicyNo = '',
    this.insuranceType = 'Comprehensive',
    this.insuranceExpiryDate,
    this.revenueLicenseNo = '',
    this.revenueLicenseExpiryDate,
    this.ecoTestNo = '',
    this.ecoTestExpiryDate,
    this.fitnessCertNo = '',
    this.fitnessCertExpiryDate,
    this.status = 'Active',
    this.manualStatusOverride = false,
    this.assignedDriverIds = const [],
    this.assignedDriverNames = const [],
    this.createdAt,
  });

  bool get isInsuranceExpired => insuranceExpiryDate != null && insuranceExpiryDate!.isBefore(DateTime.now());
  bool get isRevenueLicenseExpired => revenueLicenseExpiryDate != null && revenueLicenseExpiryDate!.isBefore(DateTime.now());
  bool get isEcoTestExpired => ecoTestExpiryDate != null && ecoTestExpiryDate!.isBefore(DateTime.now());
  bool get isFitnessExpired => fitnessCertExpiryDate != null && fitnessCertExpiryDate!.isBefore(DateTime.now());
  bool get isAnyDocumentExpired => isInsuranceExpired || isRevenueLicenseExpired || isEcoTestExpired || isFitnessExpired;

  String get effectiveStatus {
    if (isAnyDocumentExpired) return 'Inactive (Document Expired)';
    return status;
  }

  List<Map<String, dynamic>> get expiringDocuments {
    final now = DateTime.now();
    final List<Map<String, dynamic>> list = [];

    void checkDoc(String name, DateTime? expiry) {
      if (expiry == null) return;
      final diff = expiry.difference(now).inDays;
      if (expiry.isBefore(now)) {
        list.add({
          'name': name,
          'daysLeft': diff,
          'isExpired': true,
          'date': expiry,
        });
      } else if (diff <= 10) {
        list.add({
          'name': name,
          'daysLeft': diff,
          'isExpired': false,
          'date': expiry,
        });
      }
    }

    checkDoc('Vehicle Insurance', insuranceExpiryDate);
    checkDoc('Revenue License (ආදායම් බලපත්‍රය)', revenueLicenseExpiryDate);
    checkDoc('Eco Test (දුම් සහතිකය)', ecoTestExpiryDate);
    checkDoc('Fitness Certificate (යෝග්‍යතා සහතිකය)', fitnessCertExpiryDate);

    return list;
  }

  factory Vehicle.fromMap(Map<String, dynamic> data, String id) {
    final rawDriverIds = data['assignedDriverIds'];
    List<String> driverIds = [];
    if (rawDriverIds is List) {
      driverIds = rawDriverIds.map((e) => e.toString()).toList();
    }

    final rawDriverNames = data['assignedDriverNames'];
    List<String> driverNames = [];
    if (rawDriverNames is List) {
      driverNames = rawDriverNames.map((e) => e.toString()).toList();
    } else if (data['driverName'] != null && data['driverName'].toString().isNotEmpty) {
      driverNames = [data['driverName'].toString()];
    }

    return Vehicle(
      vehicleId: id,
      regNumber: data['regNumber'] ?? '',
      vehicleType: data['vehicleType'] ?? data['type'] ?? 'Lorry',
      makeModel: data['makeModel'] ?? '',
      chassisNo: data['chassisNo'] ?? '',
      fuelType: data['fuelType'] ?? 'Diesel',
      groupId: data['groupId'],
      groupName: data['groupName'],
      insurancePolicyNo: data['insurancePolicyNo'] ?? '',
      insuranceType: data['insuranceType'] ?? 'Comprehensive',
      insuranceExpiryDate: parseDateTime(data['insuranceExpiryDate']) ?? parseDateTime(data['insuranceExpiry']),
      revenueLicenseNo: data['revenueLicenseNo'] ?? '',
      revenueLicenseExpiryDate: parseDateTime(data['revenueLicenseExpiryDate']),
      ecoTestNo: data['ecoTestNo'] ?? '',
      ecoTestExpiryDate: parseDateTime(data['ecoTestExpiryDate']),
      fitnessCertNo: data['fitnessCertNo'] ?? '',
      fitnessCertExpiryDate: parseDateTime(data['fitnessCertExpiryDate']),
      status: data['status'] ?? 'Active',
      manualStatusOverride: (data['manualStatusOverride'] ?? false) as bool,
      assignedDriverIds: driverIds,
      assignedDriverNames: driverNames,
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'regNumber': regNumber,
      'vehicleType': vehicleType,
      'type': vehicleType, // Backward-compatibility
      'makeModel': makeModel,
      'chassisNo': chassisNo,
      'fuelType': fuelType,
      'groupId': groupId,
      'groupName': groupName,
      'insurancePolicyNo': insurancePolicyNo,
      'insuranceType': insuranceType,
      'insuranceExpiryDate': insuranceExpiryDate != null ? Timestamp.fromDate(insuranceExpiryDate!) : null,
      'revenueLicenseNo': revenueLicenseNo,
      'revenueLicenseExpiryDate': revenueLicenseExpiryDate != null ? Timestamp.fromDate(revenueLicenseExpiryDate!) : null,
      'ecoTestNo': ecoTestNo,
      'ecoTestExpiryDate': ecoTestExpiryDate != null ? Timestamp.fromDate(ecoTestExpiryDate!) : null,
      'fitnessCertNo': fitnessCertNo,
      'fitnessCertExpiryDate': fitnessCertExpiryDate != null ? Timestamp.fromDate(fitnessCertExpiryDate!) : null,
      'status': status,
      'manualStatusOverride': manualStatusOverride,
      'assignedDriverIds': assignedDriverIds,
      'assignedDriverNames': assignedDriverNames,
      'driverName': assignedDriverNames.isNotEmpty ? assignedDriverNames.first : '',
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Vehicle && runtimeType == other.runtimeType && vehicleId == other.vehicleId;

  @override
  int get hashCode => vehicleId.hashCode;
}

class VehicleGroup {
  final String id;
  final String name;
  final String description;
  final List<String> vehicleIds;
  final DateTime? createdAt;

  VehicleGroup({
    required this.id,
    required this.name,
    this.description = '',
    this.vehicleIds = const [],
    this.createdAt,
  });

  factory VehicleGroup.fromMap(Map<String, dynamic> data, String id) {
    final rawVehicles = data['vehicleIds'];
    List<String> vehicles = [];
    if (rawVehicles is List) {
      vehicles = rawVehicles.map((e) => e.toString()).toList();
    }
    return VehicleGroup(
      id: id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      vehicleIds: vehicles,
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'vehicleIds': vehicleIds,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VehicleGroup && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class VehicleMaintenanceLog {
  final String id;
  final String vehicleId;
  final String regNumber;
  final String driverId;
  final String driverName;
  final String maintenanceType;
  final String description;
  final double cost;
  final int? odometer;
  final DateTime? timestamp;

  VehicleMaintenanceLog({
    required this.id,
    required this.vehicleId,
    required this.regNumber,
    this.driverId = '',
    this.driverName = '',
    required this.maintenanceType,
    required this.description,
    required this.cost,
    this.odometer,
    this.timestamp,
  });

  factory VehicleMaintenanceLog.fromMap(Map<String, dynamic> data, String id) {
    return VehicleMaintenanceLog(
      id: id,
      vehicleId: data['vehicleId'] ?? '',
      regNumber: data['regNumber'] ?? '',
      driverId: data['driverId'] ?? '',
      driverName: data['driverName'] ?? '',
      maintenanceType: data['maintenanceType'] ?? 'General Service',
      description: data['description'] ?? '',
      cost: ((data['cost'] ?? 0.0) as num).toDouble(),
      odometer: data['odometer'] != null ? (data['odometer'] as num).toInt() : null,
      timestamp: parseDateTime(data['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'regNumber': regNumber,
      'driverId': driverId,
      'driverName': driverName,
      'maintenanceType': maintenanceType,
      'description': description,
      'cost': cost,
      'odometer': odometer,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

class FarmSettings {
  final String companyName;
  final String address;
  final String contactNumber;
  final double unitEggPrice;
  final int maxHenCapacity;
  final DateTime? updatedAt;

  FarmSettings({
    this.companyName = 'Wimalasooriya Farms (Pvt) Ltd',
    this.address = 'Kurunegala, Sri Lanka',
    this.contactNumber = '+94 77 123 4567',
    this.unitEggPrice = 40.0,
    this.maxHenCapacity = 10000,
    this.updatedAt,
  });

  factory FarmSettings.fromMap(Map<String, dynamic> data) {
    return FarmSettings(
      companyName: data['companyName'] ?? 'Wimalasooriya Farms (Pvt) Ltd',
      address: data['address'] ?? 'Kurunegala, Sri Lanka',
      contactNumber: data['contactNumber'] ?? '+94 77 123 4567',
      unitEggPrice: ((data['unitEggPrice'] ?? 40.0) as num).toDouble(),
      maxHenCapacity: (data['maxHenCapacity'] ?? 10000) as int,
      updatedAt: parseDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'companyName': companyName,
      'address': address,
      'contactNumber': contactNumber,
      'unitEggPrice': unitEggPrice,
      'maxHenCapacity': maxHenCapacity,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  FarmSettings copyWith({
    String? companyName,
    String? address,
    String? contactNumber,
    double? unitEggPrice,
    int? maxHenCapacity,
    DateTime? updatedAt,
  }) {
    return FarmSettings(
      companyName: companyName ?? this.companyName,
      address: address ?? this.address,
      contactNumber: contactNumber ?? this.contactNumber,
      unitEggPrice: unitEggPrice ?? this.unitEggPrice,
      maxHenCapacity: maxHenCapacity ?? this.maxHenCapacity,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FarmSettings &&
          runtimeType == other.runtimeType &&
          companyName == other.companyName &&
          address == other.address &&
          contactNumber == other.contactNumber &&
          unitEggPrice == other.unitEggPrice &&
          maxHenCapacity == other.maxHenCapacity;

  @override
  int get hashCode => Object.hash(companyName, address, contactNumber, unitEggPrice, maxHenCapacity);
}

class CustomerOrder {
  final String orderId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String shopName;
  final String shopAddress;
  final double? latitude;
  final double? longitude;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String status; // 'Pending' | 'Accepted' | 'Assigned' | 'Delivered' | 'Rejected'
  final DateTime? timestamp;
  final DateTime? acceptedAt;
  final DateTime? dispatchedAt;
  final DateTime? deliveredAt;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final bool loyaltyCredited;
  final int earnedBagEggs;

  CustomerOrder({
    required this.orderId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.shopName,
    required this.shopAddress,
    this.latitude,
    this.longitude,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.status = 'Pending',
    this.timestamp,
    this.acceptedAt,
    this.dispatchedAt,
    this.deliveredAt,
    this.rejectedAt,
    this.rejectionReason,
    this.loyaltyCredited = false,
    this.earnedBagEggs = 0,
  });

  factory CustomerOrder.fromMap(Map<String, dynamic> data, String id) {
    return CustomerOrder(
      orderId: data['orderId'] ?? id,
      customerId: data['customerId'] ?? '',
      customerName: data['customerName'] ?? '',
      customerPhone: data['customerPhone'] ?? '',
      shopName: data['shopName'] ?? '',
      shopAddress: data['shopAddress'] ?? '',
      latitude: data['latitude'] != null ? (data['latitude'] as num).toDouble() : null,
      longitude: data['longitude'] != null ? (data['longitude'] as num).toDouble() : null,
      quantity: (data['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: ((data['unitPrice'] ?? 0.0) as num).toDouble(),
      totalPrice: ((data['totalPrice'] ?? 0.0) as num).toDouble(),
      status: data['status'] ?? 'Pending',
      timestamp: parseDateTime(data['timestamp']),
      acceptedAt: parseDateTime(data['acceptedAt']),
      dispatchedAt: parseDateTime(data['dispatchedAt']),
      deliveredAt: parseDateTime(data['deliveredAt']),
      rejectedAt: parseDateTime(data['rejectedAt']),
      rejectionReason: data['rejectionReason'] as String?,
      loyaltyCredited: (data['loyaltyCredited'] ?? false) as bool,
      earnedBagEggs: (data['earnedBagEggs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'orderId': orderId,
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'shopName': shopName,
      'shopAddress': shopAddress,
      'latitude': latitude,
      'longitude': longitude,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'totalPrice': totalPrice,
      'status': status,
      'timestamp': timestamp != null ? Timestamp.fromDate(timestamp!) : FieldValue.serverTimestamp(),
      if (acceptedAt != null) 'acceptedAt': Timestamp.fromDate(acceptedAt!),
      if (dispatchedAt != null) 'dispatchedAt': Timestamp.fromDate(dispatchedAt!),
      if (deliveredAt != null) 'deliveredAt': Timestamp.fromDate(deliveredAt!),
      if (rejectedAt != null) 'rejectedAt': Timestamp.fromDate(rejectedAt!),
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      'loyaltyCredited': loyaltyCredited,
      'earnedBagEggs': earnedBagEggs,
    };
  }

  CustomerOrder copyWith({
    String? orderId,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? shopName,
    String? shopAddress,
    double? latitude,
    double? longitude,
    int? quantity,
    double? unitPrice,
    double? totalPrice,
    String? status,
    DateTime? timestamp,
    DateTime? acceptedAt,
    DateTime? dispatchedAt,
    DateTime? deliveredAt,
    DateTime? rejectedAt,
    String? rejectionReason,
    bool? loyaltyCredited,
    int? earnedBagEggs,
  }) {
    return CustomerOrder(
      orderId: orderId ?? this.orderId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      shopName: shopName ?? this.shopName,
      shopAddress: shopAddress ?? this.shopAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      totalPrice: totalPrice ?? this.totalPrice,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      dispatchedAt: dispatchedAt ?? this.dispatchedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      loyaltyCredited: loyaltyCredited ?? this.loyaltyCredited,
      earnedBagEggs: earnedBagEggs ?? this.earnedBagEggs,
    );
  }
}

class EggBagClaim {
  final String claimId;
  final String customerId;
  final String customerName;
  final int claimedCount;
  final String status; // 'pending' | 'fulfilled'
  final DateTime? createdAt;
  final DateTime? fulfilledAt;
  final bool deductedFromInventory;
  final bool totalClaimedRecorded;

  EggBagClaim({
    required this.claimId,
    required this.customerId,
    required this.customerName,
    required this.claimedCount,
    this.status = 'pending',
    this.createdAt,
    this.fulfilledAt,
    this.deductedFromInventory = false,
    this.totalClaimedRecorded = false,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isFulfilled => status.toLowerCase() == 'fulfilled';

  factory EggBagClaim.fromMap(Map<String, dynamic> data, String id) {
    return EggBagClaim(
      claimId: (data['claimId'] ?? id).toString(),
      customerId: (data['customerId'] ?? '').toString(),
      customerName: (data['customerName'] ?? '').toString(),
      claimedCount: (data['claimedCount'] as num?)?.toInt() ?? 0,
      status: (data['status'] ?? 'pending').toString(),
      createdAt: parseDateTime(data['createdAt']),
      fulfilledAt: parseDateTime(data['fulfilledAt']),
      deductedFromInventory: (data['deductedFromInventory'] ?? false) as bool,
      totalClaimedRecorded: (data['totalClaimedRecorded'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'claimId': claimId,
      'customerId': customerId,
      'customerName': customerName,
      'claimedCount': claimedCount,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      if (fulfilledAt != null) 'fulfilledAt': Timestamp.fromDate(fulfilledAt!),
      'deductedFromInventory': deductedFromInventory,
      'totalClaimedRecorded': totalClaimedRecorded,
    };
  }
}

class FarmNotification {
  final String id;
  final String recipientId; // UID or 'admin'
  final String title;
  final String message;
  final String? orderId;
  final String type; // 'order_placed' | 'order_accepted' | 'order_rejected' | 'general'
  final bool isRead;
  final DateTime? timestamp;

  FarmNotification({
    required this.id,
    required this.recipientId,
    required this.title,
    required this.message,
    this.orderId,
    this.type = 'general',
    this.isRead = false,
    this.timestamp,
  });

  factory FarmNotification.fromMap(Map<String, dynamic> data, String id) {
    return FarmNotification(
      id: id,
      recipientId: data['recipientId'] ?? '',
      title: data['title'] ?? '',
      message: data['message'] ?? '',
      orderId: data['orderId'],
      type: data['type'] ?? 'general',
      isRead: (data['isRead'] ?? false) as bool,
      timestamp: parseDateTime(data['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'recipientId': recipientId,
      'title': title,
      'message': message,
      'orderId': orderId,
      'type': type,
      'isRead': isRead,
      'timestamp': timestamp != null ? Timestamp.fromDate(timestamp!) : FieldValue.serverTimestamp(),
    };
  }
}

class CatalogItem {
  final String name;
  final String description;

  CatalogItem({required this.name, required this.description});

  factory CatalogItem.fromMap(Map<String, dynamic> data) {
    return CatalogItem(
      name: data['name'] ?? '',
      description: data['description'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
    };
  }
}

class SupportChat {
  final String chatId;
  final String title;
  final String category; // 'internal' | 'customer' | 'shareholder'
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final String lastMessage;
  final String lastMessageSenderName;
  final DateTime? lastMessageAt;
  final int unreadByAdmin;
  final String status; // 'open' | 'resolved'
  final DateTime? createdAt;

  const SupportChat({
    required this.chatId,
    required this.title,
    this.category = 'internal',
    this.participantIds = const [],
    this.participantNames = const {},
    this.lastMessage = '',
    this.lastMessageSenderName = '',
    this.lastMessageAt,
    this.unreadByAdmin = 0,
    this.status = 'open',
    this.createdAt,
  });

  bool get isResolved => status.toLowerCase() == 'resolved';

  factory SupportChat.fromMap(Map<String, dynamic> data, String id) {
    final rawIds = data['participantIds'];
    final ids = rawIds is List
        ? rawIds.map((e) => e.toString()).toList()
        : <String>[];

    final rawNames = data['participantNames'];
    final names = <String, String>{};
    if (rawNames is Map) {
      rawNames.forEach((k, v) {
        names[k.toString()] = v?.toString() ?? '';
      });
    }

    return SupportChat(
      chatId: id,
      title: (data['title'] ?? 'Support Chat').toString(),
      category: (data['category'] ?? 'internal').toString(),
      participantIds: ids,
      participantNames: names,
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastMessageSenderName: (data['lastMessageSenderName'] ?? '').toString(),
      lastMessageAt: parseDateTime(data['lastMessageAt']),
      unreadByAdmin: (data['unreadByAdmin'] as num?)?.toInt() ?? 0,
      status: (data['status'] ?? 'open').toString(),
      createdAt: parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'category': category,
      'participantIds': participantIds,
      'participantNames': participantNames,
      'lastMessage': lastMessage,
      'lastMessageSenderName': lastMessageSenderName,
      'lastMessageAt': lastMessageAt != null
          ? Timestamp.fromDate(lastMessageAt!)
          : FieldValue.serverTimestamp(),
      'unreadByAdmin': unreadByAdmin,
      'status': status,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }
}

class SupportMessage {
  final String messageId;
  final String senderId;
  final String senderName;
  final String senderRole; // 'admin' | 'staff' | 'customer' | 'shareholder'
  final String text;
  final DateTime? createdAt;
  final bool isRead;

  const SupportMessage({
    required this.messageId,
    required this.senderId,
    required this.senderName,
    this.senderRole = 'admin',
    required this.text,
    this.createdAt,
    this.isRead = false,
  });

  factory SupportMessage.fromMap(Map<String, dynamic> data, String id) {
    return SupportMessage(
      messageId: id,
      senderId: (data['senderId'] ?? '').toString(),
      senderName: (data['senderName'] ?? 'User').toString(),
      senderRole: (data['senderRole'] ?? 'admin').toString(),
      text: (data['text'] ?? '').toString(),
      createdAt: parseDateTime(data['createdAt']),
      isRead: (data['isRead'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'text': text,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'isRead': isRead,
    };
  }
}


