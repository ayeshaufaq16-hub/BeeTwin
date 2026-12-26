from django.test import TestCase
from rest_framework.test import APIClient


class HiveRiskPredictionTests(TestCase):
    def test_prediction_uses_model_probability_not_static_mapping(self):
        client = APIClient()

        normal = client.post(
            '/api/hive-prediction/',
            {
                'temperature': 35,
                'humidity': 60,
                'weight': 40,
                'sound': 0.5,
                'co2': 500,
            },
            format='json',
        )
        stressed = client.post(
            '/api/hive-prediction/',
            {
                'temperature': 45,
                'humidity': 90,
                'weight': 18,
                'sound': 1.2,
                'co2': 1800,
            },
            format='json',
        )

        self.assertEqual(normal.status_code, 200)
        self.assertEqual(stressed.status_code, 200)

        normal_payload = normal.json()
        stressed_payload = stressed.json()

        self.assertIn('risk_class', normal_payload)
        self.assertIn('risk_level', normal_payload)
        self.assertIn('health_score', normal_payload)
        self.assertIn('prediction_confidence', normal_payload)

        self.assertNotEqual(normal_payload['health_score'], stressed_payload['health_score'])
        self.assertNotEqual(normal_payload['risk_class'], stressed_payload['risk_class'])
        self.assertGreater(normal_payload['health_score'], stressed_payload['health_score'])
        self.assertGreater(normal_payload['prediction_confidence'], 0.5)
