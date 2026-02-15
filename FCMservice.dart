import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_practice/app/module/Testing.dart';
import 'package:get/get.dart';
import '../../app/routes/app_routes.dart';

// Background message handler - must be top-level function
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling background message: ${message.messageId}');
  print('Title: ${message.notification?.title}');
  print('Body: ${message.notification?.body}');
  print('Data: ${message.data}');
}

class FcmService extends GetxService {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();

  // Observable variables
  final RxString fcmToken = ''.obs;
  final Rx<RemoteMessage?> lastMessage = Rx(null);
  final RxBool isNotificationPermissionGranted = false.obs;

  // Store pending notification data
  Map<String, dynamic>? _pendingNotificationData;

  Future<FcmService> init() async {
    await _requestPermission();
    await _initializeLocalNotifications();
    await _configureFCM();
    // await _getToken();
    return this;
  }

  // Request notification permissions
  Future<void> _requestPermission() async {
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    isNotificationPermissionGranted.value =
        settings.authorizationStatus == AuthorizationStatus.authorized;
    print('Notification permission: ${settings.authorizationStatus}');
  }

  // Initialize local notifications for Android
  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
    settings:   initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create Android notification channel
    if (Platform.isAndroid) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'high_importance_channel',
        'High Importance Notifications',
        description: 'This channel is used for important notifications.',
        importance: Importance.high,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation;
      AndroidFlutterLocalNotificationsPlugin()
          ?.createNotificationChannel(channel);
    }
  }

  // Configure FCM listeners
  Future<void> _configureFCM() async {
    // Set background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle when app is opened from background state
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    // Check if app was opened from a terminated state
    RemoteMessage? initialMessage =
    await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      print('🟢 APP OPENED FROM TERMINATED STATE');
      _handleMessageOpenedApp(initialMessage);
    }
  }

  // Handle foreground messages
  void _handleForegroundMessage(RemoteMessage message) {
    print('Foreground message received!');
    print('Title: ${message.notification?.title}');
    print('Body: ${message.notification?.body}');
    print('Data: ${message.data}');

    lastMessage.value = message;

    // Show local notification when app is in foreground
    _showLocalNotification(message);
  }

  // Handle when notification is tapped (app opened from background/terminated)
  void _handleMessageOpenedApp(RemoteMessage message) {
    print('🟢 NOTIFICATION OPENED APP');
    print('Title: ${message.notification?.title}');
    print('Body: ${message.notification?.body}');
    print('Data: ${message.data}');

    lastMessage.value = message;

    // Store the data and navigate when ready
    _pendingNotificationData = Map<String, dynamic>.from(message.data);
    _navigateWhenReady();
  }

  // Handle notification tap from local notifications
  void _onNotificationTapped(NotificationResponse response) {
    print('🟢 LOCAL NOTIFICATION TAPPED: ${response.payload}');

    // You can parse the payload here if needed
    // For now, we'll use the last message data
    if (lastMessage.value != null) {
      _pendingNotificationData = Map<String, dynamic>.from(lastMessage.value!.data);
      _navigateWhenReady();
    }
  }

  // Navigate when GetX is ready
  void _navigateWhenReady() {
    print('🟢 NAVIGATE WHEN READY CALLED');

    if (_pendingNotificationData == null || _pendingNotificationData!.isEmpty) {
      print('🔴 NO PENDING DATA');
      return;
    }

    // Wait for GetX to be ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _performNavigation();
    });
  }
  void _performNavigation() {
    if (_pendingNotificationData == null) return;

    print('🟢 PERFORMING NAVIGATION');
    print('🟢 DATA: $_pendingNotificationData');

    if (!_pendingNotificationData!.containsKey('screen')) {
      print('🔴 NO SCREEN KEY FOUND');
      _pendingNotificationData = null;
      return;
    }

    final screen = _pendingNotificationData!['screen'];
    print('🟢 SCREEN VALUE: $screen');
    print('🟢 SCREEN TYPE: ${screen.runtimeType}');

    // Remove quotes if present and trim whitespace
    final cleanScreen = screen.toString().replaceAll('"', '').trim();
    print('🟢 CLEAN SCREEN VALUE: $cleanScreen');

    // Clear pending data before navigation
    final navigationData = Map<String, dynamic>.from(_pendingNotificationData!);
    _pendingNotificationData = null;

    // Perform navigation based on screen type
    switch (cleanScreen) {
      case 'home':
        print('🟢 NAVIGATING TO DETAIL SCREEN');
        // Use Future.delayed to ensure navigation happens after current frame
        Future.delayed(Duration.zero, () {
          Get.toNamed(Routes.Testingscreen);
        });
        break;
      case 'profile':
        Future.delayed(Duration.zero, () {
          Get.toNamed('/profile', arguments: navigationData);
        });
        break;
      default:
        print('🔴 UNKNOWN SCREEN TYPE: $cleanScreen');
        break;
    }
  }

  // Public method to handle pending navigation (call this from main.dart)
  void handlePendingNavigation() {
    if (_pendingNotificationData != null) {
      print('🟢 HANDLING PENDING NAVIGATION FROM MAIN');
      _navigateWhenReady();
    }
  }

  // Show local notification
  Future<void> _showLocalNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null) {
      await _localNotifications.show(
       id:  notification.hashCode,
       title:  notification.title,
       body:  notification.body,
      notificationDetails:   NotificationDetails(
          android: AndroidNotificationDetails(
            'high_importance_channel',
            'High Importance Notifications',
            channelDescription:
            'This channel is used for important notifications.',
            importance: Importance.high,
            priority: Priority.high,
            icon: android?.smallIcon ?? '@mipmap/ic_launcher',
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: message.data.toString(),
      );
    }
  }

  // Get FCM token
  Future<void> _getToken() async {
    try {
      String? token = await _firebaseMessaging.getToken();
      if (token != null) {
        fcmToken.value = token;
        print('FCM Token: $token');
        _sendTokenToServer(token);
      }
    } catch (e) {
      print('Error getting FCM token: $e');
    }

    // Listen for token refresh
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      fcmToken.value = newToken;
      print('FCM Token refreshed: $newToken');
      _sendTokenToServer(newToken);
    });
  }

  // Send token to your backend server
  Future<void> _sendTokenToServer(String token) async {
    print('Sending token to server: $token');
    // TODO: Implement your API call here
  }

  // Subscribe to topic
  Future<void> subscribeToTopic(String topic) async {
    try {
      await _firebaseMessaging.subscribeToTopic(topic);
      print('Subscribed to topic: $topic');
    } catch (e) {
      print('Error subscribing to topic: $e');
    }
  }

  // Unsubscribe from topic
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      print('Unsubscribed from topic: $topic');
    } catch (e) {
      print('Error unsubscribing from topic: $e');
    }
  }

  // Delete FCM token
  Future<void> deleteToken() async {
    try {
      await _firebaseMessaging.deleteToken();
      fcmToken.value = '';
      print('FCM token deleted');
    } catch (e) {
      print('Error deleting FCM token: $e');
    }
  }
}