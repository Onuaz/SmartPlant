"""SmartPlant Raspberry Pi backend. Simulated by default; hardware requires explicit opt-in."""
import json
import os
import secrets
import sqlite3
import threading
import time
from datetime import datetime, timezone, timedelta
from functools import wraps
from pathlib import Path
from hmac import compare_digest

from flask import Flask, jsonify, request, send_from_directory
from flask_cors import CORS
from itsdangerous import URLSafeTimedSerializer, BadSignature, SignatureExpired

ROOT = Path(__file__).resolve().parent
DB_FILE = Path(os.environ.get('SMARTPLANT_DB', str(ROOT / 'smartplant.db')))
USERNAME = os.environ.get('SMARTPLANT_USERNAME', 'admin')
PASSWORD = os.environ.get('SMARTPLANT_PASSWORD', '')
SENSOR_ENABLED = os.environ.get('SMARTPLANT_SENSOR_ENABLED', '0') == '1'
PUMP_ENABLED = os.environ.get('SMARTPLANT_PUMP_ENABLED', '0') == '1'
PUMP_GPIO = int(os.environ.get('SMARTPLANT_PUMP_GPIO', '17'))
RELAY_ACTIVE_HIGH = os.environ.get('SMARTPLANT_RELAY_ACTIVE_HIGH', '0') == '1'
MAX_PUMP_SECONDS = min(3.0, max(0.1, float(os.environ.get('SMARTPLANT_MAX_PUMP_SECONDS', '3'))))
AUTO_POLL_SECONDS = max(10, int(os.environ.get('SMARTPLANT_AUTO_POLL_SECONDS', '15')))
LIVE_COOLDOWN_SECONDS = max(300, int(os.environ.get('SMARTPLANT_LIVE_COOLDOWN_SECONDS', '3600')))
MAX_LIVE_WATERINGS_DAY = 6
PHYSICAL_PLANT_ID = 'celosia'
SENSOR_DRY_V = os.environ.get('SMARTPLANT_SENSOR_DRY_V')
SENSOR_WET_V = os.environ.get('SMARTPLANT_SENSOR_WET_V')
SECRET_KEY = os.environ.get('SMARTPLANT_SECRET_KEY') or secrets.token_urlsafe(32)
serializer = URLSafeTimedSerializer(SECRET_KEY, salt='smartplant-login')
app = Flask(__name__, static_folder='static')
CORS(app, resources={r'/api/*': {'origins': '*'}}, supports_credentials=False)
lock = threading.RLock()
_pump = None
_adc_channel = None


def utcnow():
    return datetime.now(timezone.utc).isoformat(timespec='seconds')


def db():
    connection = sqlite3.connect(str(DB_FILE), timeout=15)
    connection.row_factory = sqlite3.Row
    connection.execute('PRAGMA foreign_keys=ON')
    return connection


def initialize_db():
    DB_FILE.parent.mkdir(parents=True, exist_ok=True)
    with db() as conn:
        conn.executescript('''
            CREATE TABLE IF NOT EXISTS plants (
                id TEXT PRIMARY KEY, name TEXT NOT NULL, moisture INTEGER NOT NULL DEFAULT 50,
                threshold INTEGER NOT NULL DEFAULT 35, water_ml INTEGER NOT NULL DEFAULT 30,
                interval_days INTEGER NOT NULL DEFAULT 3, last_watered TEXT,
                auto_enabled INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE IF NOT EXISTS readings (
                id INTEGER PRIMARY KEY AUTOINCREMENT, plant_id TEXT NOT NULL,
                moisture INTEGER NOT NULL, simulated INTEGER NOT NULL, timestamp TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS watering_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT, plant_id TEXT NOT NULL,
                action TEXT NOT NULL, timestamp TEXT NOT NULL,
                moisture_after INTEGER NOT NULL, simulated INTEGER NOT NULL,
                duration_seconds REAL NOT NULL, requested_ml INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS activity_log (
                id INTEGER PRIMARY KEY AUTOINCREMENT, event TEXT NOT NULL,
                detail TEXT NOT NULL, ip TEXT, timestamp TEXT NOT NULL
            );
        ''')
        conn.execute('''INSERT OR IGNORE INTO plants
            (id, name, moisture, threshold, water_ml, interval_days, auto_enabled)
            VALUES (?, ?, ?, ?, ?, ?, ?)''', (PHYSICAL_PLANT_ID, 'Purple Celosia', 48, 35, 30, 3, 0))


def audit(event, detail):
    ip = request.remote_addr if request else None
    with db() as conn:
        conn.execute('INSERT INTO activity_log (event,detail,ip,timestamp) VALUES (?,?,?,?)',
                     (event, str(detail)[:250], ip, utcnow()))


def error(message, status=400):
    return jsonify({'error': message}), status


def requires_auth(func):
    @wraps(func)
    def wrapped(*args, **kwargs):
        header = request.headers.get('Authorization', '')
        if not header.startswith('Bearer '):
            return error('Login required. Send Authorization: Bearer <token>.', 401)
        try:
            identity = serializer.loads(header[7:], max_age=12 * 60 * 60)
            if identity != USERNAME:
                return error('Invalid login token', 401)
        except (BadSignature, SignatureExpired):
            return error('Expired or invalid login token', 401)
        return func(*args, **kwargs)
    return wrapped


def plant_dict(row):
    return {**dict(row), 'auto_enabled': bool(row['auto_enabled']),
            'physical': row['id'] == PHYSICAL_PLANT_ID}


def find_plant(plant_id):
    with db() as conn:
        row = conn.execute('SELECT * FROM plants WHERE id=?', (plant_id,)).fetchone()
    return plant_dict(row) if row else None


def read_physical_moisture():
    global _adc_channel
    if not (SENSOR_DRY_V and SENSOR_WET_V):
        raise RuntimeError('Sensor needs dry/wet calibration voltages before live readings')
    if _adc_channel is None:
        import board
        import adafruit_ads1x15.ads1115 as ADS
        from adafruit_ads1x15.analog_in import AnalogIn
        adc = ADS.ADS1115(board.I2C())
        adc.gain = 1
        _adc_channel = AnalogIn(adc, ADS.P0)
    voltage = float(_adc_channel.voltage)
    dry, wet = float(SENSOR_DRY_V), float(SENSOR_WET_V)
    if abs(dry - wet) < 0.05:
        raise RuntimeError('Dry and wet calibration must be different')
    percentage = round((voltage - dry) * 100 / (wet - dry))
    return max(0, min(100, percentage)), voltage


def measure(plant_id):
    plant = find_plant(plant_id)
    if plant is None:
        return None
    is_simulated = plant_id != PHYSICAL_PLANT_ID or not SENSOR_ENABLED
    voltage = None
    if not is_simulated:
        moisture, voltage = read_physical_moisture()
        with db() as conn:
            conn.execute('UPDATE plants SET moisture=? WHERE id=?', (moisture, plant_id))
    else:
        moisture = plant['moisture']
    with db() as conn:
        conn.execute('INSERT INTO readings (plant_id,moisture,simulated,timestamp) VALUES (?,?,?,?)',
                     (plant_id, moisture, int(is_simulated), utcnow()))
    return {'plant_id': plant_id, 'plant_name': plant['name'], 'moisture': moisture,
            'threshold': plant['threshold'], 'status': 'dry' if moisture < plant['threshold'] else 'healthy',
            'simulated': is_simulated, 'voltage': voltage, 'timestamp': utcnow()}


def init_pump():
    global _pump
    if _pump is None:
        from gpiozero import DigitalOutputDevice
        _pump = DigitalOutputDevice(PUMP_GPIO, active_high=RELAY_ACTIVE_HIGH,
                                    initial_value=False)
    return _pump


def can_water(plant_id, automatic):
    if plant_id != PHYSICAL_PLANT_ID or not PUMP_ENABLED:
        return None  # Demo mode: virtual watering only.
    with db() as conn:
        rows = conn.execute('''SELECT timestamp FROM watering_history
            WHERE plant_id=? AND simulated=0 ORDER BY id DESC LIMIT 30''', (plant_id,)).fetchall()
    now = datetime.now(timezone.utc)
    today = sum(1 for r in rows if datetime.fromisoformat(r['timestamp']).date() == now.date())
    if today >= MAX_LIVE_WATERINGS_DAY:
        return 'Daily hardware watering limit reached'
    if rows:
        seconds = (now - datetime.fromisoformat(rows[0]['timestamp'])).total_seconds()
        if seconds < LIVE_COOLDOWN_SECONDS:
            return f'Pump cooldown active; retry after {int(LIVE_COOLDOWN_SECONDS - seconds) + 1} seconds'
    return None


def water_once(plant_id, automatic=False, duration=1.0):
    with lock:
        plant = find_plant(plant_id)
        if plant is None:
            raise ValueError('Plant not found')
        block = can_water(plant_id, automatic)
        if block:
            raise RuntimeError(block)
        if duration <= 0 or duration > MAX_PUMP_SECONDS:
            raise ValueError(f'duration_seconds must be greater than 0 and at most {MAX_PUMP_SECONDS}')
        simulated = not (PUMP_ENABLED and plant_id == PHYSICAL_PLANT_ID)
        if not simulated:
            pump = init_pump()
            pump.on()
            try:
                time.sleep(duration)
            finally:
                pump.off()
        # Simulated mode models a moisture increase. Real mode does NOT invent new sensor readings.
        new_moisture = min(100, plant['moisture'] + 20) if simulated else plant['moisture']
        now = utcnow()
        with db() as conn:
            conn.execute('UPDATE plants SET moisture=?,last_watered=? WHERE id=?',
                         (new_moisture, now, plant_id))
            conn.execute('''INSERT INTO watering_history
                (plant_id,action,timestamp,moisture_after,simulated,duration_seconds,requested_ml)
                VALUES (?,?,?,?,?,?,?)''',
                (plant_id, 'automatic watering' if automatic else 'manual watering', now,
                 new_moisture, int(simulated), duration, plant['water_ml']))
        return {'message': 'Simulated watering recorded' if simulated else 'Pump activated successfully',
                'plant_id': plant_id, 'moisture': new_moisture,
                'simulated': simulated, 'duration_seconds': duration, 'timestamp': now}


@app.get('/')
def dashboard():
    return send_from_directory('static', 'index.html')


@app.get('/api/health')
def health():
    return jsonify({'status': 'online', 'project': 'SmartPlant', 'python_backend': 'Flask',
                    'sensor_enabled': SENSOR_ENABLED, 'pump_enabled': PUMP_ENABLED,
                    'physical_plant_id': PHYSICAL_PLANT_ID, 'demo_mode': not (SENSOR_ENABLED and PUMP_ENABLED)})


@app.post('/api/login')
def login():
    payload = request.get_json(silent=True) or {}
    if not PASSWORD:
        return error('Server password has not been configured', 503)
    if compare_digest(str(payload.get('username', '')), USERNAME) and compare_digest(str(payload.get('password', '')), PASSWORD):
        token = serializer.dumps(USERNAME)
        audit('login', 'successful login')
        return jsonify({'access_token': token, 'token_type': 'Bearer', 'expires_in': 43200})
    audit('login_failed', 'invalid credentials')
    return error('Invalid username or password', 401)


@app.get('/api/plants')
@requires_auth
def list_plants():
    with db() as conn:
        rows = conn.execute('SELECT * FROM plants ORDER BY name').fetchall()
    return jsonify([plant_dict(row) for row in rows])


@app.post('/api/plants')
@requires_auth
def create_plant():
    data = request.get_json(silent=True) or {}
    plant_id = data.get('id') or secrets.token_hex(4)
    if not isinstance(plant_id, str) or not plant_id.isalnum() or len(plant_id) > 32:
        return error('Plant ID must be alphanumeric and at most 32 characters')
    name = str(data.get('name', '')).strip()
    if not name or len(name) > 60:
        return error('Plant name is required (maximum 60 characters)')
    try:
        moisture, threshold = int(data.get('moisture', 50)), int(data.get('threshold', 35))
        water_ml, interval_days = int(data.get('water_ml', 30)), int(data.get('interval_days', 3))
    except (TypeError, ValueError):
        return error('Invalid numeric plant values')
    if not (0 <= moisture <= 100 and 0 <= threshold <= 100 and 1 <= water_ml <= 500 and 1 <= interval_days <= 60):
        return error('Plant values outside allowed ranges')
    try:
        with db() as conn:
            conn.execute('''INSERT INTO plants (id,name,moisture,threshold,water_ml,interval_days)
                VALUES (?,?,?,?,?,?)''', (plant_id, name, moisture, threshold, water_ml, interval_days))
    except sqlite3.IntegrityError:
        return error('Plant ID already exists', 409)
    audit('plant_created', plant_id)
    return jsonify(find_plant(plant_id)), 201


@app.route('/api/plants/<plant_id>', methods=['PATCH', 'PUT'])
@requires_auth
def update_plant(plant_id):
    data = request.get_json(silent=True) or {}
    allowed = {'name', 'threshold', 'water_ml', 'interval_days', 'auto_enabled', 'moisture'}
    if not data or any(key not in allowed for key in data):
        return error('Supply valid fields: name, threshold, water_ml, interval_days, auto_enabled, moisture')
    if not find_plant(plant_id):
        return error('Plant not found', 404)
    assignments, params = [], []
    for key, value in data.items():
        if key == 'name':
            value = str(value).strip()
            if not value or len(value) > 60:
                return error('Invalid name')
        elif key == 'auto_enabled':
            if not isinstance(value, bool):
                return error('auto_enabled must be a JSON boolean')
            value = int(value)
        else:
            try:
                if isinstance(value, bool): raise ValueError()
                value = int(value)
            except (ValueError, TypeError):
                return error(f'Invalid {key}')
            minimum, maximum = (1, 500) if key == 'water_ml' else ((1, 60) if key == 'interval_days' else (0, 100))
            if not minimum <= value <= maximum:
                return error(f'{key} must be between {minimum} and {maximum}')
            if key == 'moisture' and SENSOR_ENABLED and plant_id == PHYSICAL_PLANT_ID:
                return error('Cannot manually override a connected physical sensor')
        assignments.append(f'{key}=?')
        params.append(value)
    params.append(plant_id)
    with lock:
        with db() as conn:
            conn.execute('UPDATE plants SET ' + ','.join(assignments) + ' WHERE id=?', params)
    audit('plant_updated', plant_id)
    return jsonify(find_plant(plant_id))


@app.delete('/api/plants/<plant_id>')
@requires_auth
def delete_plant(plant_id):
    if plant_id == PHYSICAL_PLANT_ID:
        return error('Cannot delete the primary physical plant')
    with lock:
        with db() as conn:
            result = conn.execute('DELETE FROM plants WHERE id=?', (plant_id,))
    if result.rowcount == 0:
        return error('Plant not found', 404)
    audit('plant_deleted', plant_id)
    return jsonify({'deleted': plant_id})


@app.get('/api/moisture')
@requires_auth
def moisture():
    plant_id = request.args.get('plant_id', PHYSICAL_PLANT_ID)
    try:
        with lock:
            result = measure(plant_id)
    except Exception as exc:
        return error(f'Sensor read failed: {exc}', 503)
    return jsonify(result) if result else error('Plant not found', 404)


@app.post('/api/simulate')
@requires_auth
def simulate():
    data = request.get_json(silent=True) or {}
    plant_id = data.get('plant_id', PHYSICAL_PLANT_ID)
    if not find_plant(plant_id):
        return error('Plant not found', 404)
    if plant_id == PHYSICAL_PLANT_ID and SENSOR_ENABLED:
        return error('Cannot simulate readings while the physical sensor is enabled')
    value = data.get('moisture')
    if isinstance(value, bool) or not isinstance(value, int) or not 0 <= value <= 100:
        return error('moisture must be an integer from 0 to 100')
    with lock:
        with db() as conn:
            conn.execute('UPDATE plants SET moisture=? WHERE id=?', (value, plant_id))
    audit('simulate', f'{plant_id}: {value}%')
    with lock:
        return jsonify(measure(plant_id))


@app.post('/api/water')
@requires_auth
def water():
    data = request.get_json(silent=True) or {}
    plant_id = data.get('plant_id', PHYSICAL_PLANT_ID)
    try:
        duration = float(data.get('duration_seconds', 1))
        if duration != duration: raise ValueError()
        result = water_once(plant_id, duration=duration)
    except ValueError as exc:
        return error(str(exc))
    except RuntimeError as exc:
        return error(str(exc), 409)
    except Exception as exc:
        return error(f'Hardware watering error: {exc}', 503)
    audit('manual_water', f'{plant_id}: {"demo" if result["simulated"] else "physical"}')
    return jsonify(result)


@app.get('/api/history')
@requires_auth
def history():
    plant_id = request.args.get('plant_id')
    with db() as conn:
        if plant_id:
            rows = conn.execute('SELECT * FROM watering_history WHERE plant_id=? ORDER BY id DESC LIMIT 150', (plant_id,)).fetchall()
        else:
            rows = conn.execute('SELECT * FROM watering_history ORDER BY id DESC LIMIT 150').fetchall()
    return jsonify([{**dict(row), 'simulated': bool(row['simulated'])} for row in rows])


@app.get('/api/readings')
@requires_auth
def readings():
    plant_id = request.args.get('plant_id', PHYSICAL_PLANT_ID)
    with db() as conn:
        rows = conn.execute('SELECT * FROM readings WHERE plant_id=? ORDER BY id DESC LIMIT 100', (plant_id,)).fetchall()
    return jsonify([{**dict(row), 'simulated': bool(row['simulated'])} for row in rows])


@app.get('/api/activity')
@requires_auth
def activity():
    with db() as conn:
        rows = conn.execute('SELECT * FROM activity_log ORDER BY id DESC LIMIT 100').fetchall()
    return jsonify([dict(row) for row in rows])


def automation_check():
    # This can record virtual watering. Real pump activation is guarded by explicit
    # SMARTPLANT_PUMP_ENABLED opt-in, cooldowns, duration and daily limits.
    with db() as conn:
        plants = [plant_dict(row) for row in conn.execute('SELECT * FROM plants WHERE auto_enabled=1')]
    results = []
    for plant in plants:
        try:
            if PUMP_ENABLED and plant['id'] == PHYSICAL_PLANT_ID and not SENSOR_ENABLED:
                raise RuntimeError('Automatic real watering requires a connected and calibrated physical sensor')
            with lock:
                reading = measure(plant['id'])
                if not reading or reading['moisture'] >= plant['threshold']:
                    continue
                # Give simulations a short cooldown too, so the display is intelligible.
                with db() as conn:
                    last = conn.execute('SELECT timestamp FROM watering_history WHERE plant_id=? ORDER BY id DESC LIMIT 1',
                                        (plant['id'],)).fetchone()
                if last:
                    seconds = (datetime.now(timezone.utc) - datetime.fromisoformat(last['timestamp'])).total_seconds()
                    cooldown = LIVE_COOLDOWN_SECONDS if PUMP_ENABLED and plant['id'] == PHYSICAL_PLANT_ID else 30
                    if seconds < cooldown:
                        continue
                results.append(water_once(plant['id'], automatic=True))
        except Exception as exc:
            print(f'[SmartPlant] Auto-check for {plant["id"]} skipped: {exc}', flush=True)
    return results


@app.post('/api/automation/check')
@requires_auth
def check_automation():
    return jsonify({'waterings': automation_check(), 'timestamp': utcnow()})


def automation_loop():
    while True:
        time.sleep(AUTO_POLL_SECONDS)
        try:
            automation_check()
        except Exception as exc:
            print(f'[SmartPlant] Auto-check error: {exc}', flush=True)


initialize_db()
if __name__ == '__main__':
    if not PASSWORD:
        raise SystemExit('Set SMARTPLANT_PASSWORD first. Example: read -rsp "SmartPlant password: " SMARTPLANT_PASSWORD; echo; export SMARTPLANT_PASSWORD')
    if PUMP_ENABLED:
        print('[SmartPlant] WARNING: REAL PUMP ENABLED. Verify the relay, power and plumbing first.', flush=True)
    print(f'[SmartPlant] Sensor: {"LIVE" if SENSOR_ENABLED else "SIMULATED"}; Pump: {"REAL" if PUMP_ENABLED else "SIMULATED"}', flush=True)
    threading.Thread(target=automation_loop, daemon=True, name='smartplant-auto').start()
    app.run(host='0.0.0.0', port=5000, debug=False, threaded=True, use_reloader=False)
