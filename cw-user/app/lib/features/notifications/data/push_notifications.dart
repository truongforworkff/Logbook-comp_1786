import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushNotifications {
  static final local = FlutterLocalNotificationsPlugin();
  static StreamSubscription<RemoteMessage>? _messages;
  static StreamSubscription<String>? _refresh;
  static bool _initialized = false;
  static Future<void> resume() async {
    if (await SharedPreferencesAsync().getBool('eventa.push.enabled') == true) {
      try {
        await enable();
      } catch (_) {
        /* Browsing remains available when push cannot reconnect. */
      }
    }
  }

  static Future<void> enable() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to enable message notifications.');
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError(
        'Push is configured for Android in this coursework.',
      );
    }
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      throw StateError(
        'Notification permission was denied. Enable it in Android settings.',
      );
    }
    if (!_initialized) {
      await local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _initialized = true;
    }
    await _refresh?.cancel();
    // This server sends FCM registration tokens with Admin SDK sendEachForMulticast.
    // ignore: deprecated_member_use
    _refresh = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      unawaited(_register(token).catchError((Object _) {}));
    });
    // ignore: deprecated_member_use
    await _register(await FirebaseMessaging.instance.getToken());
    await SharedPreferencesAsync().setBool('eventa.push.enabled', true);
    _messages ??= FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (notification == null) return;
      unawaited(
        local.show(
          id: message.messageId.hashCode & 0x7fffffff,
          title: notification.title,
          body: notification.body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'eventa_messages',
              'Event messages',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
        ),
      );
    });
  }

  static Future<String> _device() async {
    final preferences = SharedPreferencesAsync();
    var id = await preferences.getString('eventa.push.device');
    if (id == null) {
      id = base64UrlEncode(
        List.generate(24, (_) => Random.secure().nextInt(256)),
      );
      await preferences.setString('eventa.push.device', id);
    }
    return id;
  }

  static Future<void> _register(String? token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || token == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('devices')
        .doc(await _device())
        .set({'token': token});
  }

  static Future<void> signOut() async {
    await _refresh?.cancel();
    _refresh = null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(await _device())
          .delete();
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    }
    await _refresh?.cancel();
    _refresh = null;
    await FirebaseAuth.instance.signOut();
  }
}
