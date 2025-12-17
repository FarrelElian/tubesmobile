import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

class NotificationController extends GetxController {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  @override
  void onInit() {
    super.onInit();
    _initNotification();
  }

  void _initNotification() async {
    // 1. Request Permission (Penting untuk Android 13+)
    await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    _firebaseMessaging.getToken().then((token) {
      print("========================================");
      print("FCM TOKEN: $token");
      print("========================================");
    });

    // 2. Setup Local Notification Channel (Agar muncul Heads-up & Custom Sound)
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel_v2', // <--- UBAH JADI v2 (Ini Kuncinya!)
      'High Importance Notifications V2', // UBAH JUDULNYA JUGA
      description: 'Channel baru untuk notifikasi kopi.',
      importance: Importance.max, // Pastikan Max agar muncul Pop-up
      playSound: true,
      sound: RawResourceAndroidNotificationSound('notif_kopi'),
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Setup Inisialisasi Lokal
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    final InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        // Handle klik notifikasi saat aplikasi di Foreground/Background (via Local Notif)
        if (details.payload != null) {
          _handleMessageNavigation(details.payload!);
        }
      },
    );

    // --- LISTENER LIFECYCLE FCM ---

    // A. KONDISI FOREGROUND (Aplikasi Dibuka) [cite: 49]
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      // Tampilkan notifikasi lokal agar muncul banner (Heads-up)
      if (notification != null && android != null) {
        print("FOREGROUND NOTIF: ${message.data}"); // Log Payload [cite: 56]
        _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              icon: '@mipmap/ic_launcher',
              sound: const RawResourceAndroidNotificationSound('notif_kopi'),
              priority: Priority.high, // Wajib High agar muncul pop-up
              importance: Importance.max,
            ),
          ),
          payload: jsonEncode(message.data), // Simpan data untuk navigasi
        );
      }
    });

    // B. KONDISI BACKGROUND (Aplikasi Di-minimize & Klik Notif) [cite: 57]
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print("BACKGROUND NOTIF CLICKED: ${message.data}");
      _handleMessageNavigation(jsonEncode(message.data));
    });

    // C. KONDISI TERMINATED (Aplikasi Mati Total) [cite: 68]
    // Cek apakah aplikasi dibuka dari notifikasi saat statusnya mati
    RemoteMessage? initialMessage =
        await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      print("TERMINATED NOTIF CLICKED: ${initialMessage.data}");
      // Beri delay sedikit agar GetMaterialApp siap
      Future.delayed(const Duration(seconds: 1), () {
        _handleMessageNavigation(jsonEncode(initialMessage.data));
      });
    }
  }

  // Fungsi Navigasi Pintar (Routing sesuai Payload)
  void _handleMessageNavigation(String payloadString) {
    try {
      Map<String, dynamic> data = jsonDecode(payloadString);

      // Logika Routing: Jika ada key 'route', pergi ke sana.
      // Sesuai tema Toko Kopi: misal notifikasi promo atau status pesanan
      if (data.containsKey('route')) {
        String route = data['route'];
        // Contoh payload: { "route": "/order", "order_id": "123" }
        Get.toNamed(route, arguments: data);
      } else {
        // Default ke home jika tidak ada route spesifik
        Get.toNamed('/home');
      }
    } catch (e) {
      print("Error parsing payload: $e");
    }
  }
}
