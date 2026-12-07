# SmartPlant — Raspberry Pi IoT Plant Care Prototype

Project II, Security in IoT | Onomeh Umudi | Georgia State University

SmartPlant connects a Flutter frontend to a Flask API running on a Raspberry Pi 3 over local Wi-Fi. SQLite stores plant records and watering history. This version demonstrates logged-in plant management, synchronized **simulated** moisture readings, manual watering requests, and threshold-based automatic watering decisions.

**Honest scope:** The Raspberry Pi is real hardware and hosts the Flask API. The capacitive moisture sensor, ADS1115, relay and pump were not connected or operated successfully at the time of this submission. Sensor values and pump actions are simulated; logged events do not certify that water flowed.

## Repository structure

- `flutter_app/`: Flutter frontend. An included Dart `lib/` snapshot is provided; the upload helper copies your **complete, latest local Flutter project** (including `pubspec.yaml`, assets and platform files) into this folder before publishing.
- `backend/`: Flask API (`app.py`), browser dashboard (`static/`), Python dependencies and tests.
- `.gitignore`: Prevents uploading local databases, login secrets and generated build files.

## Run the backend on the Raspberry Pi

```sh
cd ~/smartplant
source .venv/bin/activate
read -r -s -p 'SmartPlant password: ' SMARTPLANT_PASSWORD; echo
export SMARTPLANT_PASSWORD
python app.py
```

Browser on Raspberry Pi: `http://localhost:5000`.
Browser on same local network: `http://<raspberry-pi-ip>:5000`.
For a fresh setup, install the packages in `backend/requirements.txt` into a Python virtual environment first.

## Run the Flutter frontend on a Mac

```sh
cd 'flutter_app'
flutter pub get
flutter run -d chrome --dart-define=SMARTPLANT_API_URL=http://192.168.1.172:5000
```

If your Pi IP changes, replace `192.168.1.172` with the current address. This is an HTTP local-network demonstration, not an internet deployment; do not forward port 5000 to the public internet. No database, private password, or session token is included in this repository.

## Course artifacts

The digital poster, short demonstration video, and system photograph are separate required submissions. Keep any simulated features clearly identified in presentations and screenshots.
