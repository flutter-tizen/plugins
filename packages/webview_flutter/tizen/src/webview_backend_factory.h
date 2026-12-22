// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef FLUTTER_PLUGIN_WEBVIEW_BACKEND_FACTORY_H_
#define FLUTTER_PLUGIN_WEBVIEW_BACKEND_FACTORY_H_

#include <memory>

#include "webview_backend.h"

enum class BackendKind {
  // NOTE: Tizen 9.0 and below. Unlike kEwk (Tizen 10.0), the engine does not
  // subtract the web view's left offset from touch points.
  // See https://github.com/flutter-tizen/plugins/pull/1231.
  kEwkLegacy,
  kEwk,
  kEwkWrapper,
  kWvStandalone,
};

class WebViewBackendFactory {
 public:
  static BackendKind GetBackend();

  static std::unique_ptr<WebViewBackend> Create(
      WebViewBackend::Delegate* delegate);

  static void InitializeEngine();

  static bool EnsureEngineInitialized(bool engine_policy);

  static void ShutdownEngine();
};

#endif  // FLUTTER_PLUGIN_WEBVIEW_BACKEND_FACTORY_H_
