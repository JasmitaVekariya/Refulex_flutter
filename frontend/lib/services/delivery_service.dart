import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DeliveryService {
  // Average delivery speed in km/h (considering traffic, stops, etc.)
  static const double _averageDeliverySpeed = 25.0; // km/h
  
  // Base preparation time in minutes (fuel pumping, loading, etc.)
  static const int _basePreparationTime = 10; // minutes
  
  /// Calculate estimated delivery time based on distance
  /// Returns time in minutes
  static int calculateDeliveryTime(double distanceInKm) {
    // Calculate travel time: distance / speed * 60 (convert hours to minutes)
    final travelTime = (distanceInKm / _averageDeliverySpeed) * 60;
    
    // Add base preparation time
    final totalTime = travelTime + _basePreparationTime;
    
    // Round to nearest 5 minutes for better UX
    return ((totalTime / 5).round() * 5).toInt();
  }
  
  /// Calculate distance between two points and return delivery time
  static int getDeliveryTimeFromCoordinates(LatLng from, LatLng to) {
    final distance = Geolocator.distanceBetween(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );
    
    // Convert meters to kilometers
    final distanceInKm = distance / 1000;
    
    return calculateDeliveryTime(distanceInKm);
  }
  
  /// Format delivery time for display
  static String formatDeliveryTime(int minutes) {
    if (minutes < 60) {
      return '${minutes} mins';
    } else {
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      if (remainingMinutes == 0) {
        return '${hours}h';
      } else {
        return '${hours}h ${remainingMinutes}m';
      }
    }
  }
  
  /// Get delivery time with "ETA:" prefix
  static String getDeliveryETA(int minutes) {
    return 'ETA: ${formatDeliveryTime(minutes)}';
  }
  
  /// Get delivery time with "Delivery in:" prefix
  static String getDeliveryIn(int minutes) {
    return 'Delivery in: ${formatDeliveryTime(minutes)}';
  }
}
