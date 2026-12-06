import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/database_service.dart';
import '../services/auth_service.dart';
import '../services/equity_service.dart';
import '../services/support_chat_service.dart';
import '../models/farm_models.dart';
import '../models/equity_models.dart';

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService();
});

final supportChatServiceProvider = Provider<SupportChatService>((ref) {
  return SupportChatService();
});

final equityServiceProvider = Provider<EquityService>((ref) {
  return EquityService();
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final authUserProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

final currentUserStreamProvider = StreamProvider<AppUser>((ref) {
  final authUserAsync = ref.watch(authUserProvider);
  final authUser = authUserAsync.value ?? FirebaseAuth.instance.currentUser;
  final db = ref.watch(databaseServiceProvider);
  return db.streamCurrentUser(authUser?.uid);
});

final farmMetricsStreamProvider = StreamProvider<FarmMetrics>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamFarmMetrics();
});

final flockLedgerStreamProvider = StreamProvider<List<FlockLedgerEntry>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamFlockLedger();
});

final eggLogsStreamProvider = StreamProvider<List<EggLogEntry>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamEggLogs();
});

final totalEggsStreamProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamTotalEggs();
});

final transactionsStreamProvider = StreamProvider<List<FinancialTransaction>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamTransactions();
});

final workersStreamProvider = StreamProvider<List<Worker>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamWorkers();
});

final laborGroupsStreamProvider = StreamProvider<List<LaborGroup>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamLaborGroups();
});

final dailyTasksStreamProvider = StreamProvider<List<DailyTask>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamDailyTasks();
});

final bulkOrdersStreamProvider = StreamProvider<List<BulkOrder>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamBulkOrders();
});

final vehiclesStreamProvider = StreamProvider<List<Vehicle>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamVehicles();
});

final vehicleGroupsStreamProvider = StreamProvider<List<VehicleGroup>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamVehicleGroups();
});

final rolesStreamProvider = StreamProvider<List<String>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamRoles();
});

final farmSettingsStreamProvider = StreamProvider<FarmSettings>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamFarmSettings();
});

// ==================== CUSTOMER & LOGISTICS ORDERS PROVIDERS ====================
final customerOrdersStreamProvider = StreamProvider<List<CustomerOrder>>((ref) {
  final authUserAsync = ref.watch(authUserProvider);
  final authUser = authUserAsync.value ?? FirebaseAuth.instance.currentUser;
  if (authUser == null) return Stream.value([]);
  final db = ref.watch(databaseServiceProvider);
  return db.streamCustomerOrders(authUser.uid);
});

final allOrdersStreamProvider = StreamProvider<List<CustomerOrder>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamAllOrders();
});

final customerShopsStreamProvider = StreamProvider<List<AppUser>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamCustomerShops();
});

final eggBagClaimsStreamProvider = StreamProvider<List<EggBagClaim>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamEggBagClaims();
});

final specificCustomerOrdersStreamProvider =
    StreamProvider.family<List<CustomerOrder>, String>((ref, customerId) {
  final db = ref.watch(databaseServiceProvider);
  if (customerId.isEmpty) return Stream.value([]);
  return db.streamCustomerOrders(customerId);
});

final specificCustomerEggBagClaimsStreamProvider =
    StreamProvider.family<List<EggBagClaim>, String>((ref, customerId) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamCustomerEggBagClaims(customerId);
});

final adminNotificationsStreamProvider = StreamProvider<List<FarmNotification>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamAdminNotifications();
});

final customerNotificationsStreamProvider = StreamProvider<List<FarmNotification>>((ref) {
  final authUser = ref.watch(authUserProvider).value;
  if (authUser == null) return Stream.value([]);
  final db = ref.watch(databaseServiceProvider);
  return db.streamCustomerNotifications(authUser.uid);
});

final catalogsStreamProvider = StreamProvider<Map<String, List<CatalogItem>>>((ref) {
  final db = ref.watch(databaseServiceProvider);
  return db.streamCatalogs();
});

// Expiring vehicles provider (identifies vehicles with documents expiring <= 10 days or expired)
final expiringVehiclesProvider = Provider<List<Map<String, dynamic>>>((ref) {
  final vehicles = ref.watch(vehiclesStreamProvider).value ?? [];
  final List<Map<String, dynamic>> alerts = [];

  for (final v in vehicles) {
    for (final doc in v.expiringDocuments) {
      alerts.add({
        'vehicle': v,
        'regNumber': v.regNumber,
        'docName': doc['name'],
        'daysLeft': doc['daysLeft'],
        'isExpired': doc['isExpired'],
        'date': doc['date'],
      });
    }
  }

  return alerts;
});

// Time-Range Filter Provider for Dashboard (Daily, Weekly, Monthly, Yearly)
final dashboardTimeRangeProvider = StateProvider<String>((ref) => 'Weekly');

// Y-Axis Scale Selector for Dashboard Production Efficiency Chart (1, 10, 1000)
final dashboardProductionScaleProvider = StateProvider<int>((ref) => 1000);

// Y-Axis Scale Selector for Dashboard Financial Comparison Chart (1, 10, 100, 1000)
final dashboardFinancialScaleProvider = StateProvider<int>((ref) => 1000);

// Flock Size Over Time Chart Filters
final flockChartRangeProvider = StateProvider<String>((ref) => '30D'); // 7D, 30D, 90D, 1Y, All
final flockChartScaleProvider = StateProvider<int>((ref) => 0); // 0=Auto, 1, 10, 100, 1000

// Active Navigation Tab Provider (0: Dashboard, 1: Flock, 2: Home, 3: Finance, 4: Menu)
final activeNavTabProvider = StateProvider<int>((ref) => 2); // Default to Home

// ==================== EQUITY & SHAREHOLDERS PROVIDERS ====================
final equityConfigStreamProvider = StreamProvider<EquityConfig>((ref) {
  return ref.watch(equityServiceProvider).streamEquityConfig();
});

final shareholdersStreamProvider = StreamProvider<List<ShareholderProfile>>((ref) {
  return ref.watch(equityServiceProvider).streamShareholders();
});

final shareTransactionsStreamProvider = StreamProvider<List<ShareTransaction>>((ref) {
  return ref.watch(equityServiceProvider).streamShareTransactions();
});

final dividendCyclesStreamProvider = StreamProvider<List<DividendCycle>>((ref) {
  return ref.watch(equityServiceProvider).streamDividendCycles();
});

final monthlyProfitLogsStreamProvider = StreamProvider<List<MonthlyProfitLog>>((ref) {
  return ref.watch(equityServiceProvider).streamMonthlyProfitLogs();
});

final shareholderMonthlyDividendsStreamProvider =
    StreamProvider.family<List<ShareholderMonthlyDividend>, String>((ref, uid) {
  return ref.watch(equityServiceProvider).streamShareholderMonthlyDividends(uid);
});

final shareholderSettlementsStreamProvider =
    StreamProvider.family<List<DividendSettlement>, String>((ref, uid) {
  return ref.watch(equityServiceProvider).streamShareholderSettlements(uid);
});

final allSettlementsStreamProvider = StreamProvider<List<DividendSettlement>>((ref) {
  return ref.watch(equityServiceProvider).streamAllSettlements();
});

final cyclePayoutsStreamProvider = StreamProvider.family<List<DividendPayout>, String>((ref, cycleId) {
  return ref.watch(equityServiceProvider).streamPayoutsForCycle(cycleId);
});

final shareRequestsStreamProvider = StreamProvider<List<ShareRequest>>((ref) {
  return ref.watch(equityServiceProvider).streamShareRequests();
});

final pendingShareholdersStreamProvider =
    StreamProvider<List<PendingShareholderSignup>>((ref) {
  return ref.watch(equityServiceProvider).streamPendingShareholders();
});

// ==================== SUPPORT CHAT PROVIDERS ====================
final supportChatsStreamProvider = StreamProvider<List<SupportChat>>((ref) {
  return ref.watch(supportChatServiceProvider).streamSupportChats();
});

final supportUnreadCountProvider = Provider<int>((ref) {
  final chats = ref.watch(supportChatsStreamProvider).value ?? [];
  int total = 0;
  for (final c in chats) {
    if (c.unreadByAdmin > 0) total += c.unreadByAdmin;
  }
  return total;
});

final supportMessagesStreamProvider =
    StreamProvider.family<List<SupportMessage>, String>((ref, chatId) {
  return ref.watch(supportChatServiceProvider).streamMessages(chatId);
});
