import importlib.util
import os
import tempfile
import unittest
from pathlib import Path


class SmartPlantTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        os.environ['SMARTPLANT_DB'] = str(Path(cls.temp.name) / 'test.db')
        os.environ['SMARTPLANT_PASSWORD'] = 'test-only-secret'
        os.environ['SMARTPLANT_SENSOR_ENABLED'] = '0'
        os.environ['SMARTPLANT_PUMP_ENABLED'] = '0'
        path = Path(__file__).resolve().parents[1] / 'app.py'
        spec = importlib.util.spec_from_file_location('smartplant_backend', path)
        cls.module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.module)
        cls.client = cls.module.app.test_client()

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def test_01_public_health_and_auth_required(self):
        self.assertEqual(self.client.get('/api/health').status_code, 200)
        self.assertEqual(self.client.get('/api/plants').status_code, 401)

    def test_02_auth_and_bad_login(self):
        self.assertEqual(self.client.post('/api/login', json={'username': 'admin', 'password': 'bad'}).status_code, 401)
        response = self.client.post('/api/login', json={'username': 'admin', 'password': 'test-only-secret'})
        self.assertEqual(response.status_code, 200)
        self.__class__.auth = {'Authorization': 'Bearer ' + response.json['access_token']}

    def test_03_plants_and_moisture(self):
        r = self.client.get('/api/plants', headers=self.auth)
        self.assertTrue(any(p['id'] == 'celosia' for p in r.json))
        r = self.client.get('/api/moisture', headers=self.auth)
        self.assertEqual(r.status_code, 200)
        self.assertTrue(r.json['simulated'])

    def test_04_simulated_manual_water(self):
        r = self.client.post('/api/simulate', headers=self.auth, json={'moisture': 20})
        self.assertEqual(r.json['moisture'], 20)
        r = self.client.post('/api/water', headers=self.auth, json={})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json['moisture'], 40)
        self.assertTrue(r.json['simulated'])
        self.assertEqual(len(self.client.get('/api/history', headers=self.auth).json), 1)

    def test_05_plant_crud_and_validation(self):
        r = self.client.post('/api/plants', headers=self.auth, json={'name': 'Basil'})
        self.assertEqual(r.status_code, 201)
        plant_id = r.json['id']
        r = self.client.patch(f'/api/plants/{plant_id}', headers=self.auth, json={'threshold': 30, 'auto_enabled': True})
        self.assertEqual(r.json['threshold'], 30)
        self.assertTrue(r.json['auto_enabled'])
        self.assertEqual(self.client.delete(f'/api/plants/{plant_id}', headers=self.auth).status_code, 200)
        self.assertEqual(self.client.delete('/api/plants/celosia', headers=self.auth).status_code, 400)

    def test_06_auto_demo_and_bad_values(self):
        self.client.post('/api/simulate', headers=self.auth, json={'moisture': 10})
        self.client.patch('/api/plants/celosia', headers=self.auth, json={'auto_enabled': True, 'threshold': 35})
        # A manual watering event was just recorded, so demo cooldown prevents auto-water here.
        r = self.client.post('/api/automation/check', headers=self.auth)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json['waterings'], [])
        self.assertEqual(self.client.post('/api/simulate', headers=self.auth, json={'moisture': 101}).status_code, 400)
        self.assertEqual(self.client.post('/api/water', headers=self.auth, json={'duration_seconds': 4}).status_code, 400)
        self.assertEqual(self.client.get('/api/readings', headers=self.auth).status_code, 200)
        self.assertEqual(self.client.get('/api/activity', headers=self.auth).status_code, 200)


if __name__ == '__main__':
    unittest.main()
