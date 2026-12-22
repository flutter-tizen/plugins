## 0.2.8

* Fix `MediaStreamTrack.captureFrame` occasionally waiting for the full timeout before returning a captured frame.
* Fix `Helper.setVolume` failing to find remote audio tracks received with Unified Plan.

## 0.2.7

* Apply `echoCancellation`, `noiseSuppression` and `autoGainControl` audio constraints.

## 0.2.6

* Fix a data race on the data channel observer map between the signaling thread and the platform thread.
* Fix the `keyDerivationAlgorithm` option of `KeyProviderOptions` being ignored.
* Fix `RTCRtpSender.setParameters` ignoring changes to `encodings`.
* Fix the platform task runner holding its queue lock while running tasks.

## 0.2.5

* Follow the analysis options of the frontend plugin.
* Fix a crash when parsing media constraints with unsupported value types.
* Fix a mismatched `delete` of the video frame buffer.

## 0.2.4

* Update analysis_options.yaml for Flutter 3.47.0.
* Update integration tests.
* Update the repository URL to use the `main` branch.

## 0.2.3

* Fix `RTCPeerConnection.close()` to be idempotent; calling it more than once no longer throws an error.

## 0.2.2

* Support x86_64

## 0.2.1

* Remove Ecore api

## 0.2.0

* Update minimum Flutter and Dart version to 3.13 and 3.1.
* Fix analyze issue.
* Update code format.
* Adds compatibility with `http` 1.0 in example.
* Update flutter_webrtc to 1.4.1.

## 0.1.3

* Increase the minimum Flutter version to 3.3.
* Update libwebrtc to m114 version.
* Update flutter_webrtc to 0.9.46.
* Update and format flutter_webrtc_demo.
* Support the empty candidate for 'addIceCandidate' api.

## 0.1.2

* Update flutter_webrtc to 0.9.28.
* Fix the data channel not working issue in flutter_webrtc_demo.
* Support frame cryptor.

## 0.1.1

* Update flutter_webrtc to 0.9.23.
* Fix crash on application exit.

## 0.1.0

* Initial release.
