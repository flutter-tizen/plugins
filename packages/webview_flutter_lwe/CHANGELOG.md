## 0.6.2

* Update lightweight web engine (1.6.1).

## 0.6.1

* Bind the integration test server to the loopback address.
* Fix a webview that stops updating after its working buffer is released.

## 0.6.0

* Update lightweight web engine (1.5.11).
* Increase the minimum Tizen version to 6.0.
* Disable multimedia support.
* Omit obvious local variable types.
* Reformat with a line length of 100.

## 0.5.6

* Update webview_flutter to 4.14.1.
* Update webview_flutter_platform_interface to 2.15.1.
* Update minimum Flutter and Dart version to 3.38 and 3.10.
* Implement `getCookies` for the cookie manager.
* Register the cookie manager channel at the plugin level so that it works before a WebView is created or after the last one is disposed.
* Update limitations in README.

## 0.5.5

* Add an `implements` entry to the pubspec to improve discoverability on pub.dev.

## 0.5.4

* Update the repository URL to use the `main` branch.

## 0.5.3

* Update lightweight web engine (1.5.1).

## 0.5.2

* Update lightweight web engine (1.4.1).
* Add an optional `preferMainThread` parameter to `LWE::Initialize`.

## 0.5.1

* Update the README.md.

## 0.5.0

* Implement `onUrlChange` for the navigation delegate.
* Fix navigation delegate callbacks being dropped when the navigation delegate
  is replaced after the WebView is created.
* Fix a crash on the raster thread when a WebView is disposed while a frame is
  still being composited.
* Fix a use-after-free when navigation-delegate or JavaScript-channel callbacks
  run after the WebView has been disposed.
* Add 1 integration test case.
* Update lightweight web engine (1.3.40).

## 0.4.1

* Remove Ecore API.

## 0.4.0

* Update minimum supported SDK version to Flutter 3.32/Dart 3.8.
* Update webview_flutter to 4.13.1.
* Update webview_flutter_platform_interface to 2.13.0.
* Add support for setVerticalScrollBarEnabled, setHorizontalScrollBarEnabled, supportsSetScrollBarsEnabled APIs
* Update lightweight web engine(1.3.36).

## 0.3.9

* Update code format.
* Fix bugs for Tizen 10.0 support

## 0.3.8

* Update the LICENSE file so that it is recognized by pub.dev.

## 0.3.7

* Update lightweight web engine(1.3.8).

## 0.3.6

* Update minimum Flutter and Dart version to 3.24 and 3.5.
* Update the example main app.
* Update webview_flutter to 4.10.0.
* Update webview_flutter_platform_interface to 2.10.0.
* Add removeJavaScriptChannel method call.
* Fix deadlock issue caused by calling setBackgroundColor() after the WebViewController is created.

## 0.3.5

* Fix an issue where platform channel isn't called on the main thread.
* Update lightweight web engine(1.3.7) to fix a crash issue that occurs when opening https://flutter.dev

## 0.3.4

* Update lightweight web engine(1.3.3).

## 0.3.3

* Update lightweight web engine(1.3.0).

## 0.3.2

* Update lightweight web engine(1.2.2).

## 0.3.1

* Fix new lint warnings.
* Update minimum Flutter and Dart version to 3.13 and 3.1.
* Supports multiple JavaScriptChannel method call.

## 0.3.0

* Update webivew_flutter to 4.4.2.
* Update webview_flutter_platform_interface to 2.6.0.
* Update integration_test.
* Add pub topics to package metadata.
* Add support to retrieve the user agent. See `LweWebViewController.getUserAgent`.
* Apply Platform API change.
* Increase the minimum Flutter version to 3.3.

## 0.2.0

* Update webivew_flutter to 4.0.2.
* Update webview_flutter_platform_interface to 2.0.1.

## 0.1.1

* Use only error type names defined in `web_resource_error.dart`.
* Remove unused dependencies.

## 0.1.0

* Initial release.
* Rename the package from webview_flutter_tizen to webview_flutter_lwe.
