import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/plant.dart';

class PlantStore extends ChangeNotifier {
  final List<Plant> plants=[];
  final List<WaterEvent> events=[];
  bool notifications=true, lowMoistureAlerts=true, wateringReminders=true;
  String accountName='admin';
  String appearance='system';
  bool ready=false;

  Future<void> load() async {
    final prefs=await SharedPreferences.getInstance();
    try {
      final raw=prefs.getString('plants');
      if(raw==null) {
        plants.add(Plant(id:'celosia',name:'Purple Celosia'));
      } else {
        plants.addAll((jsonDecode(raw) as List).map(
          (e)=>Plant.fromJson(Map<String,dynamic>.from(e))));
      }
      events.addAll((jsonDecode(prefs.getString('events')??'[]') as List).map(
        (e)=>WaterEvent.fromJson(Map<String,dynamic>.from(e))));
    } catch (_) {
      plants.clear();
      plants.add(Plant(id:'celosia',name:'Purple Celosia'));
    }
    notifications=prefs.getBool('notifications')??true;
    lowMoistureAlerts=prefs.getBool('lowMoistureAlerts')??true;
    wateringReminders=prefs.getBool('wateringReminders')??true;
    accountName=prefs.getString('accountName')??'admin';
    appearance=prefs.getString('appearance')??'system';
    ready=true;
    notifyListeners();
  }
  Future<void> save() async {
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString('plants',jsonEncode(plants.map((p)=>p.toJson()).toList()));
    await prefs.setString('events',jsonEncode(events.map((e)=>e.toJson()).toList()));
    await prefs.setBool('notifications',notifications);
    await prefs.setBool('lowMoistureAlerts',lowMoistureAlerts);
    await prefs.setBool('wateringReminders',wateringReminders);
    await prefs.setString('accountName',accountName);
    await prefs.setString('appearance',appearance);
  }
  void changed(){notifyListeners();save();}
  void upsert(Plant plant){
    final i=plants.indexWhere((p)=>p.id==plant.id);
    if(i<0){plants.add(plant);}else{plants[i]=plant;}
    changed();
  }
  void remove(Plant plant){plants.removeWhere((p)=>p.id==plant.id);changed();}
  /// Server data replaces local demo plants and history after a successful login.
  /// App preferences (dark mode, alerts, display name) remain local.
  void replaceFromBackend(List<Plant> serverPlants, List<WaterEvent> history) {
    plants
      ..clear()
      ..addAll(serverPlants);
    events
      ..clear()
      ..addAll(history);
    changed();
  }
}
