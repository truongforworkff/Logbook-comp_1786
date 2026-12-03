import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushNotifications {
  static const _topic = 'eventa_public_events';
  static const _eventsKey = 'eventa.push.publicEvents';
  static const _ownerKey = 'eventa.push.messageOwner';
  static const _deviceKey = 'eventa.push.device';
  static const _eventsChannel = AndroidNotificationChannel(
    'eventa_events',
    'Public event updates',
    importance: Importance.high,
  );
  static const _messagesChannel = AndroidNotificationChannel(
    'eventa_messages',
    'Event messages',
    importance: Importance.high,
  );
  static final _local = FlutterLocalNotificationsPlugin();
  static final _preferences = SharedPreferencesAsync();
  static Future<void>? _initializing;
  static Future<void> _deviceChanges = Future.value();
  static void Function(String)? _open;

  static bool get available =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty;

  static Future<void> start(void Function(String) open) async {
    if (!available) return;
    _open = open;
    await _initialize();
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _openPayload(launch?.notificationResponse?.payload);
    } else {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) _openPayload(_payload(message));
    }
  }

  static Future<void> _initialize() => _initializing ??= _setup();

  static Future<void> _setup() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openPayload(response.payload),
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_eventsChannel);
    await android?.createNotificationChannel(_messagesChannel);
    FirebaseMessaging.onMessage.listen((message) {
      unawaited(_show(message).catchError((Object _) {}));
    });
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _openPayload(_payload(message)),
    );
    // Firebase Admin sends FCM registration tokens with sendEachForMulticast.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      unawaited(_refreshToken(token).catchError((Object _) {}));
    });
  }

  static String _payload(RemoteMessage message) {
    if (message.data['type'] == 'events') return 'events';
    final id = message.data['eventId'];
    return id is String && id.isNotEmpty && !id.contains('/')
        ? 'group/$id'
        : 'messages';
  }

  static void _openPayload(String? payload) {
    if (payload != null) _open?.call(payload);
  }

  static Future<void> _show(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    final payload = _payload(message);
    final isPublic = payload == 'events';
    final enabled = isPublic
        ? await eventAlertsEnabled()
        : await messageAlertsEnabled();
    if (!enabled) return;
    final channel = isPublic ? _eventsChannel : _messagesChannel;
    await _local.show(
      id: (message.messageId ?? payload).hashCode & 0x7fffffff,
      title: notification.title,
      body: notification.body,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  static Future<bool> eventAlertsEnabled() async =>
      available && await _preferences.getBool(_eventsKey) == true;

  static Future<bool> messageAlertsEnabled() async {
    if (!available) return false;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null && await _preferences.getString(_ownerKey) == uid;
  }

  static Future<void> _requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      throw StateError(
        'Allow notifications in Android settings to receive alerts.',
      );
    }
    await _initialize();
  }

  static Future<void> setEventAlerts(bool enabled) async {
    if (!available) {
      throw StateError('Device alerts require Eventa for Android.');
    }
    if (enabled) {
      await _requestPermission();
      // The server publishes to this public topic with the Firebase Admin SDK.
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.subscribeToTopic(_topic);
    } else {
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.unsubscribeFromTopic(_topic);
    }
    await _preferences.setBool(_eventsKey, enabled);
  }

  static Future<void> _updateDevice(Future<void> Function() update) {
    final operation = _deviceChanges.then((_) => update());
    _deviceChanges = operation.catchError((Object _) {});
    return operation;
  }

  static Future<void> setMessageAlerts(bool enabled) => _updateDevice(() async {
    if (!available) {
      throw StateError('Device alerts require Eventa for Android.');
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to receive message alerts.');
    if (enabled) {
      await _requestPermission();
      final profile = await FirebaseFirestore.instance
          .doc('users/$uid')
          .get(const GetOptions(source: Source.server));
      if (!profile.exists || profile.data()?['role'] == 'admin') {
        throw StateError('Sign in with an attendee account.');
      }
      await _register(uid);
      await _preferences.setString(_ownerKey, uid);
    } else {
      await _removeRegistration(uid);
    }
  });

  static Future<void> resume(String uid) => _updateDevice(() async {
    if (!available || await _preferences.getString(_ownerKey) != uid) return;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        await _register(uid);
      }
    } catch (_) {
      // The account remains usable if device registration needs a retry.
    }
  });

  static Future<void> _refreshToken(String token) => _updateDevice(() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && await _preferences.getString(_ownerKey) == uid) {
      await _register(uid, token: token);
    }
  });

  static Future<void> _register(String uid, {String? token}) async {
    // ignore: deprecated_member_use
    token ??= await FirebaseMessaging.instance.getToken();
    if (token == null) {
      throw StateError('Android could not register this device.');
    }
    var id = await _preferences.getString(_deviceKey);
    if (id == null) {
      id = base64UrlEncode(
        List.generate(24, (_) => Random.secure().nextInt(256)),
      );
      await _preferences.setString(_deviceKey, id);
    }
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Account changed. Sign in and try again.');
    }
    await _device(uid, id).set({'token': token});
  }

  static DocumentReference<Map<String, dynamic>> _device(
    String uid,
    String id,
  ) => FirebaseFirestore.instance.doc('users/$uid/devices/$id');

  static Future<void> _removeRegistration(String uid) async {
    final id = await _preferences.getString(_deviceKey);
    if (id != null) await _device(uid, id).delete();
    if (await _preferences.getString(_ownerKey) == uid) {
      await _preferences.remove(_ownerKey);
    }
  }

  static Future<void> signOut() => _updateDevice(() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && available) await _removeRegistration(uid);
    await FirebaseAuth.instance.signOut();
  });
}
