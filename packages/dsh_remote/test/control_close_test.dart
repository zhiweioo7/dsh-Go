import 'package:dsh_remote/src/protocol/close_semantics.dart';
import 'package:test/test.dart';

void main() {
  test('shutdown and heartbeat are classified by code and reason together', () {
    for (final code in [4009, 4001, 1013]) {
      final close = classifyControlClose(code, ' server shutdown ');
      expect(close.serverShutdown, isTrue);
      expect(close.heartbeatTimeout, isFalse);
      expect(close.retryable, isTrue);
    }
    for (final pair in [(4009, 'heartbeat timeout'), (4001, 'CONNECTION_FAILED')]) {
      final close = classifyControlClose(pair.$1, pair.$2);
      expect(close.heartbeatTimeout, isTrue);
      expect(close.serverShutdown, isFalse);
      expect(close.retryable, isTrue);
    }
    for (final code in [4009, 4001]) {
      expect(classifyControlClose(code, '').retryable, isTrue);
    }
  });

  test('only the exact migration hint supersedes lease recovery', () {
    expect(classifyControlClose(1013, 'rediscover gateway').rediscoverGateway, isTrue);
    expect(classifyControlClose(1012, 'rediscover gateway').rediscoverGateway, isFalse);
    expect(classifyControlClose(1013, 'rediscover gateway ').rediscoverGateway, isFalse);
    expect(classifyControlClose(1013, 'server shutdown').rediscoverGateway, isFalse);
  });

  test('replacement, auth and version application closes do not retain tunnels', () {
    expect(classifyControlClose(4003, 'CONNECTION_REPLACED').replaced, isTrue);
    for (final code in [4002, 4003, 4004, 4011]) {
      expect(classifyControlClose(code, '').retryable, isFalse);
    }
    for (final reason in ['AUTH_INVALID', 'TOKEN_EXPIRED', 'DEVICE_REVOKED']) {
      expect(classifyControlClose(4001, reason).retryable, isFalse);
    }
  });

  test('transport-level closes always return to the reconnect path', () {
    // A suspended socket, a proxy reset or a policy close carries no
    // application semantics: retry instead of sticking on 连接失败.
    for (final code in [1000, 1001, 1002, 1003, 1006, 1008, 1011, 1012, 1013, 1015, 4008, 4012, 4999, null]) {
      expect(classifyControlClose(code, '').retryable, isTrue, reason: 'close code $code');
      expect(classifyControlClose(code, 'AUTH_INVALID').retryable, isTrue, reason: 'close code $code');
    }
    expect(classifyControlClose(4001, 'unrecognized reason').retryable, isTrue);
  });
}
