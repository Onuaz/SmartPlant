# SmartPlant Flutter App

This is the Flutter/Dart frontend for SmartPlant, including login, plant
management, settings, history, and synchronization with the Flask backend.

To regenerate standard Flutter web/Android platform scaffolding, run:

```bash
flutter create --project-name smartplant .
flutter pub get
flutter run -d chrome --dart-define=SMARTPLANT_API_URL=http://192.168.1.172:5000
```

Replace the IP with your Pi's current address and start Flask first.
Sensor readings and pump actions are simulated in this demo.
