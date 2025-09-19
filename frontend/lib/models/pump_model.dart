class Pump {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final double fuelPricePerLitre;
  final String ownerName;

  Pump({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.fuelPricePerLitre,
    required this.ownerName,
  });

  factory Pump.fromJson(Map<String, dynamic> json) {
    return Pump(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      lat: (json['location']?['coordinates']?[1] ?? 0.0).toDouble(),
      lng: (json['location']?['coordinates']?[0] ?? 0.0).toDouble(),
      fuelPricePerLitre: (json['fuelPricePerLitre'] ?? 0.0).toDouble(),
      ownerName: json['owner']?['name'] ?? '',
    );
  }
}
