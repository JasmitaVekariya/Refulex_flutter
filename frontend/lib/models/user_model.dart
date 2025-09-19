class User {
  final String id;
  final String name;
  final String email;
  final String role;
  final double lat;
  final double lng;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.lat,
    required this.lng,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'customer',
      lat: (json['lat'] ?? 0.0).toDouble(),
      lng: (json['lng'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'lat': lat,
      'lng': lng,
    };
  }
}
