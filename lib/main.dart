import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'noti.dart';

// 🔹 Local Notifications plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// 🔹 Firebase config (tumhari wali real values rakhi hain)
const FirebaseOptions firebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyBYyBDeT_XNoSKPqYLt-fLI_031RE1sD6Q',
  appId: '1:30348276158:android:b013d0880395b7f05ec9ef',
  messagingSenderId: '30348276158',
  projectId: 'weapondetection-442e5',
  databaseURL: 'https://weapondetection-442e5-default-rtdb.firebaseio.com',
  storageBucket: 'weapondetection-442e5.firebasestorage.app',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);

  // ✅ Initialize Notifications + TTS
  await Noti.initialize(flutterLocalNotificationsPlugin);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Weapon Detection",
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.redAccent,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.redAccent,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final DatabaseReference _alertsRef = FirebaseDatabase.instance.ref("alerts");
  final DatabaseReference _notiRef =
      FirebaseDatabase.instance.ref("notifications");

  int _unreadCount = 0;
  bool _initialized = false;
  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();

    // 🔹 Notifications count listener
    _notiRef.onValue.listen((event) {
      if (event.snapshot.value != null) {
        Map data = event.snapshot.value as Map;
        int count = 0;
        data.forEach((key, value) {
          if (value["read"] == false) count++;
        });
        setState(() => _unreadCount = count);
      } else {
        setState(() => _unreadCount = 0);
      }
    });

    // 🔹 Skip old data first time
    _alertsRef.once().then((_) {
      _initialized = true;
    });

    // ✅ Only trigger on NEW alerts (not every time app opens)
    _alertsRef.onChildAdded.listen((event) {
      if (!_initialized) return;

      if (event.snapshot.value != null) {
        Map value = event.snapshot.value as Map;

        String message = value["message"]?.toString() ?? "Weapon detected!";
        String location = value["location"]?.toString() ?? "Unknown Location";

        // Local Notification
        Noti.showBigTextNotification(
          title: "🚨 Weapon Detected",
          body: "$message at $location",
          fln: flutterLocalNotificationsPlugin,
        );

        // Voice alert (TTS) ✅ only once per alert
        flutterTts.speak("Weapon detected at $location");
      }
    });
  }

  /// Alerts List (UI Updated)
  Widget _buildAlertsList(DatabaseReference ref) {
    return StreamBuilder(
      stream: ref.onValue,
      builder: (context, snapshot) {
        if (snapshot.hasData &&
            !snapshot.hasError &&
            snapshot.data?.snapshot.value != null) {
          Map data = snapshot.data!.snapshot.value as Map;
          List items = [];

          data.forEach((key, value) {
            items.add({
              "key": key,
              "location": value["location"]?.toString() ?? "Unknown Location",
              "message": value["message"]?.toString() ?? "No Message",
              "timestamp": value["timestamp"]?.toString() ?? "",
              "read": value["read"] ?? false,
              "image": value["image"] ?? "",
            });
          });

          // Latest first
          items.sort((a, b) => b["timestamp"].compareTo(a["timestamp"]));

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              var item = items[index];

              Uint8List? imgBytes;
              if (item["image"] != null && item["image"] != "") {
                try {
                  imgBytes = base64Decode(item["image"]);
                } catch (_) {}
              }

              return Card(
                elevation: 4,
                shadowColor: Colors.red.withOpacity(0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  leading: imgBytes != null
                      ? GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenAlert(
                                  imgBytes: imgBytes!,
                                  message: item["message"],
                                  location: item["location"],
                                  timestamp: item["timestamp"],
                                ),
                              ),
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              imgBytes,
                              width: 55,
                              height: 55,
                              fit: BoxFit.cover,
                            ),
                          ),
                        )
                      : CircleAvatar(
                          backgroundColor: Colors.redAccent.shade100,
                          child: const Icon(Icons.warning,
                              color: Colors.white, size: 28),
                        ),
                  title: Text(
                    item["message"],
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text("📍 ${item["location"]}",
                          style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 4),
                      Text("🕒 ${item["timestamp"]}",
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                  trailing: Icon(
                    item["read"] == false
                        ? Icons.mark_email_unread
                        : Icons.done_all,
                    color:
                        item["read"] == false ? Colors.red : Colors.green,
                  ),
                  onTap: () {
                    ref.child(item["key"]).update({"read": true});
                  },
                ),
              );
            },
          );
        }
        return const Center(
            child: Text("No alerts found...",
                style: TextStyle(fontSize: 16)));
      },
    );
  }

  /// Notifications Page (UI Updated)
  Widget _buildNotificationsPage(DatabaseReference ref) {
    return Scaffold(
      appBar: AppBar(title: const Text("Notifications")),
      body: StreamBuilder(
        stream: ref.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasData &&
              !snapshot.hasError &&
              snapshot.data?.snapshot.value != null) {
            Map data = snapshot.data!.snapshot.value as Map;
            List items = [];

            data.forEach((key, value) {
              items.add({
                "key": key,
                "title": value["title"]?.toString() ?? "No Title",
                "body": value["body"]?.toString() ?? "No Body",
                "timestamp": value["timestamp"]?.toString() ?? "",
                "read": value["read"] ?? false,
              });
            });

            items.sort((a, b) => b["timestamp"].compareTo(a["timestamp"]));

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (context, index) {
                var item = items[index];
                return Card(
                  elevation: 3,
                  shadowColor: Colors.blue.withOpacity(0.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.shade400,
                      child: const Icon(Icons.notifications,
                          color: Colors.white),
                    ),
                    title: Text(
                      item["title"],
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(item["body"],
                            style: const TextStyle(fontSize: 14)),
                        const SizedBox(height: 4),
                        Text("🕒 ${item["timestamp"]}",
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600)),
                      ],
                    ),
                    trailing: Icon(
                      item["read"] == false
                          ? Icons.mark_email_unread
                          : Icons.done_all,
                      color: item["read"] == false
                          ? Colors.red
                          : Colors.green,
                    ),
                    onTap: () {
                      ref.child(item["key"]).update({"read": true});
                    },
                  ),
                );
              },
            );
          }
          return const Center(
              child: Text("No notifications found...",
                  style: TextStyle(fontSize: 16)));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Weapon Detection Alerts"),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _buildNotificationsPage(_notiRef),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications),
              ),
              if (_unreadCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      _unreadCount.toString(),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: _buildAlertsList(_alertsRef),
    );
  }
}

class FullScreenAlert extends StatelessWidget {
  final Uint8List imgBytes;
  final String message;
  final String location;
  final String timestamp;

  const FullScreenAlert({
    super.key,
    required this.imgBytes,
    required this.message,
    required this.location,
    required this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(
                child: Image.memory(imgBytes, fit: BoxFit.contain),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text("📍 $location",
                    style: const TextStyle(color: Colors.white, fontSize: 14)),
                const SizedBox(height: 4),
                Text("🕒 $timestamp",
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          )
        ],
      ),
    );
  }
}
