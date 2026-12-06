import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

final db = FirebaseFirestore.instance;
String get uid => FirebaseAuth.instance.currentUser!.uid;
const lime = Color(0xFFC1F11D);
const quetta = LatLng(30.1798, 66.9750);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyCIogHVgzyW-AYtQtMMMhAuW8FWY5Z6xNI',
      appId: '1:522090410109:android:8abb7ec0b426bff74dc114',
      messagingSenderId: '522090410109',
      projectId: 'quetta-ride-b6e14',
    ),
  );
  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }
  runApp(MaterialApp(
    title: 'Quetta Ride',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(primary: lime, onPrimary: Colors.black),
      scaffoldBackgroundColor: const Color(0xFF16181C),
    ),
    home: const RoleScreen(),
  ));
}

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  void go(BuildContext c, Widget page) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Quetta Ride',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: lime)),
                const SizedBox(height: 8),
                const Text('Apna kiraya khud tay karein', textAlign: TextAlign.center),
                const SizedBox(height: 40),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => go(context, const PassengerScreen()),
                  child: const Text('Safar karna hai (Passenger)'),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => go(context, const DriverScreen()),
                  child: const Text('Gari chalani hai (Driver)'),
                ),
              ],
            ),
          ),
        ),
      );
}

class RideMap extends StatelessWidget {
  final LatLng? pickup, drop;
  final void Function(LatLng)? onTap;
  const RideMap({super.key, this.pickup, this.drop, this.onTap});

  @override
  Widget build(BuildContext context) => FlutterMap(
        options: MapOptions(
          initialCenter: pickup ?? quetta,
          initialZoom: 13,
          onTap: onTap == null ? null : (_, p) => onTap!(p),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.quetta_ride',
          ),
          MarkerLayer(markers: [
            if (pickup != null)
              Marker(
                  point: pickup!,
                  width: 40,
                  height: 40,
                  child: const Icon(Icons.location_on, color: Colors.green, size: 40)),
            if (drop != null)
              Marker(
                  point: drop!,
                  width: 40,
                  height: 40,
                  child: const Icon(Icons.flag, color: Colors.red, size: 36)),
          ]),
        ],
      );
}

class PassengerScreen extends StatefulWidget {
  const PassengerScreen({super.key});
  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends State<PassengerScreen> {
  LatLng? pickup, drop;
  bool pickingPickup = true;
  final offer = TextEditingController();

  double? get km => (pickup != null && drop != null)
      ? Distance(roundResult: false).as(LengthUnit.Kilometer, pickup!, drop!)
      : null;
  int? get suggested => km == null ? null : ((100 + km! * 40) / 10).round() * 10;

  void onTap(LatLng p) => setState(() {
        if (pickingPickup) {
          pickup = p;
          pickingPickup = false;
        } else {
          drop = p;
        }
        if (suggested != null) offer.text = '$suggested';
      });

  Future<void> requestRide() async {
    final price = int.tryParse(offer.text);
    if (pickup == null || drop == null || price == null) return;
    await db.collection('rides').add({
      'passengerId': uid,
      'pickupLat': pickup!.latitude,
      'pickupLng': pickup!.longitude,
      'dropLat': drop!.latitude,
      'dropLng': drop!.longitude,
      'distanceKm': double.parse(km!.toStringAsFixed(1)),
      'offer': price,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
    setState(() {
      pickup = null;
      drop = null;
      pickingPickup = true;
      offer.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Safar')),
        body: Column(children: [
          SizedBox(height: 300, child: RideMap(pickup: pickup, drop: drop, onTap: onTap)),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                ChoiceChip(
                    label: const Text('Pickup'),
                    selected: pickingPickup,
                    onSelected: (_) => setState(() => pickingPickup = true)),
                const SizedBox(width: 8),
                ChoiceChip(
                    label: const Text('Drop'),
                    selected: !pickingPickup,
                    onSelected: (_) => setState(() => pickingPickup = false)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        km == null ? 'Map par ungli se chunein' : '${km!.toStringAsFixed(1)} km',
                        textAlign: TextAlign.end)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: offer,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Aapka kiraya (Rs)',
                  helperText: suggested == null ? null : 'Tajweez: Rs $suggested',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: requestRide,
                child: const Text('Driver dhoondein'),
              ),
              const Divider(height: 32),
              const Text('Meri rides', style: TextStyle(fontWeight: FontWeight.bold)),
              StreamBuilder<QuerySnapshot>(
                stream: db.collection('rides').where('passengerId', isEqualTo: uid).snapshots(),
                builder: (c, snap) {
                  if (!snap.hasData) return const LinearProgressIndicator();
                  return Column(
                      children: snap.data!.docs.map((d) => RideCard(ride: d)).toList());
                },
              ),
            ]),
          ),
        ]),
      );
}

class RideCard extends StatelessWidget {
  final QueryDocumentSnapshot ride;
  const RideCard({super.key, required this.ride});

  @override
  Widget build(BuildContext context) {
    final r = ride.data() as Map<String, dynamic>;
    final open = r['status'] == 'open';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Safar: ${r['distanceKm'] ?? '?'} km',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(open
              ? 'Aapka offer: Rs ${r['offer']}'
              : 'Tay shuda kiraya: Rs ${r['finalPrice']} (driver aa raha hai)'),
          if (open)
            StreamBuilder<QuerySnapshot>(
              stream: ride.reference.collection('bids').snapshots(),
              builder: (c, snap) {
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Text('Drivers ke offers ka intezar...');
                }
                return Column(
                  children: snap.data!.docs.map((b) {
                    final bid = b.data() as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      title: Text('Driver offer: Rs ${bid['price']}'),
                      trailing: FilledButton(
                        onPressed: () => ride.reference.update({
                          'status': 'accepted',
                          'driverId': bid['driverId'],
                          'finalPrice': bid['price'],
                        }),
                        child: const Text('Qabool'),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ]),
      ),
    );
  }
}

class DriverScreen extends StatelessWidget {
  const DriverScreen({super.key});

  Future<void> bid(DocumentReference ride, int price) => ride
      .collection('bids')
      .doc(uid)
      .set({'driverId': uid, 'price': price, 'createdAt': FieldValue.serverTimestamp()});

  Future<void> counter(BuildContext context, DocumentReference ride) async {
    final c = TextEditingController();
    final price = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Apna kiraya batayein'),
        content: TextField(controller: c, keyboardType: TextInputType.number),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, int.tryParse(c.text)),
              child: const Text('Bhejein')),
        ],
      ),
    );
    if (price != null) await bid(ride, price);
  }

  void showMap(BuildContext c, Map<String, dynamic> r) {
    if (r['pickupLat'] == null) return;
    showDialog(
      context: c,
      builder: (_) => Dialog(
        child: SizedBox(
          height: 360,
          child: RideMap(
            pickup: LatLng(r['pickupLat'], r['pickupLng']),
            drop: LatLng(r['dropLat'], r['dropLng']),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Driver')),
        body: StreamBuilder<QuerySnapshot>(
          stream: db.collection('rides').where('status', isEqualTo: 'open').snapshots(),
          builder: (c, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs;
            if (docs.isEmpty) return const Center(child: Text('Abhi koi ride nahi'));
            return ListView(
              children: docs.map((d) {
                final r = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    onTap: () => showMap(context, r),
                    title: Text('Safar: ${r['distanceKm'] ?? '?'} km'),
                    subtitle: Text('Offer: Rs ${r['offer']} (map ke liye dabayein)'),
                    trailing: Wrap(spacing: 4, children: [
                      FilledButton(
                          onPressed: () => bid(d.reference, (r['offer'] as num).toInt()),
                          child: const Text('Manzoor')),
                      OutlinedButton(
                          onPressed: () => counter(context, d.reference),
                          child: const Text('Counter')),
                    ]),
                  ),
                );
              }).toList(),
            );
          },
        ),
      );
}
