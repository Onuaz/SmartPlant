SMARTPLANT: RASPBERRY PI 3 BACKEND
=================================
Includes:
  app.py                 Flask + SQLite API, optional ADS1115 / GPIO pump support
  static/index.html      Simple browser dashboard
  requirements.txt       Python dependencies
  tests/test_api.py      Self-test using Flask's built-in test client

The backend starts with SIMULATED moisture and SIMULATED watering.
This is intentional: ADS1115 header pins are not soldered, pump voltage,
relay trigger polarity and separate power supply are not yet verified.
NO GPIO pin is activated in demo mode.

INSTALL ON PI (Mac Terminal, NOT inside your existing SSH session)
----------------------------------------------------------------
1. Download SmartPlant_RaspberryPi_Backend.zip on your Mac.
2. On your Mac (if it went to Downloads):
     scp ~/Downloads/SmartPlant_RaspberryPi_Backend.zip superuser@192.168.1.172:~/smartplant/
3. SSH to the Pi:
     ssh superuser@192.168.1.172
4. Extract and run in existing virtualenv:
     cd ~/smartplant
     unzip -o SmartPlant_RaspberryPi_Backend.zip
     source .venv/bin/activate
     read -rsp 'Choose SmartPlant password: ' SMARTPLANT_PASSWORD; echo
     export SMARTPLANT_PASSWORD
     python app.py
5. In a browser on the same Wi-Fi: http://192.168.1.172:5000
   Username: admin. Password: the one you just chose.
   Browser shows Purple Celosia (simulated moisture and pump); you can
   change moisture, activate demo watering, enable auto, and view history.
6. Or browse http://192.168.1.172:5000/api/health without signing in.

Stop with Ctrl+C. After reconnect/reboot, repeat activation, password
export, and python app.py. Database persists in ~/smartplant/smartplant.db.
If the Pi gets a different address, run hostname -I to find it.

SELF TEST
---------
In a NEW SSH session when app.py is not using the environment password:
     cd ~/smartplant && source .venv/bin/activate
     SMARTPLANT_PASSWORD=test-only-secret python -m unittest discover -s tests -v
The tests create an isolated temporary SQLite file, not your real DB.

API (JSON)
----------
GET  /api/health                  Public server status
POST /api/login                   {"username":"admin","password":"YOUR_PASSWORD"}
                                  Returns access_token.
Every other /api endpoint requires Authorization: Bearer YOUR_TOKEN
GET  /api/plants                  All saved plants
POST /api/plants                  {"name":"Plant 2","threshold":35}
PATCH /api/plants/celosia         {"auto_enabled":true,"threshold":35}
GET  /api/moisture                Default Purple Celosia
GET  /api/moisture?plant_id=...   Selected plant
POST /api/simulate                {"moisture":20,"plant_id":"celosia"}
POST /api/water                   {"plant_id":"celosia","duration_seconds":1}
POST /api/automation/check        Run the automatic-water check immediately
GET  /api/history                 Watering history, newest first
GET  /api/readings                Recorded moisture readings
GET  /api/activity                Basic security and change log
DELETE /api/plants/PLANT_ID       Remove a virtual plant (not Celosia)

The Flutter app's early ApiService used /api/moisture, /api/water,
/api/history, and /api/simulate. These routes have been retained, but the
app must be updated to send a Bearer token and use the Pi's IP, rather than
10.0.2.2 (Android emulator-only). The most recent Flutter UI stores its
own demo plant data; it does NOT automatically sync with this API yet.

SECURITY AND HARDWARE SAFETY
---------------------------
- Keep on trusted local Wi-Fi. This prototype serves HTTP, not HTTPS;
  credentials and tokens are not encrypted on the network. Do not port
  forward or expose to the internet. Use a test-only password.
- No hardcoded password: SMARTPLANT_PASSWORD is required on startup.
- Existing physical plant is celosia. Other plants can be tracked but are
  virtual until extra per-plant hardware is added.
- SMARTPLANT_SENSOR_ENABLED=0 and SMARTPLANT_PUMP_ENABLED=0 by default.
- Pump activation is capped at 3 seconds per request; real activation has
  a cooldown and daily limit. Auto REAL watering is forbidden without a
  connected, calibrated sensor; auto DEMO watering is permitted.
- Never connect a water pump directly to Pi GPIO. Confirm pump voltage,
  correct separate supply, common grounds where appropriate, relay signal
  compatibility and relay polarity before enabling physical pump control.
- ADS1115 must be properly connected (reliable soldered header or an
  existing factory header). Do not enable live readings with loose pins.
- Live sensor setup requires separately measured dry and wet calibration
  voltages as SMARTPLANT_SENSOR_DRY_V/SMARTPLANT_SENSOR_WET_V.
- When wiring is verified, physical mode can be enabled with environment
  variables. Do NOT set these flags until hardware is tested safely.
