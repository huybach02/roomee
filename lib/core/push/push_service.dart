import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/notification/data/notification_repository.dart';

/// Dữ liệu đính kèm trong FCM `data` payload khi mở thông báo push.
class PushPayload {
  final String? notificationId;
  final String type;
  final String? workspaceId;
  final String? entityId;

  const PushPayload({
    this.notificationId,
    required this.type,
    this.workspaceId,
    this.entityId,
  });

  static String? _nonEmpty(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  factory PushPayload.fromMap(Map<String, dynamic> map) {
    return PushPayload(
      notificationId: _nonEmpty(map['notificationId']),
      type: _nonEmpty(map['type']) ?? '',
      workspaceId: _nonEmpty(map['workspaceId']),
      entityId: _nonEmpty(map['entityId']),
    );
  }

  Map<String, dynamic> toMap() => {
    'notificationId': notificationId ?? '',
    'type': type,
    'workspaceId': workspaceId ?? '',
    'entityId': entityId ?? '',
  };

  String toJsonString() => jsonEncode(toMap());

  static PushPayload? tryParseJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PushPayload.fromMap(decoded);
      }
    } catch (_) {}
    return null;
  }
}

/// Giao diện quản lý push notification (optional trong `MyApp` để widget test không cần Firebase).
abstract class IPushService {
  /// Bắn ra khi người dùng bấm vào thông báo (app đang mở hoặc chạy nền).
  Stream<PushPayload> get onTap;

  /// Bắn ra khi nhận push lúc app đang mở (dùng để làm mới badge).
  Stream<void> get onForegroundMessage;

  Future<void> init();
  Future<void> register({String? locale});
  Future<void> syncLocale(String locale);
  Future<void> unregister();

  /// Lấy và xoá payload mở app từ trạng thái đã đóng (cold start).
  PushPayload? consumePending();

  void dispose();
}

class PushService implements IPushService {
  static const String androidChannelId = 'roomee_default';
  static const Set<String> chatMessageTypes = {'chat.message', 'chat.internal'};
  static const String androidIcon = '@drawable/ic_notification';

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _localNotifications;
  final INotificationRepository _repository;

  /// Cuộc trò chuyện đang hiện trên màn thì không cần hiện thông báo tin mới.
  final bool Function(String? conversationId)? _isConversationShowing;

  final _onTapController = StreamController<PushPayload>.broadcast();
  final _onForegroundMessageController = StreamController<void>.broadcast();

  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;
  StreamSubscription<String>? _tokenRefreshSub;

  PushPayload? _pendingOpen;
  bool _initialized = false;
  bool _isRegistered = false;
  String? _currentLocale;
  String? _lastToken;

  PushService({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
    INotificationRepository? repository,
    this._isConversationShowing,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _localNotifications =
           localNotifications ?? FlutterLocalNotificationsPlugin(),
       _repository = repository ?? NotificationRepository();

  @override
  Stream<PushPayload> get onTap => _onTapController.stream;

  @override
  Stream<void> get onForegroundMessage => _onForegroundMessageController.stream;

  @override
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings(androidIcon),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _handleLocalNotificationTap,
    );

    final channel = AndroidNotificationChannel(
      androidChannelId,
      t('notificationChannelName'),
      importance: Importance.high,
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    // iOS: tắt alert/sound mặc định khi foreground để local notification hiện đồng nhất với Android.
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );

    _onMessageSub = FirebaseMessaging.onMessage.listen(
      _handleForegroundMessage,
    );
    _onMessageOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleRemoteMessageTap,
    );

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _pendingOpen = PushPayload.fromMap(initialMessage.data);
    } else {
      final launchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _pendingOpen = PushPayload.tryParseJson(
          launchDetails?.notificationResponse?.payload,
        );
      }
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!_onForegroundMessageController.isClosed) {
      _onForegroundMessageController.add(null);
    }

    final notification = message.notification;
    if (notification == null) return;

    final payload = PushPayload.fromMap(message.data);
    final channelName = t('notificationChannelName');

    // Tin nhắn cùng cuộc trò chuyện dùng chung một dòng thông báo.
    final tag = chatMessageTypes.contains(payload.type)
        ? payload.entityId
        : null;
    if (tag != null && (_isConversationShowing?.call(tag) ?? false)) return;
    // Android: FCM dùng id 0 cho push có tag, trùng cả hai thì mới thay được nhau.
    final id = tag != null && defaultTargetPlatform == TargetPlatform.android
        ? 0
        : (tag ?? message).hashCode & 0x7fffffff;

    try {
      await _localNotifications.show(
        id: id,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            androidChannelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
            icon: androidIcon,
            tag: tag,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            threadIdentifier: tag,
          ),
        ),
        payload: payload.toJsonString(),
      );
    } catch (e) {
      debugPrint('[PushService] Failed to show local notification: $e');
    }
  }

  void _handleRemoteMessageTap(RemoteMessage message) {
    _dispatchTap(PushPayload.fromMap(message.data));
  }

  void _handleLocalNotificationTap(NotificationResponse response) {
    final payload = PushPayload.tryParseJson(response.payload);
    if (payload != null) {
      _dispatchTap(payload);
    }
  }

  void _dispatchTap(PushPayload payload) {
    if (_onTapController.hasListener && !_onTapController.isClosed) {
      _onTapController.add(payload);
    } else {
      _pendingOpen = payload;
    }
  }

  @override
  Future<void> register({String? locale}) async {
    _isRegistered = true;
    if (locale != null && locale.isNotEmpty) {
      _currentLocale = locale;
    }

    try {
      await _messaging.requestPermission();
      // Dùng FCM registration token chuẩn (register()/onRegistered yêu cầu bật FID opt-in).
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (!_isRegistered) return;

      if (token != null && token.isNotEmpty) {
        _lastToken = token;
        await _sendToken(token, _currentLocale);
      }

      await _tokenRefreshSub?.cancel();
      // ignore: deprecated_member_use
      _tokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) {
        if (!_isRegistered || newToken.isEmpty) return;
        _lastToken = newToken;
        _sendToken(newToken, _currentLocale);
      });
    } catch (e) {
      debugPrint('[PushService] Register failed: $e');
    }
  }

  @override
  Future<void> syncLocale(String locale) async {
    _currentLocale = locale;
    if (!_isRegistered) return;

    try {
      // ignore: deprecated_member_use
      final token = _lastToken ?? await _messaging.getToken();
      if (!_isRegistered || token == null || token.isEmpty) return;
      _lastToken = token;
      await _sendToken(token, locale);
    } catch (e) {
      debugPrint('[PushService] Sync locale failed: $e');
    }
  }

  Future<void> _sendToken(String token, String? locale) async {
    try {
      await _repository.registerDeviceToken(token, locale: locale);
    } catch (e) {
      debugPrint('[PushService] Failed to upload device token: $e');
    }
  }

  @override
  Future<void> unregister() async {
    _isRegistered = false;
    _lastToken = null;
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    try {
      // ignore: deprecated_member_use
      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('[PushService] Delete token failed: $e');
    }
  }

  @override
  PushPayload? consumePending() {
    final pending = _pendingOpen;
    _pendingOpen = null;
    return pending;
  }

  @override
  void dispose() {
    _onMessageSub?.cancel();
    _onMessageOpenedAppSub?.cancel();
    _tokenRefreshSub?.cancel();
    _onTapController.close();
    _onForegroundMessageController.close();
  }
}
