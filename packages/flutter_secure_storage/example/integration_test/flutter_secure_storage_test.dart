// Copyright 2022 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _storage = FlutterSecureStorage();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await _storage.deleteAll();
  });

  tearDown(() async {
    await _storage.deleteAll();
  });

  group('Basic CRUD', () {
    test('write and read round trip', () async {
      await _storage.write(key: 'key1', value: 'value1');
      expect(await _storage.read(key: 'key1'), 'value1');
    });

    test('read missing key returns null', () async {
      expect(await _storage.read(key: 'nonexistent'), isNull);
    });

    test('overwrite returns new value', () async {
      await _storage.write(key: 'k', value: 'first');
      await _storage.write(key: 'k', value: 'second');
      expect(await _storage.read(key: 'k'), 'second');
    });

    test('containsKey true after write', () async {
      await _storage.write(key: 'k', value: 'v');
      expect(await _storage.containsKey(key: 'k'), isTrue);
    });

    test('containsKey false for missing key', () async {
      expect(await _storage.containsKey(key: 'nonexistent'), isFalse);
    });

    test('delete removes key', () async {
      await _storage.write(key: 'k', value: 'v');
      await _storage.delete(key: 'k');
      expect(await _storage.containsKey(key: 'k'), isFalse);
      expect(await _storage.read(key: 'k'), isNull);
    });

    test('delete nonexistent key is no-op', () async {
      await _storage.delete(key: 'never_written');
      expect(await _storage.containsKey(key: 'never_written'), isFalse);
    });

    test('readAll returns all written entries', () async {
      await _storage.write(key: 'k1', value: 'v1');
      await _storage.write(key: 'k2', value: 'v2');
      final all = await _storage.readAll();
      expect(all, containsPair('k1', 'v1'));
      expect(all, containsPair('k2', 'v2'));
    });

    test('deleteAll clears every key', () async {
      await _storage.write(key: 'a', value: '1');
      await _storage.write(key: 'b', value: '2');
      await _storage.deleteAll();
      expect(await _storage.readAll(), isEmpty);
    });
  });

  group('Special-character keys', () {
    test('URL key', () async {
      const key = 'http://example.com';
      await _storage.write(key: key, value: 'url-value');
      expect(await _storage.read(key: key), 'url-value');
      expect(await _storage.containsKey(key: key), isTrue);
      await _storage.delete(key: key);
      expect(await _storage.containsKey(key: key), isFalse);
    });

    test('Non-ASCII key (Latin-1)', () async {
      const key = 'clé';
      await _storage.write(key: key, value: key);
      expect(await _storage.read(key: key), key);
      await _storage.delete(key: key);
      expect(await _storage.containsKey(key: key), isFalse);
    });

    test('Case-sensitive keys', () async {
      await _storage.write(key: 'key', value: 'lower');
      await _storage.write(key: 'KEY', value: 'upper');
      expect(await _storage.read(key: 'key'), 'lower');
      expect(await _storage.read(key: 'KEY'), 'upper');
      final all = await _storage.readAll();
      expect(all.length, 2);
    });
  });

  group('Upgrade status', () {
    test('checkUpgradeStatus returns unsupported on Tizen', () async {
      final status = await _storage.checkUpgradeStatus();
      expect(status, SecureStorageUpgradeStatus.unsupported);
      expect(status.hasDataLoss, isFalse);
    });
  });
}
