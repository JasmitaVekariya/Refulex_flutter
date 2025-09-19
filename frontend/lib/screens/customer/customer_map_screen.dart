import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/pump_model.dart';
import '../../providers/auth_provider.dart';
import 'order_creation_screen.dart';

class CustomerMapScreen extends StatefulWidget {
  const CustomerMapScreen({super.key});

  @override
  State<CustomerMapScreen> createState() => _CustomerMapScreenState();
}

class _CustomerMapScreenState extends State<CustomerMapScreen> {
  GoogleMapController? _mapController;
  LatLng? _currentLocation;
  List<Pump> _pumps = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (mounted) {
        setState(() {
          _currentLocation = LatLng(position.latitude, position.longitude);
        });
      }

      await _loadNearbyPumps();
    } catch (e) {
      print('Error getting location: $e');
      // Set default location (New York)
      if (mounted) {
        setState(() {
          _currentLocation = const LatLng(40.7128, -74.0060);
        });
      }
      await _loadNearbyPumps();
    }
  }

  Future<void> _loadNearbyPumps() async {
    if (_currentLocation == null) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      final response = await http.get(
        Uri.parse(
          'http://10.174.143.160:5001/api/pumps/nearby?lat=${_currentLocation!.latitude}&lng=${_currentLocation!.longitude}&radius=10',
        ),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _pumps = (data['pumps'] as List)
                .map((pump) => Pump.fromJson(pump))
                .toList();
            _isLoading = false;
          });
        }
      } else {
        print('Error loading pumps: ${response.statusCode}');
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error loading pumps: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Set<Marker> _getMarkers() {
    Set<Marker> markers = {};

    if (_currentLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation!,
          infoWindow: const InfoWindow(title: 'Your Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }

    for (Pump pump in _pumps) {
      markers.add(
        Marker(
          markerId: MarkerId(pump.id),
          position: LatLng(pump.lat, pump.lng),
          infoWindow: InfoWindow(
            title: pump.name,
            snippet: '\$${pump.fuelPricePerLitre.toStringAsFixed(2)}/L',
          ),
          onTap: () => _showPumpDetails(pump),
        ),
      );
    }

    return markers;
  }

  void _showPumpDetails(Pump pump) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pump.name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text('Price: \$${pump.fuelPricePerLitre.toStringAsFixed(2)} per litre'),
            Text('Owner: ${pump.ownerName}'),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OrderCreationScreen(pump: pump),
                    ),
                  ).then((result) {
                    // Refresh pumps if an order was created successfully
                    if (result == true) {
                      _loadNearbyPumps();
                    }
                  });
                },
                child: const Text('Order Fuel'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Fuel Stations'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: _currentLocation == null
          ? const Center(
              child: Text('Unable to get your location'),
            )
          : GoogleMap(
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
              },
              initialCameraPosition: CameraPosition(
                target: _currentLocation!,
                zoom: 15,
              ),
              markers: _getMarkers(),
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _loadNearbyPumps,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
