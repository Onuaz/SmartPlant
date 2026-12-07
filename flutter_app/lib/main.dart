import 'package:flutter/material.dart';
import 'models/plant.dart';
import 'services/api_service.dart';
import 'services/store.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/plants_screen.dart';
import 'screens/history_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/plant_editor.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartPlantApp());
}

class SmartPlantApp extends StatefulWidget {
  const SmartPlantApp({super.key});

  @override
  State<SmartPlantApp> createState() => _SmartPlantAppState();
}

class _SmartPlantAppState extends State<SmartPlantApp> {
  final store = PlantStore();
  bool loggedIn = false;

  @override
  void initState() {
    super.initState();
    store.addListener(refresh);
    store.load();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> signIn(String username, String password) async {
    await ApiService.login(username, password);
    if (mounted) setState(() => loggedIn = true);
  }

  void signOut() {
    ApiService.logout();
    setState(() => loggedIn = false);
  }

  @override
  void dispose() {
    store.removeListener(refresh);
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SmartPlant',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: store.appearance == 'dark'
            ? ThemeMode.dark
            : store.appearance == 'light'
                ? ThemeMode.light
                : ThemeMode.system,
        home: !store.ready
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : !loggedIn
                ? LoginScreen(onLogin: signIn)
                : SmartPlantHome(store: store, onLogout: signOut),
      );
}

class SmartPlantHome extends StatefulWidget {
  final PlantStore store;
  final VoidCallback onLogout;

  const SmartPlantHome({
    super.key,
    required this.store,
    required this.onLogout,
  });

  @override
  State<SmartPlantHome> createState() => _SmartPlantHomeState();
}

class _SmartPlantHomeState extends State<SmartPlantHome> {
  int tab = 0;
  bool watering = false;
  bool syncing = false;
  bool sensorEnabled = false;
  bool pumpEnabled = false;
  String? backendError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => refreshBackend());
  }

  Future<void> refreshBackend() async {
    if (syncing || !mounted) return;
    setState(() {
      syncing = true;
      backendError = null;
    });

    try {
      final health = await ApiService.getHealth();
      final remote = await ApiService.getPlants();
      final plants = <Plant>[];
      for (final raw in remote) {
        final plant = Plant.fromBackend(raw);
        final reading = await ApiService.getMoisture(plant.id);
        plant.moisture = (reading['moisture'] as num).toInt();
        plant.simulatedMoisture = reading['simulated'] == true;
        plants.add(plant);
      }
      final remoteHistory = await ApiService.getHistory();
      final names = {for (final plant in plants) plant.id: plant.name};
      final events = remoteHistory.map((row) {
        final id = row['plant_id'].toString();
        return WaterEvent(
          id,
          names[id] ?? id,
          row['action'].toString(),
          (row['requested_ml'] as num?)?.toInt() ?? 0,
          DateTime.tryParse(row['timestamp']?.toString() ?? '') ?? DateTime.now(),
          simulated: row['simulated'] == true,
        );
      }).toList();

      if (!mounted) return;
      sensorEnabled = health['sensor_enabled'] == true;
      pumpEnabled = health['pump_enabled'] == true;
      widget.store.replaceFromBackend(plants, events);
    } catch (error) {
      if (mounted) {
        setState(() {
          backendError = '$error'.replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> simulateDrySoil() async {
    if (watering || syncing || widget.store.plants.isEmpty) return;
    final plant = await showDialog<Plant>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Simulate 20% soil moisture for:'),
        children: [
          for (final p in widget.store.plants)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text(p.name),
            ),
        ],
      ),
    );
    if (plant == null || !mounted) return;
    setState(() => watering = true);
    try {
      await ApiService.simulateMoisture(plant.id, 20);
      final automatic = await ApiService.checkAutomation();
      await refreshBackend();
      if (!mounted) return;
      final waterings = (automatic['waterings'] as List?) ?? [];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(waterings.isNotEmpty
            ? '20% simulated; automatic watering recorded'
            : '20% simulated; automatic watering not triggered'),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Simulation failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => watering = false);
    }
  }

  Future<void> editPlant([Plant? plant]) async {
    final result = await Navigator.of(context).push<Plant>(
      MaterialPageRoute(builder: (_) => PlantEditor(plant: plant)),
    );
    if (!mounted || result == null) return;
    try {
      if (plant == null) {
        await ApiService.createPlant({
          'id': result.id,
          'name': result.name,
          'moisture': result.moisture,
          'threshold': result.threshold,
          'water_ml': result.waterMl,
          'interval_days': result.intervalDays,
        });
        if (result.autoEnabled) {
          await ApiService.updatePlant(result.id, {'auto_enabled': true});
        }
      } else {
        await ApiService.updatePlant(result.id, result.toBackendFields());
      }
      await refreshBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(plant == null
            ? 'Plant added to Raspberry Pi: ${result.name}'
            : 'Plant updated on Raspberry Pi: ${result.name}'),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save plant: $error')),
        );
      }
    }
  }

  Future<void> waterPlant(Plant plant) async {
    if (watering || syncing) return;
    setState(() => watering = true);
    try {
      final response = await ApiService.waterPlant(plant.id);
      await refreshBackend();
      if (!mounted) return;
      final demo = response['simulated'] == true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(demo
            ? 'Demo watering recorded on Raspberry Pi (no pump activated)'
            : 'Physical pump watering recorded'),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Watering failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => watering = false);
    }
  }

  Future<void> deletePlant(Plant plant) async {
    if (plant.physical) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('The primary Purple Celosia plant cannot be deleted.'),
      ));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete plant?'),
        content: Text('Remove ${plant.name}? Watering history will be kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ApiService.deletePlant(plant.id);
      await refreshBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${plant.name} removed from Raspberry Pi')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete plant: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.spa_rounded, size: 22),
          SizedBox(width: 9),
          Text('SmartPlant', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text(
              sensorEnabled || pumpEnabled ? 'PI CONNECTED' : 'PI DEMO MODE',
              style: const TextStyle(fontSize: 11),
            )),
          ),
        ],
      ),
      body: IndexedStack(
        index: tab,
        children: [
          DashboardScreen(
            plants: store.plants,
            onWater: waterPlant,
            onEdit: editPlant,
            onRefresh: refreshBackend,
            onSimulate: simulateDrySoil,
            syncing: syncing || watering,
            sensorEnabled: sensorEnabled,
            pumpEnabled: pumpEnabled,
            error: backendError,
          ),
          PlantsScreen(
            plants: store.plants,
            onAdd: () => editPlant(),
            onEdit: editPlant,
            onDelete: deletePlant,
          ),
          HistoryScreen(events: store.events),
          SettingsScreen(store: store, onLogout: widget.onLogout),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) {
          setState(() => tab = index);
          if (index == 0 || index == 1 || index == 2) refreshBackend();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.local_florist_outlined), label: 'Plants'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}
