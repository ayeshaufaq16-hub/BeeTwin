import os

import requests


url = os.getenv(
    'PREDICT_URL',
    'http://127.0.0.1:8000/api/hive-prediction/',
)
payload = {
    'temperature': 50.0,
    'humidity': 20.0,
    'weight': 15.0,
    'sound': 0.9,
    'co2': 1800.0,
}

try:
    response = requests.post(url, json=payload, timeout=10)
    print('HTTP status:', response.status_code)
    print('Response:', response.json())
    response.raise_for_status()
except requests.RequestException as error:
    print(f'Request failed: {error}')
except ValueError:
    print('The server returned a non-JSON response:')
    print(response.text)
