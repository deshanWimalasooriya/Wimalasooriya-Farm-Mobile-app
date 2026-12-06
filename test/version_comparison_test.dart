import 'package:flutter_test/flutter_test.dart';
import 'package:wimalasooriya_farm/services/admin_update_checker_service.dart';

void main() {
  group('AdminUpdateCheckerService Version Comparison Tests', () {
    test('sanitizeVersion strips whitespace, leading v/V, and +build suffix', () {
      expect(AdminUpdateCheckerService.sanitizeVersion(' 1.0.0 '), '1.0.0');
      expect(AdminUpdateCheckerService.sanitizeVersion('v1.0.0'), '1.0.0');
      expect(AdminUpdateCheckerService.sanitizeVersion('V1.0.2'), '1.0.2');
      expect(AdminUpdateCheckerService.sanitizeVersion('1.0.0+2'), '1.0.0');
      expect(AdminUpdateCheckerService.sanitizeVersion('v1.0.1+5'), '1.0.1');
      expect(AdminUpdateCheckerService.sanitizeVersion(''), '0.0.0');
    });

    test('parseVersionParts pads to at least 3 parts', () {
      expect(AdminUpdateCheckerService.parseVersionParts('1.0'), [1, 0, 0]);
      expect(AdminUpdateCheckerService.parseVersionParts('1.0.0'), [1, 0, 0]);
      expect(AdminUpdateCheckerService.parseVersionParts('1.2.3'), [1, 2, 3]);
      expect(AdminUpdateCheckerService.parseVersionParts('2'), [2, 0, 0]);
    });

    test('isVersionGreater returns false when remote == local', () {
      expect(AdminUpdateCheckerService.isVersionGreater('1.0.0', '1.0.0'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('v1.0.0', '1.0.0'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('1.0.0', '1.0.0+2'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('v1.0.0+5', '1.0.0+2'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('1.0', '1.0.0'), isFalse);
    });

    test('isVersionGreater returns false when local is greater than remote', () {
      expect(AdminUpdateCheckerService.isVersionGreater('1.0.0', '1.0.1'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('1.0.5', '1.1.0'), isFalse);
      expect(AdminUpdateCheckerService.isVersionGreater('0.9.9', '1.0.0'), isFalse);
    });

    test('isVersionGreater returns true ONLY when remote is strictly greater than local', () {
      expect(AdminUpdateCheckerService.isVersionGreater('1.0.1', '1.0.0'), isTrue);
      expect(AdminUpdateCheckerService.isVersionGreater('1.1.0', '1.0.9'), isTrue);
      expect(AdminUpdateCheckerService.isVersionGreater('2.0.0', '1.9.9'), isTrue);
      expect(AdminUpdateCheckerService.isVersionGreater('v1.0.1', '1.0.0+2'), isTrue);
    });
  });
}
