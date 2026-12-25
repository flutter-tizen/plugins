// Copyright 2022 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:file/file.dart';
import 'package:flutter_plugin_tools/src/common/core.dart';
import 'package:flutter_plugin_tools/src/common/process_runner.dart';
import 'package:pub_semver/pub_semver.dart';

import 'process_runner_apis.dart';
import 'tizen_sdk.dart';

/// A reference to a Tizen device (either physical or emulator) that can run
/// Flutter applications.
///
/// Physical devices are connected when they're connected to host PC either
/// with a cable or wirelessly. Emulators are connected when they're launched on
/// host PC.
class Device {
  Device._(
    this.name,
    this.profile, {
    required TizenSdk tizenSdk,
    ProcessRunner processRunner = const ProcessRunner(),
  })  : _tizenSdk = tizenSdk,
        _processRunner = processRunner;

  /// Creates a new physical Tizen device reference.
  ///
  /// Valid characters for a device name are [A-Za-z0-9-_].
  factory Device.physical(
    String name,
    Profile profile, {
    required TizenSdk tizenSdk,
    ProcessRunner processRunner = const ProcessRunner(),
  }) {
    final device = Device._(
      name,
      profile,
      tizenSdk: tizenSdk,
      processRunner: processRunner,
    );
    device._serial = device._findSerial();
    if (device._serial == null) {
      throw Exception(
        "$name ($profile)'s serial is null. "
        'Physical device references must be connected to host PC.',
      );
    }
    return device;
  }

  /// Creates a new reference to a Tizen emulator device.
  ///
  /// Valid characters for a device name are [A-Za-z0-9-_].
  factory Device.emulator(
    String name,
    Profile profile, {
    required TizenSdk tizenSdk,
    ProcessRunner processRunner = const ProcessRunner(),
  }) {
    return EmulatorDevice(
      name,
      profile,
      tizenSdk: tizenSdk,
      processRunner: processRunner,
    );
  }

  /// The name of the device.
  final String name;

  /// The profile of the device.
  final Profile profile;

  final TizenSdk _tizenSdk;

  String? _serial;

  final ProcessRunner _processRunner;

  /// The unqiue identifier assigned to a connected device.
  ///
  /// Physical devices have baked in serial numbers while emulators
  /// are assigned with a port number when they're launched.
  String? get serial => _serial;

  /// Whether this device is an emulator.
  bool get isEmulator => false;

  /// Whether this device is connected to host PC.
  bool get isConnected {
    _serial = _findSerial();
    return _serial != null;
  }

  String? _findSerial() {
    final List<SdbDeviceInfo> deviceInfos = _tizenSdk.sdbDevices();
    for (final deviceInfo in deviceInfos) {
      if (deviceInfo.name == name) {
        return deviceInfo.serial;
      }
    }
    return null;
  }

  /// Runs integration test in [workingDir].
  ///
  /// [workingDir] must be a valid existing Flutter project directory where
  /// `flutter pub get` has already been run succesfully. For an app project,
  /// [workingDir] is the app's source root. For a plugin project, [workingDir]
  /// is one of the example directories.
  ///
  /// Returns null if all tests have passed successfully before [timeout],
  /// otherwise returns a string with the error details.
  Future<String?> runIntegrationTest(
    Directory workingDir,
    Duration timeout,
  ) async {
    if (!isConnected) {
      return 'Device $name ($profile) is not connected.';
    }

    final io.Process process = await _processRunner.start(
      'flutter-tizen',
      <String>['-d', serial!, 'test', '--no-dds', 'integration_test'],
      workingDirectory: workingDir,
    );

    var timedOut = false;
    final Stream<String> streamLines =
        process.stdout.transform(const Utf8Decoder()).transform(const LineSplitter());

    var lastLine = '';
    final completer = Completer<void>();
    final StreamSubscription<String> subscription = streamLines.listen((String line) {
      lastLine = line;
      print(line);
    }, onDone: completer.complete);
    // Waits for the done event as finishing `Process.exitCode` future does not
    // guarantee that all buffered outputs of the process have returned.
    await completer.future.timeout(
      timeout,
      onTimeout: () async {
        timedOut = true;
        process.kill(io.ProcessSignal.sigkill);
        await subscription.cancel();
      },
    );

    String? error;
    if (timedOut) {
      error = 'Timeout expired. The test may need more time to finish. '
          'If you expect the test to finish before timeout, check if the tests '
          'require device screen to be awake or if they require manually '
          'clicking the UI button for permissions.';
    } else if (lastLine.contains('No tests ran')) {
      error = 'Missing integration tests (use --exclude if this is intentional).';
    } else if (lastLine.contains('No devices found')) {
      error = 'Device was disconnected during test.';
    } else if (lastLine.contains('failed')) {
      error = 'flutter-tizen test integration_test failed, see the output '
          'above for details.';
    } else if (!lastLine.contains('passed')) {
      error = 'Could not parse the log output.';
    }
    return error;
  }
}

/// A reference to a Tizen emulator device.
class EmulatorDevice extends Device {
  /// Creates a new reference to a Tizen emulator device.
  ///
  /// Valid characters for a device name are [A-Za-z0-9-_].
  factory EmulatorDevice(
    String name,
    Profile profile, {
    required TizenSdk tizenSdk,
    ProcessRunner processRunner = const ProcessRunner(),
  }) {
    final emulatorDevice = EmulatorDevice._(
      name,
      profile,
      tizenSdk: tizenSdk,
      processRunner: processRunner,
    );
    emulatorDevice._serial = emulatorDevice._findSerial();
    return emulatorDevice;
  }

  EmulatorDevice._(
    super.name,
    super.profile, {
    required super.tizenSdk,
    super.processRunner = const ProcessRunner(),
  }) : super._();

  @override
  bool get isConnected {
    _serial = _findSerial();
    return _serial != null && findEmulatorPid(name) != null;
  }

  @override
  bool get isEmulator => true;

  /// Checks whether the emulator with [name] and [profile] exists
  /// in the Emulator Manager.
  bool get exists {
    final io.ProcessResult result = _processRunner.runSync(
      _tizenSdk.emCli.path,
      <String>['list-vm'],
    );
    if (result.exitCode != 0) {
      print('Error: Unable to list available emulators.');
      throw ToolExit(result.exitCode);
    }

    final List<String> emulatorNames = LineSplitter.split(
      result.stdout as String,
    ).map((String name) => name.trim()).toList();
    return emulatorNames.contains(name);
  }

  /// Creates this emulator.
  Future<void> create() async {
    final Version? version = profile.version;
    if (version == null) {
      throw ArgumentError('An emulator platform version is required for $profile.');
    }
    final versionName = '${version.major}.${version.minor}';
    final String prefix = switch (profile.deviceType) {
      DeviceType.common => 'tizen-$versionName',
      DeviceType.tv => 'tv-samsung-$versionName',
      _ => '$profile',
    };
    final io.ProcessResult installed = await _processRunner.run(
      _tizenSdk.emCli.path,
      <String>['list-platform'],
      exitOnError: true,
    );
    final Set<String> available =
        LineSplitter.split(installed.stdout as String).map((String name) => name.trim()).toSet();
    final candidates = profile.deviceType == DeviceType.common
        ? <String>['$prefix-x86_64', '$prefix-x86']
        : <String>['$prefix-x86', '$prefix-x86_64'];
    final String? platform = candidates.where(available.contains).firstOrNull;
    if (platform == null) {
      throw StateError('No installed Tizen emulator image for $profile. '
          'Install one with Tizen Package Manager.');
    }
    await _processRunner.runAndStream(
        _tizenSdk.emCli.path,
        <String>[
          'create',
          '-n',
          name,
          '-p',
          platform,
        ],
        exitOnError: true);
    _disableHostProxy();
  }

  /// Stops em-cli from passing the host's proxy settings to this emulator.
  void _disableHostProxy() {
    final File? vmConfig = _tizenSdk.sdkDataDir
        ?.childDirectory('emulator')
        .childDirectory('vms')
        .childDirectory(name)
        .childFile('vm_config.xml');
    if (vmConfig == null || !vmConfig.existsSync()) {
      print('Warning: vm_config.xml of $name not found, the host proxy may be used.');
      return;
    }
    final String config = vmConfig.readAsStringSync();
    final String updated =
        config.replaceAll('name="proxyMode" value="auto"', 'name="proxyMode" value="manual"');
    if (updated == config) {
      print('Warning: proxyMode not found in ${vmConfig.path}, the host proxy may be used.');
      return;
    }
    vmConfig.writeAsStringSync(updated);
  }

  /// Grants all privacy-related permissions to apps by default.
  ///
  /// This only applies to apps newly installed to the device after this call.
  bool _disablePermissionPopups() {
    if (!isConnected) {
      return false;
    }
    final Map<String, String> capability = _tizenSdk.sdbCapability(serial!);
    final rooted = capability['rootonoff_support'] == 'enabled';
    if (!rooted) {
      return false;
    }

    io.ProcessResult result = _processRunner.runSync(
      _tizenSdk.sdb.path,
      <String>['-s', serial!, 'root', 'on'],
    );
    if (result.exitCode != 0) {
      print('Error: running "sdb root on" failed.');
      return false;
    }

    result = _processRunner.runSync(_tizenSdk.sdb.path, <String>[
      '-s',
      serial!,
      'shell',
      'touch',
      '/opt/share/askuser_disable',
    ]);
    final stdout = result.stdout as String;
    if (result.exitCode != 0 || stdout.trim().isNotEmpty) {
      print('Error: running sdb shell command failed: $stdout');
      return false;
    }

    _processRunner.runSync(_tizenSdk.sdb.path, <String>[
      '-s',
      serial!,
      'root',
      'off',
    ]);
    return true;
  }

  /// Deletes this emulator.
  Future<void> delete() async {
    await _processRunner.runAndStream(_tizenSdk.emCli.path, <String>[
      'delete',
      '-n',
      name,
    ]);
  }

  /// Launches this emulator.
  Future<void> launch() async {
    if (isConnected) {
      print('Device $name ($profile) is already launched.');
      return;
    }
    await _processRunner.runAndStream(
        _tizenSdk.emCli.path,
        <String>[
          'launch',
          '-n',
          name,
        ],
        exitOnError: true);
    await _waitForConnection();
  }

  /// Enables root access for SDK inspection commands on this emulator.
  Future<void> enableSdbRoot() async {
    await _processRunner.run(
      _tizenSdk.sdb.path,
      <String>['-s', serial!, 'root', 'on'],
      exitOnError: true,
    );
    await _waitForConnection();
  }

  Future<void> _waitForConnection() async {
    await _poll(() {
      final List<SdbDeviceInfo> deviceInfos = _tizenSdk.sdbDevices();
      for (final deviceInfo in deviceInfos) {
        if (deviceInfo.name == name && deviceInfo.status == 'device') {
          return true;
        }
      }
      return false;
    });

    await _poll(() {
      if (findEmulatorPid(name) != null) {
        return true;
      }
      return false;
    });
    _serial = _findSerial();
  }

  /// Closes this emulator.
  Future<void> close() async {
    final String? pid = findEmulatorPid(name);
    if (pid == null) {
      print('Device $name ($profile) is already closed.');
      return;
    }
    // TODO(HakkyuKim): Support Windows.
    await _processRunner.run('kill', <String>['-9', pid], exitOnError: true);

    await _poll(() {
      final List<SdbDeviceInfo> deviceInfos = _tizenSdk.sdbDevices();
      for (final deviceInfo in deviceInfos) {
        if (deviceInfo.name == name) {
          return false;
        }
      }
      return true;
    });
    _serial = null;
  }

  Future<void> _poll(
    FutureOr<bool> Function() function, {
    Duration interval = const Duration(seconds: 1),
    Duration timeout = const Duration(minutes: 5),
  }) async {
    final start = DateTime.now();
    while (DateTime.now().difference(start) <= timeout) {
      if (await function()) {
        return;
      }
      await Future<void>.delayed(interval);
    }
    throw Exception('Polling failed due to timeout.');
  }

  @override
  Future<String?> runIntegrationTest(
    Directory workingDir,
    Duration timeout,
  ) async {
    var autoLaunched = false;
    var autoCreated = false;
    try {
      if (!exists) {
        autoCreated = true;
        await create();
      }
      if (!isConnected) {
        autoLaunched = true;
        await launch();
      }
      _disablePermissionPopups();
      return await super.runIntegrationTest(workingDir, timeout);
    } finally {
      if (autoLaunched) {
        await close();
      }
      if (autoCreated) {
        await delete();
      }
    }
  }
}
