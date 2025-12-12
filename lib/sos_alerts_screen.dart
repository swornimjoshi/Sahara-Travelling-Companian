import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

class SOSAlertsScreen extends StatefulWidget {
  final String token;
  final String userRole;

  const SOSAlertsScreen({
    super.key, 
    required this.token,
    required this.userRole,
  });

  @override
  State<SOSAlertsScreen> createState() => _SOSAlertsScreenState();
}

class _SOSAlertsScreenState extends State<SOSAlertsScreen> {
  List<dynamic> _sosAlerts = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _fetchSOSAlerts();
    _startAutoRefresh();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _fetchSOSAlerts();
    });
  }

  Future<void> _fetchSOSAlerts() async {
    // Double check role on the client side before making the API call
    if (widget.userRole != 'admin') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You do not have permission to view SOS alerts')),
        );
      }
      return;
    }

    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/sos'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        setState(() {
          _sosAlerts = jsonDecode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Check if user is admin
    if (widget.userRole != 'admin') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Access Denied'),
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text(
                'Unauthorized Access',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Only administrators can view SOS alerts.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('SOS Emergency Alerts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchSOSAlerts,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sosAlerts.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, size: 80, color: Colors.green),
                      SizedBox(height: 20),
                      Text('No active SOS alerts', style: TextStyle(fontSize: 18)),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _sosAlerts.length,
                  itemBuilder: (context, index) {
                    final alert = _sosAlerts[index];
                    return Card(
                      margin: const EdgeInsets.all(8),
                      color: Colors.red[50],
                      child: ListTile(
                        leading: const Icon(Icons.warning, color: Colors.red, size: 40),
                        title: Text(
                          alert['user']['username'],
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Emergency Alert\n${_formatTime(alert['createdAt'])}',
                        ),
                        trailing: ElevatedButton.icon(
                          icon: const Icon(Icons.map),
                          label: const Text('View Map'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SOSMapScreen(alert: alert),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  String _formatTime(String timestamp) {
    final dateTime = DateTime.parse(timestamp);
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
    if (difference.inHours < 24) return '${difference.inHours} hours ago';
    return '${difference.inDays} days ago';
  }
}

class SOSMapScreen extends StatelessWidget {
  final Map<String, dynamic> alert;

  const SOSMapScreen({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    final location = alert['location'];
    final lat = location['lat'].toDouble();
    final lng = location['lng'].toDouble();
    final alertPoint = LatLng(lat, lng);

    return Scaffold(
      appBar: AppBar(
        title: Text('SOS - ${alert['user']['username']}'),
        backgroundColor: Colors.red,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.red[100],
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.warning, color: Colors.red, size: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert['user']['username'],
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      Text('Email: ${alert['user']['email']}'),
                      Text('Status: ${alert['status'].toUpperCase()}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: alertPoint,
                initialZoom: 15.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.sahara.app',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: alertPoint,
                      width: 80,
                      height: 80,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('SOS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red)),
                          ),
                          const Icon(Icons.person_pin_circle, color: Colors.red, size: 50),
                        ],
                      ),
                    ),
                  ],
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: alertPoint,
                      radius: 100,
                      color: Colors.red.withOpacity(0.3),
                      borderColor: Colors.red,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
