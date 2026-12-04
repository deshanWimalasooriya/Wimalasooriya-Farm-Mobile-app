import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/models/farm_models.dart';

void main() {
  group('EggLogEntry Home Usage & Breaked Eggs Model Tests', () {
    test('parses home_usage entry accurately', () {
      final entry = EggLogEntry.fromMap({
        'type': 'home_usage',
        'count': 24,
        'producedCount': 0,
        'soldCount': 0,
        'homeUsageCount': 24,
        'notes': 'Family breakfast',
        'loggedBy': 'Deshan (Home Usage)',
      }, 'log-1');

      expect(entry.type, 'home_usage');
      expect(entry.count, 24);
      expect(entry.isReduction, isTrue);
      expect(entry.notes, 'Family breakfast');
      expect(entry.producedCount, 0);
    });

    test('parses breakage entry accurately', () {
      final entry = EggLogEntry.fromMap({
        'type': 'breakage',
        'count': 12,
        'producedCount': 0,
        'brokenCount': 12,
        'notes': 'Dropped tray',
        'loggedBy': 'Deshan (Breaked Eggs)',
      }, 'log-2');

      expect(entry.type, 'breakage');
      expect(entry.count, 12);
      expect(entry.brokenCount, 12);
      expect(entry.isReduction, isTrue);
      expect(entry.notes, 'Dropped tray');
    });

    test('preserves backward compatibility for legacy production and sale logs', () {
      final prodEntry = EggLogEntry.fromMap({
        'producedCount': 500,
        'soldCount': 0,
        'loggedBy': 'Staff',
      }, 'log-3');

      expect(prodEntry.type, 'production');
      expect(prodEntry.count, 500);
      expect(prodEntry.isReduction, isFalse);

      final saleEntry = EggLogEntry.fromMap({
        'producedCount': 0,
        'soldCount': 150,
        'loggedBy': 'Finance',
      }, 'log-4');

      expect(saleEntry.type, 'sale');
      expect(saleEntry.count, 150);
      expect(saleEntry.isReduction, isFalse);
    });
  });
}
