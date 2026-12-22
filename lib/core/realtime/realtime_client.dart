import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

abstract class IRealtimeClient {
  Future<void> connect();
  void disconnect();
  String? get socketId;
  bool get isConnected;
  Stream<RealtimeEvent> on(String entity);
  Stream<void> get onResync;
  void dispose();
}

class RealtimeClient implements IRealtimeClient {
  static const String _tokenKey = 'access_token';

  final String _baseUrl;
  final FlutterSecureStorage _storage;
  final VoidCallback? onSessionRevoked;
  final VoidCallback? onAuthError;

  final StreamController<RealtimeEvent> _eventController =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<void> _resyncController =
      StreamController<void>.broadcast();

  io.Socket? _socket;
  bool _hasConnectedOnce = false;
  bool _disposed = false;
  DateTime? _lastAuthErrorAt;
  Timer? _authRetryTimer;
  int _authFailures = 0;

  RealtimeClient({
    String? baseUrl,
    FlutterSecureStorage? storage,
    this.onSessionRevoked,
    this.onAuthError,
  })  : _baseUrl = _resolveSocketOrigin(baseUrl ?? apiBaseUrl),
        _storage = storage ?? const FlutterSecureStorage();

  static String _resolveSocketOrigin(String url) {
    final uri = Uri.parse(url);
    return uri.hasAuthority ? uri.origin : url;
  }

  @override
  String? get socketId => (_socket?.connected == true) ? _socket?.id : null;

  @override
  bool get isConnected => _socket?.connected == true;

  @override
  Stream<RealtimeEvent> on(String entity) {
    return _eventController.stream.where((event) => event.entity == entity);
  }

  @override
  Stream<void> get onResync => _resyncController.stream;

  io.Socket _ensureSocket() {
    if (_socket != null) return _socket!;

    final options = io.OptionBuilder()
        .setTransports(['websocket'])
        .disableAutoConnect()
        .enableReconnection()
        .enableForceNew()
        .setAuthFn((callback) async {
          try {
            final token = await _storage.read(key: _tokenKey);
            callback({
              if (token != null && token.isNotEmpty) 'token': token,
            });
          } catch (_) {
            callback(<String, dynamic>{});
          }
        })
        .build();

    final socket = io.io(_baseUrl, options);

    socket.onConnect((_) {
      if (_disposed) return;
      _cancelAuthRetry();
      if (_hasConnectedOnce) {
        _resyncController.add(null);
      } else {
        _hasConnectedOnce = true;
      }
    });

    socket.on(RealtimeEventName.sync, (raw) {
      if (_disposed || raw is! Map) return;
      _eventController.add(
        RealtimeEvent.fromJson(Map<String, dynamic>.from(raw)),
      );
    });

    socket.onDisconnect((reason) {
      if (_disposed) return;
      // Server chủ động ngắt kết nối (thu hồi phiên / logout / reset mật khẩu)
      if (reason == 'io server disconnect') {
        _hasConnectedOnce = false;
        socket.disconnect();
        onSessionRevoked?.call();
      }
    });

    socket.onConnectError((err) {
      if (_disposed) return;
      final message = err?.toString() ?? '';
      if (message.contains('UNAUTHORIZED')) {
        final now = DateTime.now();
        if (_lastAuthErrorAt == null ||
            now.difference(_lastAuthErrorAt!) >= const Duration(seconds: 3)) {
          _lastAuthErrorAt = now;
          onAuthError?.call();
        }
        _scheduleAuthRetry();
      }
    });

    _socket = socket;
    return socket;
  }

  /// Thư viện không tự nối lại khi bắt tay bị từ chối, nên tự thử lại
  /// để dùng token mới sau khi phiên được làm mới.
  void _scheduleAuthRetry() {
    // Trong lúc bị từ chối có thể đã lỡ tin, nối được thì phải tải bù.
    _hasConnectedOnce = true;
    _authRetryTimer?.cancel();
    final seconds = min(30, 2 << min(_authFailures++, 4));
    _authRetryTimer = Timer(Duration(seconds: seconds), connect);
  }

  void _cancelAuthRetry() {
    _authRetryTimer?.cancel();
    _authFailures = 0;
  }

  @override
  Future<void> connect() async {
    if (_disposed) return;
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token == null || token.isEmpty) return;
    } catch (_) {
      return;
    }

    final socket = _ensureSocket();
    if (!socket.connected) {
      socket.connect();
    }
  }

  @override
  void disconnect() {
    _cancelAuthRetry();
    _hasConnectedOnce = false;
    _socket?.disconnect();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelAuthRetry();
    _hasConnectedOnce = false;
    _socket?.dispose();
    _socket = null;
    _eventController.close();
    _resyncController.close();
  }
}
