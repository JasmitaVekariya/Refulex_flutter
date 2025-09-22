import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';
import '../providers/auth_provider.dart';

class LocationService {
  static const String _baseUrl = 'http://10.174.143.160:5001/api';
  
  /// Get current location with permission handling
  static Future<LatLng?> getCurrentLocation() async {
    try {
      // Check and request permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      print('Error getting location: $e');
      return null;
    }
  }

  /// Update user location in backend
  static Future<bool> updateUserLocation(String token, double lat, double lng, {BuildContext? context}) async {
    try {
      print('LocationService: Updating location to $lat, $lng');
      
      final response = await http.put(
        Uri.parse('$_baseUrl/users/location'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'lat': lat,
          'lng': lng,
        }),
      );

      print('LocationService: Response status: ${response.statusCode}');
      print('LocationService: Response body: ${response.body}');

      if (response.statusCode == 200) {
        // Update AuthProvider if context is provided
        if (context != null) {
          try {
            final authProvider = Provider.of<AuthProvider>(context, listen: false);
            authProvider.updateUserLocation(lat, lng);
            print('LocationService: AuthProvider updated successfully');
          } catch (e) {
            print('LocationService: Error updating AuthProvider: $e');
          }
        }
        return true;
      } else {
        print('LocationService: Failed to update location: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('LocationService: Error updating location: $e');
      return false;
    }
  }

  /// Calculate distance between two points in kilometers
  static double calculateDistance(LatLng point1, LatLng point2) {
    return Geolocator.distanceBetween(
      point1.latitude,
      point1.longitude,
      point2.latitude,
      point2.longitude,
    ) / 1000; // Convert to km
  }

  /// Get location permission status
  static Future<LocationPermission> getPermissionStatus() async {
    return await Geolocator.checkPermission();
  }

  /// Request location permission
  static Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  /// Check if location services are enabled
  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Open location settings
  static Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  /// Get location stream for real-time updates
  static Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }

  /// Get formatted address from coordinates (requires geocoding package)
  static Future<String?> getAddressFromCoordinates(LatLng coordinates) async {
    try {
      // This would require the geocoding package
      // For now, return coordinates as string
      return '${coordinates.latitude.toStringAsFixed(4)}, ${coordinates.longitude.toStringAsFixed(4)}';
    } catch (e) {
      print('Error getting address: $e');
      return null;
    }
  }

  /// Validate if coordinates are within reasonable bounds
  static bool isValidCoordinates(double lat, double lng) {
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  /// Get default location (fallback)
  static LatLng getDefaultLocation() {
    return const LatLng(40.7128, -74.0060); // New York
  }
}
