// SPDX-FileCopyrightText: 2026 DSH Remote contributors
// SPDX-License-Identifier: MIT
// Ported from ds-harness-remote 77604776 packages/protocol/src/close-semantics.ts.

/// Close reasons, not bare application codes, distinguish a Server restart
/// from heartbeat expiry. Only the application closes in [_terminalCloses]
/// stop reconnecting; every other code (1002/1003/1008/1015, proxy resets, a
/// suspended socket's missing code) is a transport result and must return to
/// the reconnect path.
class ControlCloseClassification {
  const ControlCloseClassification({
    required this.serverShutdown,
    required this.heartbeatTimeout,
    required this.rediscoverGateway,
    required this.retryable,
    required this.replaced,
  });

  final bool serverShutdown;
  final bool heartbeatTimeout;
  final bool rediscoverGateway;
  final bool retryable;
  final bool replaced;
}

ControlCloseClassification classifyControlClose(int? code, String? reason) {
  final normalized = reason?.trim() ?? '';
  final shutdown = const [4009, 4001, 1013].contains(code) && normalized == 'server shutdown';
  final heartbeat =
      (code == 4009 && normalized == 'heartbeat timeout') || (code == 4001 && normalized == 'CONNECTION_FAILED');
  return ControlCloseClassification(
    serverShutdown: shutdown,
    heartbeatTimeout: heartbeat,
    rediscoverGateway: code == 1013 && reason == 'rediscover gateway',
    retryable: shutdown || heartbeat || !_terminalClose(code, normalized),
    replaced: code == 4003,
  );
}

/// The only application closes that carry stop-retrying semantics: rejected
/// credentials (4001 with an auth reason, 4002), takeover by another client
/// (4003), a revoked device (4004) and an unsupported protocol (4011).
bool _terminalClose(int? code, String normalizedReason) =>
    const {4002, 4003, 4004, 4011}.contains(code) ||
    (code == 4001 && const {'AUTH_INVALID', 'TOKEN_EXPIRED', 'DEVICE_REVOKED'}.contains(normalizedReason));
