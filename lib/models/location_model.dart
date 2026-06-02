class LocationData {
  final double latitude;
  final double longitude;
  final double accuracy;
  final String? address;
  final String? country;
  final String? region;
  final String? city;
  final String? quarter;
  final String? street;
  final DateTime timestamp;

  LocationData({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.address,
    this.country,
    this.region,
    this.city,
    this.quarter,
    this.street,
    required this.timestamp,
  });

  factory LocationData.fromJson(Map<String, dynamic> json) {
    return LocationData(
      latitude: json['latitude'] as double,
      longitude: json['longitude'] as double,
      accuracy: json['accuracy'] as double,
      address: json['address'] as String?,
      country: json['country'] as String?,
      region: json['region'] as String?,
      city: json['city'] as String?,
      quarter: json['quarter'] as String?,
      street: json['street'] as String?,
      timestamp: json['timestamp'] is String
          ? DateTime.parse(json['timestamp'] as String)
          : json['timestamp'] as DateTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'address': address,
      'country': country,
      'region': region,
      'city': city,
      'quarter': quarter,
      'street': street,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
