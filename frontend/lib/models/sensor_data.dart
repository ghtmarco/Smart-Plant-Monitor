class SensorData {
  final String deviceId;
  final int soilMoisture;
  final int lightLevel;
  final double airTemperature;
  final double humidity;
  final double waterTemperature;
  final bool pumpRunning;
  final bool dhtConnected;
  final bool waterTempConnected;
  final bool lightConnected;
  final bool soilConnected;
  final DateTime createdAt;

  SensorData({
    required this.deviceId,
    required this.soilMoisture,
    required this.lightLevel,
    required this.airTemperature,
    required this.humidity,
    required this.waterTemperature,
    required this.pumpRunning,
    required this.dhtConnected,
    required this.waterTempConnected,
    required this.lightConnected,
    required this.soilConnected,
    required this.createdAt,
  });

  factory SensorData.fromJson(Map<String, dynamic> json) {
    return SensorData(
      deviceId: json['device_id'] ?? '',
      soilMoisture: json['soil_moisture'] ?? 0,
      lightLevel: json['light_level'] ?? 0,
      airTemperature: (json['air_temperature'] ?? 0.0).toDouble(),
      humidity: (json['humidity'] ?? 0.0).toDouble(),
      waterTemperature: (json['water_temperature'] ?? 0.0).toDouble(),
      pumpRunning: json['pump_running'] ?? false,
      dhtConnected: json['dht_connected'] ?? false,
      waterTempConnected: json['water_temp_connected'] ?? false,
      lightConnected: json['light_connected'] ?? false,
      soilConnected: json['soil_connected'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  bool get allSensorsOK =>
      dhtConnected && waterTempConnected && lightConnected && soilConnected;
}