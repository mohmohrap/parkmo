import 'dart:convert';

class Person {
  final String id;
  String name;
  String phone;

  Person({required this.id, required this.name, required this.phone});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'phone': phone};

  factory Person.fromMap(Map<String, dynamic> m) =>
      Person(id: m['id'], name: m['name'], phone: m['phone']);
}

class Vehicle {
  final String plate;   // normalised uppercase
  final String personId;

  Vehicle({required this.plate, required this.personId});

  Map<String, dynamic> toMap() => {'plate': plate, 'personId': personId};

  factory Vehicle.fromMap(Map<String, dynamic> m) =>
      Vehicle(plate: m['plate'], personId: m['personId']);
}

class ParkedEntry {
  final String id;
  final String plate;
  final String personId;
  final String date; // YYYY-MM-DD

  ParkedEntry({
    required this.id,
    required this.plate,
    required this.personId,
    required this.date,
  });

  Map<String, dynamic> toMap() =>
      {'id': id, 'plate': plate, 'personId': personId, 'date': date};

  factory ParkedEntry.fromMap(Map<String, dynamic> m) => ParkedEntry(
        id: m['id'],
        plate: m['plate'],
        personId: m['personId'],
        date: m['date'],
      );
}

String todayString() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// convenience JSON helpers
List<T> decodeList<T>(String? raw, T Function(Map<String, dynamic>) fromMap) {
  if (raw == null || raw.isEmpty) return [];
  final list = jsonDecode(raw) as List<dynamic>;
  return list.map((e) => fromMap(e as Map<String, dynamic>)).toList();
}

String encodeList<T>(List<T> items, Map<String, dynamic> Function(T) toMap) =>
    jsonEncode(items.map(toMap).toList());