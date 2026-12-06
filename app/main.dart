import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

final db = FirebaseFirestore.instance;
String get uid => FirebaseAuth.instance.currentUser!.uid;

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
    theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
    home: const RoleScreen(),
  ));
}

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Quetta Ride')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FilledButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const PassengerScreen())),
              child: const Text('Main Passenger hoon'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DriverScreen())),
              child: const Text('Main Driver hoon'),
            ),
          ]),
        ),
      );
}

class PassengerScreen extends StatefulWidget {
  const PassengerScreen({super.key});
  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends State<PassengerScreen> {
  final pickup = TextEditingController();
  final drop = TextEditingController();
  final offer = TextEditingController();

  Future<void> requestRide() async {
    final price = int.tryParse(offer.text);
    if (pickup.text.isEmpty || drop.text.isEmpty || price == null) return;
    await db.collection('rides').add({
      'passengerId': uid,
      'pickup': pickup.text.trim(),
      'drop': drop.text.trim(),
      'offer': price,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
    pickup.clear();
    drop.clear();
    offer.clear();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Passenger')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: pickup, decoration: const InputDecoration(labelText: 'Kahan se (pickup)')),
          TextField(controller: drop, decoration: const InputDecoration(labelText: 'Kahan tak (drop)')),
          TextField(
              controller: offer,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Aapka kiraya (Rs)')),
          const SizedBox(height: 12),
          FilledButton(onPressed: requestRide, child: const Text('Ride mangwayein')),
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
          Text('${r['pickup']} → ${r['drop']}'),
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
                    title: Text('${r['pickup']} → ${r['drop']}'),
                    subtitle: Text('Offer: Rs ${r['offer']}'),
                    trailing: Wrap(spacing: 4, children: [
                      FilledButton(
                          onPressed: () => bid(d.reference, r['offer'] as int),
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
