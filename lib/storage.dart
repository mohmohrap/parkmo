import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class Storage {
  static const _kPeople = 'people';
  static const _kVehicles = 'vehicles';
  static const _kParked = 'parked';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Person>> getPeople() async {
    final p = await _prefs;
    return decodeList(p.getString(_kPeople), Person.fromMap);
  }

  Future<List<Vehicle>> getVehicles() async {
    final p = await _prefs;
    return decodeList(p.getString(_kVehicles), Vehicle.fromMap);
  }

  Future<List<ParkedEntry>> getParked() async {
    final p = await _prefs;
    return decodeList(p.getString(_kParked), ParkedEntry.fromMap);
  }

  Future<void> savePeople(List<Person> list) async {
    final p = await _prefs;
    await p.setString(_kPeople, encodeList(list, (x) => x.toMap()));
  }

  Future<void> saveVehicles(List<Vehicle> list) async {
    final p = await _prefs;
    await p.setString(_kVehicles, encodeList(list, (x) => x.toMap()));
  }

  Future<void> saveParked(List<ParkedEntry> list) async {
    final p = await _prefs;
    await p.setString(_kParked, encodeList(list, (x) => x.toMap()));
  }
}