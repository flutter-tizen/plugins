// Copyright 2019 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_info_plus/network_info_plus.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late NetworkInfo networkInfo;

  setUpAll(() async {
    networkInfo = NetworkInfo();
  });

  test('test non-null network value', () async {
    expect(networkInfo.getWifiName(), isNotNull);
    expect(networkInfo.getWifiBSSID(), isNotNull);
    expect(networkInfo.getWifiIP(), isNotNull);
    expect(networkInfo.getWifiIPv6(), isNotNull);
    expect(networkInfo.getWifiSubmask(), isNotNull);
    expect(networkInfo.getWifiGatewayIP(), isNotNull);
    expect(networkInfo.getWifiBroadcast(), isNotNull);
  });

  test('getters complete without an error', () async {
    await expectLater(networkInfo.getWifiName(), completes);
    await expectLater(networkInfo.getWifiBSSID(), completes);
    await expectLater(networkInfo.getWifiIP(), completes);
    await expectLater(networkInfo.getWifiIPv6(), completes);
    await expectLater(networkInfo.getWifiSubmask(), completes);
    await expectLater(networkInfo.getWifiGatewayIP(), completes);
    await expectLater(networkInfo.getWifiBroadcast(), completes);
  });
}
