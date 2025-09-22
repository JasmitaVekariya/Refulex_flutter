import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../models/pump_model.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../services/location_service.dart';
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
  double _searchRadius = 25.0; // km
  bool _showFilters = false;
  bool _showRadiusCircle = true;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      
      // First, check if user has a manually set location (not default 0,0)
      if (user != null && (user.lat != 0.0 || user.lng != 0.0)) {
        print('CustomerMapScreen: Using user\'s manually set location: ${user.lat}, ${user.lng}');
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(user.lat, user.lng);
          });
        }
        await _loadNearbyPumps();
        return;
      }

      // If no manual location, get current GPS location
      print('CustomerMapScreen: No manual location found, getting current GPS location');
      final location = await LocationService.getCurrentLocation();

      if (mounted) {
        setState(() {
          _currentLocation = location ?? LocationService.getDefaultLocation();
        });
      }

      // Update customer location in backend if we got a valid GPS location
      if (location != null) {
        final token = authProvider.token;
        if (token != null) {
          await LocationService.updateUserLocation(token, location.latitude, location.longitude, context: context);
        }
      }

      await _loadNearbyPumps();
    } catch (e) {
      print('Error getting location: $e');
      // Set default location (New York)
      if (mounted) {
        setState(() {
          _currentLocation = LocationService.getDefaultLocation();
        });
      }
      await _loadNearbyPumps();
    }
  }

  Future<void> _useCurrentGPSLocation() async {
    try {
      print('CustomerMapScreen: User requested to use current GPS location');
      final location = await LocationService.getCurrentLocation();
      
      if (location != null) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final token = authProvider.token;
        
        if (mounted) {
          setState(() {
            _currentLocation = location;
          });
        }

        // Update customer location in backend
        if (token != null) {
          await LocationService.updateUserLocation(token, location.latitude, location.longitude, context: context);
        }

        await _loadNearbyPumps();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Location updated to current GPS: ${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}'),
              backgroundColor: AppTheme.successColor,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not get current location. Please check location permissions.'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    } catch (e) {
      print('Error getting current GPS location: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error getting current location'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  Future<void> _openDirections(Pump pump) async {
    if (_currentLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Current location not available'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    try {
      // Create Google Maps URL for directions
      final origin = '${_currentLocation!.latitude},${_currentLocation!.longitude}';
      final destination = '${pump.lat},${pump.lng}';
      final googleMapsUrl = 'https://www.google.com/maps/dir/$origin/$destination';
      
      print('CustomerMapScreen: Opening directions to ${pump.name}');
      print('CustomerMapScreen: From: $origin');
      print('CustomerMapScreen: To: $destination');
      print('CustomerMapScreen: URL: $googleMapsUrl');

      final uri = Uri.parse(googleMapsUrl);
      
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Opening directions to ${pump.name}'),
              backgroundColor: AppTheme.successColor,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not open Google Maps'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    } catch (e) {
      print('Error opening directions: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error opening directions'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  Future<void> _seedTestData() async {
    try {
      final response = await http.post(
        Uri.parse('http://10.174.143.160:5001/api/seed'),
        headers: {
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        print('Test data seeded successfully');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test data created successfully'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        // Reload pumps after seeding
        await _loadNearbyPumps();
      } else {
        print('Failed to seed test data: ${response.statusCode}');
        print('Response body: ${response.body}');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to create test data'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } catch (e) {
      print('Error seeding test data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error creating test data'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
    }
  }

  Future<void> _testApiConnection() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      
      if (token == null) {
        print('No auth token available');
        return;
      }

      // Test the nearby pumps API with a simple call
      final testUrl = 'http://10.174.143.160:5001/api/pumps/nearby?lat=40.7128&lng=-74.0060&radius=10';
      print('Testing API connection: $testUrl');
      
      final response = await http.get(
        Uri.parse(testUrl),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      print('API Test Response Status: ${response.statusCode}');
      print('API Test Response Body: ${response.body}');
      
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('API connection successful'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('API connection failed: ${response.statusCode}'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } catch (e) {
      print('API connection test error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('API connection error: $e'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
    }
  }

  Future<void> _loadNearbyPumps() async {
    if (_currentLocation == null) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      final url = 'http://10.174.143.160:5001/api/pumps/nearby?lat=${_currentLocation!.latitude}&lng=${_currentLocation!.longitude}&radius=$_searchRadius';
      print('Loading pumps from: $url');
      print('Current location: ${_currentLocation!.latitude}, ${_currentLocation!.longitude}');
      print('Search radius: $_searchRadius km');

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('Parsed data: $data');
        
        if (mounted) {
          setState(() {
            _pumps = (data['pumps'] as List)
                .map((pump) => Pump.fromJson(pump))
                .toList();
            _isLoading = false;
          });
          
          // Debug: Print pump information
          print('Found ${_pumps.length} pumps within ${_searchRadius}km radius');
          for (var pump in _pumps) {
            if (_currentLocation != null) {
              final distance = LocationService.calculateDistance(
                _currentLocation!,
                LatLng(pump.lat, pump.lng),
              );
              print('Pump: ${pump.name} - Distance: ${distance.toStringAsFixed(2)}km - Coords: ${pump.lat}, ${pump.lng}');
            }
          }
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
            snippet: '₹${pump.fuelPricePerLitre.toStringAsFixed(2)}/L',
          ),
          onTap: () => _showPumpDetails(pump),
        ),
      );
    }

    return markers;
  }

  Set<Circle> _getCircles() {
    Set<Circle> circles = {};

    if (_currentLocation != null && _showRadiusCircle) {
      circles.add(
        Circle(
          circleId: const CircleId('search_radius'),
          center: _currentLocation!,
          radius: _searchRadius * 1000, // Convert km to meters
          fillColor: AppTheme.primaryColor.withOpacity(0.1),
          strokeColor: AppTheme.primaryColor.withOpacity(0.3),
          strokeWidth: 2,
        ),
      );
    }

    return circles;
  }

  void _showPumpDetails(Pump pump) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) => SingleChildScrollView(
            controller: scrollController,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.local_gas_station,
                          color: AppTheme.primaryColor,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pump.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Owner: ${pump.ownerName}',
                              style: const TextStyle(
                                fontSize: 16,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (_currentLocation != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on,
                                    size: 16,
                                    color: AppTheme.infoColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${LocationService.calculateDistance(_currentLocation!, LatLng(pump.lat, pump.lng)).toStringAsFixed(1)} km away',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppTheme.infoColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  // Price card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppTheme.successColor.withOpacity(0.1),
                          AppTheme.successColor.withOpacity(0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.successColor.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.successColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.attach_money,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Fuel Price',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '₹${pump.fuelPricePerLitre.toStringAsFixed(2)} per litre',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                                color: AppTheme.successColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Distance info
                  if (_currentLocation != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.lightGray,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: AppTheme.primaryColor,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Distance: ',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          Text(
                            '${_calculateDistance(_currentLocation!, LatLng(pump.lat, pump.lng)).toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  
                  // Action buttons
                  Column(
                    children: [
                      // First row: Directions and View on Map
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _openDirections(pump);
                              },
                              icon: const Icon(Icons.directions),
                              label: const Text('Directions'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primaryColor,
                                side: const BorderSide(color: AppTheme.primaryColor),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _mapController?.animateCamera(
                                  CameraUpdate.newLatLngZoom(
                                    LatLng(pump.lat, pump.lng),
                                    15,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.location_on),
                              label: const Text('View on Map'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.infoColor,
                                side: const BorderSide(color: AppTheme.infoColor),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Second row: Order Fuel (full width)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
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
                          icon: const Icon(Icons.shopping_cart),
                          label: const Text('Order Fuel'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _calculateDistance(LatLng point1, LatLng point2) {
    return LocationService.calculateDistance(point1, point2);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
              ),
              SizedBox(height: 16),
              Text(
                'Loading map...',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: _currentLocation == null
          ? _buildLocationErrorWidget()
          : _buildMapWidget(),
    );
  }

  Widget _buildLocationErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.lightGray,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_off,
              size: 64,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Unable to get your location',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Please enable location services and try again',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _getCurrentLocation,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapWidget() {
    return Stack(
      children: [
        GoogleMap(
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
              },
              initialCameraPosition: CameraPosition(
                target: _currentLocation!,
            zoom: 12,
              ),
              markers: _getMarkers(),
          circles: _getCircles(),
              myLocationEnabled: true,
          myLocationButtonEnabled: false,
          mapType: MapType.normal,
          zoomControlsEnabled: false,
          compassEnabled: true,
          buildingsEnabled: true,
          trafficEnabled: false,
        ),
        if (_showFilters) _buildFilterPanel(),
        _buildMapControls(),
        _buildStatsCard(),
        _buildFilterToggleButton(),
      ],
    );
  }

  Widget _buildFilterToggleButton() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      right: 16,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: IconButton(
          icon: Icon(
            Icons.tune,
            color: _showFilters ? AppTheme.primaryColor : AppTheme.textSecondary,
          ),
          onPressed: () {
            setState(() {
              _showFilters = !_showFilters;
            });
          },
          tooltip: 'Filter Options',
        ),
      ),
    );
  }

  Widget _buildFilterPanel() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 80,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Search Radius',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _searchRadius,
                    min: 1.0,
                    max: 50.0,
                    divisions: 49,
                    activeColor: AppTheme.primaryColor,
                    onChanged: (value) {
                      setState(() {
                        _searchRadius = value;
                      });
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_searchRadius.toStringAsFixed(0)} km',
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    _showFilters = false;
                  });
                  _loadNearbyPumps();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Apply Filters'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapControls() {
    return Positioned(
      bottom: 120,
      right: 16,
      child: Column(
        children: [
          // My location button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: () {
                if (_currentLocation != null) {
                  _mapController?.animateCamera(
                    CameraUpdate.newLatLngZoom(_currentLocation!, 12),
                  );
                }
              },
              icon: const Icon(
                Icons.my_location,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          // Refresh button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
        onPressed: _loadNearbyPumps,
              icon: const Icon(
                Icons.refresh,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          // Use Current GPS Location button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _useCurrentGPSLocation,
              icon: const Icon(
                Icons.gps_fixed,
                color: AppTheme.infoColor,
              ),
              tooltip: 'Use Current GPS Location',
            ),
          ),
          const SizedBox(height: 12),
          
          // Toggle radius circle button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: () {
                setState(() {
                  _showRadiusCircle = !_showRadiusCircle;
                });
              },
              icon: Icon(
                _showRadiusCircle ? Icons.visibility : Icons.visibility_off,
                color: _showRadiusCircle ? AppTheme.primaryColor : AppTheme.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          // Seed test data button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _seedTestData,
              icon: const Icon(
                Icons.add_location,
                color: AppTheme.successColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          // Test API button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _testApiConnection,
              icon: const Icon(
                Icons.wifi,
                color: AppTheme.infoColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.local_gas_station,
                color: AppTheme.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_pumps.length} stations found',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'Within ${_searchRadius.toStringAsFixed(0)} km radius',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Location status indicator
                  Consumer<AuthProvider>(
                    builder: (context, authProvider, child) {
                      final user = authProvider.user;
                      final isManualLocation = user != null && (user.lat != 0.0 || user.lng != 0.0);
                      return Row(
                        children: [
                          Icon(
                            isManualLocation ? Icons.edit_location : Icons.gps_fixed,
                            size: 12,
                            color: isManualLocation ? AppTheme.warningColor : AppTheme.infoColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isManualLocation ? 'Manual location' : 'GPS location',
                            style: TextStyle(
                              fontSize: 10,
                              color: isManualLocation ? AppTheme.warningColor : AppTheme.infoColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  if (_pumps.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Furthest: ${_pumps.map((p) => LocationService.calculateDistance(_currentLocation!, LatLng(p.lat, p.lng))).reduce((a, b) => a > b ? a : b).toStringAsFixed(1)} km',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_pumps.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.successColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'From ₹${_pumps.map((p) => p.fuelPricePerLitre).reduce((a, b) => a < b ? a : b).toStringAsFixed(2)}/L',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.successColor,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
