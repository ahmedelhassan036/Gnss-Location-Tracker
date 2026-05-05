import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GNSS & Location Tracker',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const TrackerScreen(),
    );
  }
}

class TrackerScreen extends StatefulWidget {
  const TrackerScreen({Key? key}) : super(key: key);

  @override
  _TrackerScreenState createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  String _locationMessage = "لم يتم تحديد الموقع بعد";
  bool _isLoading = false;

  static const EventChannel _gnssChannel = EventChannel('gnss_channel');
  List<Map<String, dynamic>> _satellites = [];
  StreamSubscription? _gnssSubscription;

  @override
  void initState() {
    super.initState();
    // بنطلب الصلاحية الأول قبل ما نشغل قناة الأقمار الصناعية
    _checkPermissionsAndStartGnss();
  }

  Future<void> _checkPermissionsAndStartGnss() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    // لو وافق على الصلاحية، نبدأ نسمع للأقمار الصناعية
    if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
      _initGnssTracking();
    }
  }

  void _initGnssTracking() {
    _gnssSubscription = _gnssChannel.receiveBroadcastStream().listen((dynamic event) {
      setState(() {
        _satellites = List<Map<String, dynamic>>.from(
            event.map((item) => Map<String, dynamic>.from(item)));
      });
    }, onError: (dynamic error) {
      print('GNSS Error: $error');
    });
  }

  String _getConstellationName(int type) {
    switch (type) {
      case 1: return "GPS (USA)";
      case 3: return "GLONASS (Russia)";
      case 5: return "BeiDou (China)";
      case 6: return "Galileo (Europe)";
      default: return "Unknown ($type)";
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _locationMessage = "جاري البحث عن الموقع...";
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw 'خدمات الموقع (GPS) مغلقة.';

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) throw 'تم رفض الصلاحية.';
      }

      // لو شغلنا الزرار والأقمار مكنتش شغالة، بنحاول نشغلها تاني هنا احتياطي
      if (_gnssSubscription == null) {
        _initGnssTracking();
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best),
      );

      setState(() {
        _locationMessage =
        "خط العرض: ${position.latitude}\nخط الطول: ${position.longitude}\nالدقة: ${position.accuracy.toStringAsFixed(2)} متر";
      });
    } catch (e) {
      setState(() {
        _locationMessage = "خطأ: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _gnssSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GNSS & Location Tracker')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('بيانات الموقع الحالي:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(8)),
              child: Text(_locationMessage, style: const TextStyle(fontSize: 16), textAlign: TextAlign.center),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : _getCurrentLocation,
              child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('احصل على الموقع الآن'),
            ),
            const Divider(height: 40, thickness: 2),

            Text('الأقمار الصناعية المتصلة - العدد: ${_satellites.length}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Expanded(
              child: _satellites.isEmpty
                  ? const Center(child: Text('جاري البحث... (يرجى الوقوف في مكان مفتوح)', textAlign: TextAlign.center))
                  : ListView.builder(
                itemCount: _satellites.length,
                itemBuilder: (context, index) {
                  final sat = _satellites[index];
                  final double signal = (sat['cn0DbHz'] as num).toDouble();
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.satellite_alt, color: Colors.blue),
                      title: Text('نظام: ${_getConstellationName(sat['constellationType'])}'),
                      subtitle: Text('قوة الإشارة: ${signal.toStringAsFixed(1)} dB'),
                      trailing: Text('ID: ${sat['svid']}'),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}