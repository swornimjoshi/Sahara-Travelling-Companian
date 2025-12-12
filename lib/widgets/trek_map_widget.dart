import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlong2;

class TrekMapWidget extends StatelessWidget {
  final double startLat;
  final double startLng;
  final double endLat;
  final double endLng;
  final bool fullScreen;

  const TrekMapWidget({
    super.key,
    required this.startLat,
    required this.startLng,
    required this.endLat,
    required this.endLng,
    this.fullScreen = false,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate center point
    final centerLat = (startLat + endLat) / 2;
    final centerLng = (startLng + endLng) / 2;
    final center = latlong2.LatLng(centerLat, centerLng);
    
    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: 12.0,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.sahara.app',
        ),
      ],
    );
  }
}
