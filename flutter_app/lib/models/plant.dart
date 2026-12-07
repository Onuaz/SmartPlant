class Plant {
  final String id;
  String name;
  int moisture, threshold, waterMl, intervalDays;
  DateTime? lastWatered;
  bool autoEnabled;
  bool physical;
  bool simulatedMoisture;

  Plant({
    required this.id,
    required this.name,
    this.moisture = 65,
    this.threshold = 35,
    this.waterMl = 30,
    this.intervalDays = 3,
    this.lastWatered,
    this.autoEnabled = false,
    this.physical = false,
    this.simulatedMoisture = true,
  });

  bool get isDry => moisture < threshold;
  bool get due => lastWatered == null ||
      DateTime.now().difference(lastWatered!).inHours >= intervalDays * 24;

  /// Keys returned by the Flask /api/plants endpoint are snake_case.
  factory Plant.fromBackend(Map<String, dynamic> data) => Plant(
    id: data['id'].toString(),
    name: data['name'].toString(),
    moisture: (data['moisture'] as num?)?.toInt() ?? 50,
    threshold: (data['threshold'] as num?)?.toInt() ?? 35,
    waterMl: (data['water_ml'] as num?)?.toInt() ?? 30,
    intervalDays: (data['interval_days'] as num?)?.toInt() ?? 3,
    lastWatered: data['last_watered'] == null
        ? null
        : DateTime.tryParse(data['last_watered'].toString()),
    autoEnabled: data['auto_enabled'] == true,
    physical: data['physical'] == true,
  );

  Map<String, dynamic> toBackendFields() => {
    'name': name,
    'threshold': threshold,
    'water_ml': waterMl,
    'interval_days': intervalDays,
    'auto_enabled': autoEnabled,
  };

  /// Preserve existing local cache compatibility; Flask remains authoritative.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'moisture': moisture,
    'threshold': threshold,
    'waterMl': waterMl,
    'intervalDays': intervalDays,
    'lastWatered': lastWatered?.toIso8601String(),
    'autoEnabled': autoEnabled,
    'physical': physical,
  };

  factory Plant.fromJson(Map<String, dynamic> data) => Plant(
    id: data['id'].toString(),
    name: data['name'].toString(),
    moisture: (data['moisture'] as num?)?.toInt() ?? 65,
    threshold: (data['threshold'] as num?)?.toInt() ?? 35,
    waterMl: (data['waterMl'] as num?)?.toInt() ?? 30,
    intervalDays: (data['intervalDays'] as num?)?.toInt() ?? 3,
    lastWatered: data['lastWatered'] == null
        ? null
        : DateTime.tryParse(data['lastWatered'].toString()),
    autoEnabled: data['autoEnabled'] == true,
    physical: data['physical'] == true,
  );
}

class WaterEvent {
  final String plantId, plantName, source;
  final int amountMl;
  final DateTime when;
  final bool simulated;

  WaterEvent(
    this.plantId,
    this.plantName,
    this.source,
    this.amountMl,
    this.when, {
    this.simulated = true,
  });

  Map<String, dynamic> toJson() => {
    'plantId': plantId,
    'plantName': plantName,
    'source': source,
    'amountMl': amountMl,
    'when': when.toIso8601String(),
    'simulated': simulated,
  };

  factory WaterEvent.fromJson(Map<String, dynamic> data) => WaterEvent(
    data['plantId'].toString(),
    data['plantName'].toString(),
    data['source'].toString(),
    (data['amountMl'] as num?)?.toInt() ?? 0,
    DateTime.parse(data['when'].toString()),
    simulated: data['simulated'] != false,
  );
}
