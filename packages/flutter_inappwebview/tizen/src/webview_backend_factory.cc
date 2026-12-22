// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "webview_backend_factory.h"

#include <system_info.h>

#include <cstdio>
#include <cstdlib>

#include "ewk_webview_backend.h"
#include "log.h"
#include "wv_webview_backend.h"

namespace {

BackendKind DefaultBackendForPlatform() {
  int major = 0, minor = 0;
  char* value = nullptr;
  int ret = system_info_get_platform_string(
      "http://tizen.org/feature/platform.version", &value);
  if (ret == SYSTEM_INFO_ERROR_NONE && value) {
    std::sscanf(value, "%d.%d", &major, &minor);
  }
  if (value) {
    free(value);
  }
  if (major >= 11) {
    return BackendKind::kWvStandalone;
  }
  if (major == 10 && minor >= 1) {
    return BackendKind::kEwkWrapper;
  }
  if (major < 10) {
    return BackendKind::kEwkLegacy;
  }
  return BackendKind::kEwk;
}

BackendKind GetSelectedBackend() {
  BackendKind kind = WebViewBackendFactory::GetBackend();
  return kind == BackendKind::kEwkLegacy ? BackendKind::kEwk : kind;
}

bool g_wv_engine_initialized = false;

}  // namespace

BackendKind WebViewBackendFactory::GetBackend() {
  static const BackendKind kind = DefaultBackendForPlatform();
  return kind;
}

std::unique_ptr<WebViewBackend> WebViewBackendFactory::Create(
    WebViewBackend::Delegate* delegate) {
  BackendKind kind = GetSelectedBackend();
  if (kind != BackendKind::kEwk) {
    if (!g_wv_engine_initialized) {
      LOG_ERROR("WV engine is not initialized; cannot create WebView.");
      return nullptr;
    }
    return std::make_unique<WvWebViewBackend>(delegate);
  }
  return std::make_unique<EwkWebViewBackend>(delegate);
}

void WebViewBackendFactory::InitializeEngine() {
  BackendKind kind = GetSelectedBackend();
  if (kind != BackendKind::kEwk) {
    if (!WvWebViewBackend::GlobalInitialize(kind ==
                                            BackendKind::kWvStandalone)) {
      LOG_ERROR("wv_init() failed; engine not started.");
      return;
    }
    g_wv_engine_initialized = true;
    return;
  }
  EwkWebViewBackend::GlobalInitialize();
}

void WebViewBackendFactory::ShutdownEngine() {
  if (GetSelectedBackend() != BackendKind::kEwk) {
    if (g_wv_engine_initialized) {
      WvWebViewBackend::GlobalShutdown();
      g_wv_engine_initialized = false;
    }
    return;
  }
  EwkWebViewBackend::GlobalShutdown();
}
