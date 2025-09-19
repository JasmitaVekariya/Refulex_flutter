class Order {
  final String id;
  final String pumpId;
  final String pumpName;
  final double litres;
  final double fuelCost;
  final double deliveryDistanceKm;
  final double deliveryCharge;
  final double totalAmount;
  final String status;
  final DateTime createdAt;

  Order({
    required this.id,
    required this.pumpId,
    required this.pumpName,
    required this.litres,
    required this.fuelCost,
    required this.deliveryDistanceKm,
    required this.deliveryCharge,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['_id'] ?? '',
      pumpId: json['pump']?['_id'] ?? '',
      pumpName: json['pump']?['name'] ?? '',
      litres: (json['litres'] ?? 0.0).toDouble(),
      fuelCost: (json['fuelCost'] ?? 0.0).toDouble(),
      deliveryDistanceKm: (json['deliveryDistanceKm'] ?? 0.0).toDouble(),
      deliveryCharge: (json['deliveryCharge'] ?? 0.0).toDouble(),
      totalAmount: (json['totalAmount'] ?? 0.0).toDouble(),
      status: json['status'] ?? 'pending',
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }
}
