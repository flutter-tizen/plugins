// Copyright 2024 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';

const Map<String, dynamic> _kConfig = {'iceServers': <Map<String, dynamic>>[]};

Future<void> _negotiate(RTCPeerConnection pc1, RTCPeerConnection pc2) async {
  pc1.onIceCandidate = (c) => pc2.addCandidate(c);
  pc2.onIceCandidate = (c) => pc1.addCandidate(c);

  final offer = await pc1.createOffer();
  await pc1.setLocalDescription(offer);
  await pc2.setRemoteDescription(offer);
  final answer = await pc2.createAnswer();
  await pc2.setLocalDescription(answer);
  await pc1.setRemoteDescription(answer);
}

Future<Uint8List> _ratchetSharedKey(KeyDerivationAlgorithm algorithm) async {
  final keyProvider = await frameCryptorFactory.createDefaultKeyProvider(
    KeyProviderOptions(
      sharedKey: true,
      ratchetSalt: Uint8List.fromList('salt'.codeUnits),
      ratchetWindowSize: 0,
      keyDerivationAlgorithm: algorithm,
    ),
  );
  await keyProvider.setSharedKey(key: Uint8List.fromList('key'.codeUnits));
  final ratchetedKey = await keyProvider.ratchetSharedKey();
  await keyProvider.dispose();
  return ratchetedKey;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('RTCPeerConnection', () {
    test(
      'creates with empty ice servers',
      () async {
        final pc = await createPeerConnection(_kConfig);
        expect(pc, isNotNull);
        await pc.close();
      },
      timeout: const Timeout(Duration(seconds: 10)),
    );

    test(
      'createOffer returns valid SDP',
      () async {
        final pc = await createPeerConnection(_kConfig);
        final offer = await pc.createOffer();
        expect(offer.type, equals('offer'));
        expect(offer.sdp, isNotEmpty);
        await pc.close();
      },
      timeout: const Timeout(Duration(seconds: 10)),
    );

    test('createOffer ignores constraints with unsupported values', () async {
      final pc = await createPeerConnection(_kConfig);
      final offer = await pc.createOffer(<String, dynamic>{
        'mandatory': <String, dynamic>{'unsupported': null},
      });
      expect(offer.type, equals('offer'));
      await pc.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setLocalDescription succeeds', () async {
      final pc = await createPeerConnection(_kConfig);
      final offer = await pc.createOffer();
      await expectLater(pc.setLocalDescription(offer), completes);
      await pc.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test(
      'createAnswer returns valid SDP',
      () async {
        final pc1 = await createPeerConnection(_kConfig);
        final pc2 = await createPeerConnection(_kConfig);
        final offer = await pc1.createOffer();
        await pc2.setRemoteDescription(offer);
        final answer = await pc2.createAnswer();
        expect(answer.type, equals('answer'));
        expect(answer.sdp, isNotEmpty);
        await pc1.close();
        await pc2.close();
      },
      timeout: const Timeout(Duration(seconds: 10)),
    );

    test('close is idempotent', () async {
      final pc = await createPeerConnection(_kConfig);
      await pc.close();
      await expectLater(pc.close(), completes);
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setParameters applies encoding changes', () async {
      final pc = await createPeerConnection(_kConfig);
      final transceiver = await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
      );
      final parameters = transceiver.sender.parameters;
      parameters.encodings!.first.maxBitrate = 123456;
      expect(await transceiver.sender.setParameters(parameters), isTrue);

      final senders = await pc.getSenders();
      expect(senders.first.parameters.encodings!.first.maxBitrate, 123456);
      await pc.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setParameters keeps unset encoding limits unset', () async {
      final pc = await createPeerConnection(_kConfig);
      final transceiver = await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
      );
      final parameters = transceiver.sender.parameters;
      parameters.encodings!.first.minBitrate = 300000;
      expect(await transceiver.sender.setParameters(parameters), isTrue);

      final senders = await pc.getSenders();
      expect(senders.first.parameters.encodings!.first.minBitrate, 300000);
      await pc.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setParameters applies encoding changes after negotiation', () async {
      final pc1 = await createPeerConnection(_kConfig);
      final pc2 = await createPeerConnection(_kConfig);
      await pc1.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
      );
      await _negotiate(pc1, pc2);

      final sender = (await pc1.getSenders()).first;
      final parameters = sender.parameters;
      parameters.encodings!.first.maxBitrate = 123456;
      expect(await sender.setParameters(parameters), isTrue);

      final senders = await pc1.getSenders();
      expect(senders.first.parameters.encodings!.first.maxBitrate, 123456);
      await pc1.close();
      await pc2.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setVolume finds a remote audio track', () async {
      final pc1 = await createPeerConnection(_kConfig);
      final pc2 = await createPeerConnection(_kConfig);
      final remoteTrack = Completer<MediaStreamTrack>();
      pc2.onTrack = (RTCTrackEvent event) {
        if (!remoteTrack.isCompleted) {
          remoteTrack.complete(event.track);
        }
      };
      await pc1.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
      );
      await _negotiate(pc1, pc2);

      final track = await remoteTrack.future;
      expect(track.kind, 'audio');
      await expectLater(Helper.setVolume(0.5, track), completes);
      await pc1.close();
      await pc2.close();
    }, timeout: const Timeout(Duration(seconds: 10)));

    test('setVolume finds a remote track on its own peer connection', () async {
      Future<MediaStreamTrack> receive(
        RTCRtpMediaType kind,
        List<RTCPeerConnection> pcs,
      ) async {
        final sender = await createPeerConnection(_kConfig);
        final receiver = await createPeerConnection(_kConfig);
        pcs.addAll([sender, receiver]);
        final remoteTrack = Completer<MediaStreamTrack>();
        receiver.onTrack = (RTCTrackEvent event) {
          if (!remoteTrack.isCompleted) {
            remoteTrack.complete(event.track);
          }
        };
        await sender.addTransceiver(
          kind: kind,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendOnly),
        );
        sender.onIceCandidate = (c) => receiver.addCandidate(c);
        receiver.onIceCandidate = (c) => sender.addCandidate(c);
        final offer = await sender.createOffer();
        await sender.setLocalDescription(offer);
        // Give both remote tracks the same id.
        final sdp = offer.sdp!.replaceAllMapped(
          RegExp(r'msid:(\S+) \S+'),
          (m) => 'msid:${m[1]} same-track-id',
        );
        await receiver.setRemoteDescription(
          RTCSessionDescription(sdp, offer.type),
        );
        final answer = await receiver.createAnswer();
        await receiver.setLocalDescription(answer);
        await sender.setRemoteDescription(answer);
        return remoteTrack.future;
      }

      final pcs = <RTCPeerConnection>[];
      final video = await receive(RTCRtpMediaType.RTCRtpMediaTypeVideo, pcs);
      final audio = await receive(RTCRtpMediaType.RTCRtpMediaTypeAudio, pcs);
      expect(video.id, audio.id);

      await expectLater(Helper.setVolume(0.5, audio), completes);
      for (final pc in pcs) {
        await pc.close();
      }
    }, timeout: const Timeout(Duration(seconds: 10)));
  });

  group('getUserMedia', () {
    test(
      'applies audio processing constraints to track settings',
      () async {
        final stream = await navigator.mediaDevices.getUserMedia(
          <String, dynamic>{
            'audio': <String, dynamic>{
              'echoCancellation': false,
              'noiseSuppression': false,
              'autoGainControl': false,
            },
            'video': false,
          },
        );
        final settings = stream.getAudioTracks().first.getSettings();
        expect(settings['echoCancellation'], isFalse);
        expect(settings['noiseSuppression'], isFalse);
        expect(settings['autoGainControl'], isFalse);
        await stream.dispose();
      },
      timeout: const Timeout(Duration(seconds: 10)),
    );

    test('setVolume finds a local track through its sender', () async {
      final pc = await createPeerConnection(_kConfig);
      final stream = await navigator.mediaDevices.getUserMedia(
        <String, dynamic>{'audio': true, 'video': false},
      );
      await pc.addTrack(stream.getAudioTracks().first, stream);

      final senders = await pc.getSenders();
      await expectLater(Helper.setVolume(0.5, senders.first.track!), completes);
      await stream.dispose();
      await pc.close();
    }, timeout: const Timeout(Duration(seconds: 10)));
  });

  group('RTCDataChannel', () {
    test(
      'createDataChannel returns channel with correct label',
      () async {
        final pc = await createPeerConnection(_kConfig);
        final dc = await pc.createDataChannel(
          'test-label',
          RTCDataChannelInit(),
        );
        expect(dc.label, equals('test-label'));
        await dc.close();
        await pc.close();
      },
      timeout: const Timeout(Duration(seconds: 10)),
    );

    test(
      'loopback text message exchange',
      () async {
        final pc1 = await createPeerConnection(_kConfig);
        final pc2 = await createPeerConnection(_kConfig);

        final dc2Completer = Completer<RTCDataChannel>();
        pc2.onDataChannel = (channel) {
          if (!dc2Completer.isCompleted) dc2Completer.complete(channel);
        };

        final dc1 = await pc1.createDataChannel(
          'loopback',
          RTCDataChannelInit()..ordered = true,
        );

        await _negotiate(pc1, pc2);

        final dc2 = await dc2Completer.future.timeout(
          const Duration(seconds: 10),
        );

        final dc1Open = Completer<void>();
        final dc2Open = Completer<void>();
        if (dc1.state == RTCDataChannelState.RTCDataChannelOpen) {
          dc1Open.complete();
        } else {
          dc1.onDataChannelState = (s) {
            if (s == RTCDataChannelState.RTCDataChannelOpen &&
                !dc1Open.isCompleted) {
              dc1Open.complete();
            }
          };
        }
        if (dc2.state == RTCDataChannelState.RTCDataChannelOpen) {
          dc2Open.complete();
        } else {
          dc2.onDataChannelState = (s) {
            if (s == RTCDataChannelState.RTCDataChannelOpen &&
                !dc2Open.isCompleted) {
              dc2Open.complete();
            }
          };
        }

        await Future.wait([
          dc1Open.future.timeout(const Duration(seconds: 10)),
          dc2Open.future.timeout(const Duration(seconds: 10)),
        ]);

        final dc2Received = Completer<String>();
        dc2.onMessage = (msg) {
          if (!dc2Received.isCompleted) dc2Received.complete(msg.text);
        };
        await dc1.send(RTCDataChannelMessage('hello from dc1'));
        expect(
          await dc2Received.future.timeout(const Duration(seconds: 5)),
          equals('hello from dc1'),
        );

        final dc1Received = Completer<String>();
        dc1.onMessage = (msg) {
          if (!dc1Received.isCompleted) dc1Received.complete(msg.text);
        };
        await dc2.send(RTCDataChannelMessage('hello from dc2'));
        expect(
          await dc1Received.future.timeout(const Duration(seconds: 5)),
          equals('hello from dc2'),
        );

        await dc1.close();
        await dc2.close();
        await pc1.close();
        await pc2.close();
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    test(
      'loopback binary message exchange',
      () async {
        final pc1 = await createPeerConnection(_kConfig);
        final pc2 = await createPeerConnection(_kConfig);

        final dc2Completer = Completer<RTCDataChannel>();
        pc2.onDataChannel = (channel) {
          if (!dc2Completer.isCompleted) dc2Completer.complete(channel);
        };

        final dc1 = await pc1.createDataChannel(
          'binary',
          RTCDataChannelInit()..ordered = true,
        );

        await _negotiate(pc1, pc2);

        final dc2 = await dc2Completer.future.timeout(
          const Duration(seconds: 10),
        );

        final dc1Open = Completer<void>();
        final dc2Open = Completer<void>();
        if (dc1.state == RTCDataChannelState.RTCDataChannelOpen) {
          dc1Open.complete();
        } else {
          dc1.onDataChannelState = (s) {
            if (s == RTCDataChannelState.RTCDataChannelOpen &&
                !dc1Open.isCompleted) {
              dc1Open.complete();
            }
          };
        }
        if (dc2.state == RTCDataChannelState.RTCDataChannelOpen) {
          dc2Open.complete();
        } else {
          dc2.onDataChannelState = (s) {
            if (s == RTCDataChannelState.RTCDataChannelOpen &&
                !dc2Open.isCompleted) {
              dc2Open.complete();
            }
          };
        }

        await Future.wait([
          dc1Open.future.timeout(const Duration(seconds: 10)),
          dc2Open.future.timeout(const Duration(seconds: 10)),
        ]);

        final payload = Uint8List.fromList([1, 2, 3, 4, 5]);

        final dc2Received = Completer<Uint8List>();
        dc2.onMessage = (msg) {
          if (!dc2Received.isCompleted) dc2Received.complete(msg.binary);
        };
        await dc1.send(RTCDataChannelMessage.fromBinary(payload));
        expect(
          await dc2Received.future.timeout(const Duration(seconds: 5)),
          equals(payload),
        );

        await dc1.close();
        await dc2.close();
        await pc1.close();
        await pc2.close();
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });

  group('KeyProvider', () {
    test('ratchetSharedKey depends on keyDerivationAlgorithm', () async {
      final pbkdf2Key = await _ratchetSharedKey(KeyDerivationAlgorithm.kPBKDF2);
      final hkdfKey = await _ratchetSharedKey(KeyDerivationAlgorithm.kHKDF);
      expect(hkdfKey, isNotEmpty);
      expect(hkdfKey, isNot(equals(pbkdf2Key)));
    }, timeout: const Timeout(Duration(seconds: 10)));
  });
}
