// Copyright 2022 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io' as io;

import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:flutter_plugin_tools/src/common/core.dart';
import 'package:flutter_plugin_tools/src/common/process_runner.dart';
import 'package:pub_semver/pub_semver.dart';

import 'process_runner_apis.dart';

/// A data type that holds information such as serial and status of
/// a connected device.
class SdbDeviceInfo {
  /// Creates a [SdbDeviceInfo] instance.
  const SdbDeviceInfo({
    required this.serial,
    required this.status,
    required this.name,
  });

  /// The unique string that identifies a running device.
  final String serial;

  /// The current connection state of the device.
  ///
  /// The most common states are:
  ///   - device: The device is not connected to the sdb server.
  ///   - offline: The device is not connected to sdb or is not responding.
  ///   - unauthorized: USB debugging authorization is not granted.
  ///   - unknown: Typically shown just before offline state when booting.
  ///
  /// All possible values are listed in the following link (internal Github):
  /// https://github.sec.samsung.net/RS-TizenStudio/sdb/blob/e70c66edf390550a0c80dc98a3bc19550b832887/src/sdb_constants.c#L309
  final String status;

  /// The name of the device.
  final String name;

  /// Whether SDB reports this device as an emulator.
  bool get isEmulator => serial.startsWith('emulator-');
}

/// A Tizen device type.
class DeviceType {
  const DeviceType._(this._value);

  /// Creates a [DeviceType] instance from a string value.
  static DeviceType fromString(String value) {
    for (final DeviceType profile in values) {
      if (profile._value == value) {
        return profile;
      }
    }
    throw ArgumentError('Device type string must be one of $values.', 'value');
  }

  final String _value;

  /// A list of all supported Tizen device types.
  static const List<DeviceType> values = <DeviceType>[tv, mobile, common];

  /// A tv device type such as Samsung Smart TV.
  static const DeviceType tv = DeviceType._('tv');

  /// A mobile device type such as smartphones.
  static const DeviceType mobile = DeviceType._('mobile');

  /// A common-profile Tizen device.
  static const DeviceType common = DeviceType._('common');

  @override
  String toString() => _value;
}

/// A combination of Tizen device type and platform version.
class Profile {
  /// Creates a [Profile] instance.
  Profile(this.deviceType, this.version);

  /// Creates a [Profile] instance from a string value.
  ///
  /// String must be in the form of device_type-platform_version, where
  /// platform_version is optional.
  ///
  /// ```dart
  /// // TV device.
  /// Profile.fromString('tv')
  /// // TV device with Tizen 6.0.
  /// Profile.fromString('tv-6.0')
  /// ```
  ///
  /// To see all supported device types, see [DeviceType].
  static Profile fromString(String value) {
    if (value.isEmpty) {
      throw ArgumentError('The given profile string is empty.', 'value');
    }
    final List<String> segments = value.split('-');
    final String typeString = segments[0].toLowerCase();
    final String? versionString = segments.length >= 2 ? segments[1].trim() : null;

    DeviceType? matchingDeviceType;
    for (final DeviceType deviceType in DeviceType.values) {
      if (typeString == deviceType.toString()) {
        matchingDeviceType = deviceType;
        break;
      }
    }
    if (matchingDeviceType == null) {
      throw ArgumentError(
        'Profile string must start with one of ${DeviceType.values}.',
        'value',
      );
    }
    Version? version;
    if (versionString != null && versionString.isNotEmpty) {
      try {
        final List<String> segments = versionString.split('.');
        while (segments.length < 3) {
          segments.add('0');
        }
        version = Version.parse(segments.join('.'));
      } on FormatException {
        throw ArgumentError(
          'Platform version cannot be parsed from profile string $value.',
          'value',
        );
      }
    }
    return Profile(matchingDeviceType, version);
  }

  /// Tizen device type.
  final DeviceType deviceType;

  /// Tizen platform version.
  final Version? version;

  @override
  String toString() {
    final Version? platformVersion = version;
    if (platformVersion == null) {
      return '$deviceType';
    }
    return '$deviceType-${platformVersion.major}.${platformVersion.minor}';
  }
}

/// A class that provides some of Tizen SDK's functionalities.
class TizenSdk {
  TizenSdk._(
    this._sdkRoot, {
    ProcessRunner processRunner = const ProcessRunner(),
  }) : _processRunner = processRunner;

  /// Finds the Tizen sdk's installed directory and
  /// returns an instance of [TizenSdk].
  static TizenSdk locateTizenSdk({
    FileSystem fileSystem = const LocalFileSystem(),
    ProcessRunner processRunner = const ProcessRunner(),
  }) {
    Directory? tizenHomeDir;
    final Map<String, String> environment = io.Platform.environment;
    if (environment.containsKey(_kTizenSdk)) {
      tizenHomeDir = fileSystem.directory(environment[_kTizenSdk]);
    } else if (io.Platform.isLinux || io.Platform.isMacOS) {
      tizenHomeDir = fileSystem.directory(environment['HOME']).childDirectory('tizen-studio');
    } else if (io.Platform.isWindows) {
      if (environment.containsKey('SystemDrive')) {
        tizenHomeDir =
            fileSystem.directory(environment['SystemDrive']).childDirectory('tizen-studio');
      }
    }
    if (tizenHomeDir == null || !tizenHomeDir.existsSync()) {
      print(
        'Error: Unable to locate Tizen SDK.\n'
        'If the Tizen SDK has been installed to a custom location, set $_kTizenSdk to that location.',
      );
      throw ToolExit(exitCommandFoundErrors);
    }
    return TizenSdk._(
      tizenHomeDir,
      processRunner: processRunner,
    );
  }

  static const String _kTizenSdk = 'TIZEN_SDK';

  final ProcessRunner _processRunner;

  final Directory _sdkRoot;

  /// Cli tool for interacting with connected devices.
  File get sdb =>
      _sdkRoot.childDirectory('tools').childFile(io.Platform.isWindows ? 'sdb.exe' : 'sdb');

  /// Tizen SDK's emulator cli.
  File get emCli => _sdkRoot
      .childDirectory('tools')
      .childDirectory('emulator')
      .childDirectory('bin')
      .childFile(io.Platform.isWindows ? 'em-cli.bat' : 'em-cli');

  /// Tizen SDK's data directory (`TIZEN_SDK_DATA_PATH` in `sdk.info`).
  ///
  /// Returns `null` if it cannot be found.
  Directory? get sdkDataDir {
    final File sdkInfo = _sdkRoot.childFile('sdk.info');
    if (!sdkInfo.existsSync()) {
      return null;
    }
    final String? path =
        RegExp(r'TIZEN_SDK_DATA_PATH=(.*)').firstMatch(sdkInfo.readAsStringSync())?.group(1);
    return path == null ? null : _sdkRoot.fileSystem.directory(path.trim());
  }

  /// Returns information of all connected devices.
  List<SdbDeviceInfo> sdbDevices() {
    final io.ProcessResult result = _processRunner.runSync(sdb.path, <String>['devices']);
    if (result.exitCode != 0) {
      print('Error: running command `sdb devices` failed.');
      throw ToolExit(result.exitCode);
    }

    final deviceInfos = <SdbDeviceInfo>[];
    final List<String> lines = LineSplitter.split((result.stdout as String).trim()).toList();

    for (final line in lines) {
      if (line.startsWith('List of devices')) {
        continue;
      }

      final List<String> tokens = line.split(RegExp(r'\s{2,}|\t'));
      if (tokens.length != 3) {
        continue;
      }

      deviceInfos.add(SdbDeviceInfo(
        serial: tokens[0],
        status: tokens[1],
        name: tokens[2],
      ));
    }

    return deviceInfos;
  }

  /// Returns the result of running sdb capability as a map of key-value pairs.
  Map<String, String> sdbCapability(String serial) {
    final io.ProcessResult result =
        _processRunner.runSync(sdb.path, <String>['-s', serial, 'capability']);
    if (result.exitCode != 0) {
      print('Error: running command `sdb -s $serial capability` failed.');
      throw ToolExit(result.exitCode);
    }

    final capabilities = <String, String>{};
    final List<String> lines = LineSplitter.split((result.stdout as String).trim()).toList();
    for (final line in lines) {
      final int index = line.indexOf(':');
      final String key = line.substring(0, index).trim();
      final String value = index + 1 > line.length ? '' : line.substring(index + 1).trim();
      capabilities[key] = value;
    }
    return capabilities;
  }
}

/// Returns the pid (process id) of a running emulator instance [name].
///
/// Returns `null` if emulator [name] is not running.
String? findEmulatorPid(String name) {
  const processRunner = ProcessRunner();
  // TODO(HakkyuKim): Support Windows.
  final io.ProcessResult result = processRunner.runSync('ps', <String>['-eo', 'pid=,comm=,args=']);

  if (result.exitCode != 0) {
    print('Error: Unable to list running processes.');
    throw ToolExit(result.exitCode);
  }

  final String config = RegExp.escape('/$name/vm_launch.conf');
  final pattern = RegExp('^\\s*(\\d+)\\s+(?:\\S*/)?emulator-x86(?:_64)?\\s+.*$config(?:["\\s]|\$)');
  for (final String line in LineSplitter.split(result.stdout as String)) {
    final RegExpMatch? match = pattern.firstMatch(line);
    if (match != null) {
      return match[1];
    }
  }

  return null;
}
