import 'package:flutter_test/flutter_test.dart';

import 'package:cursor_companion/models/ide_status.dart';

void main() {
  test('IdeStatus parses LAN payload', () {
    final status = IdeStatus.fromJson({
      'connected': true,
      'workspaceName': 'demo',
      'activeFile': '/tmp/demo/lib/main.dart',
      'languageId': 'dart',
      'dirtyCount': 2,
      'openEditors': 1,
      'gitBranch': 'main',
      'laptopName': 'dev-box',
      'port': 8765,
      'lanAddresses': ['192.168.1.10'],
      'updatedAt': '2026-08-16T08:00:00.000Z',
    });
    expect(status.activeFileName, 'main.dart');
    expect(status.workspaceName, 'demo');
    expect(status.lanAddresses, ['192.168.1.10']);
  });
}