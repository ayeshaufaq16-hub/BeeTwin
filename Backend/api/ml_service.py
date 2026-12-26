from pathlib import Path

import cv2
import joblib
import numpy as np
import pandas as pd


MODEL_DIR = Path(__file__).resolve().parent / 'ml_models'
XGBOOST_MODEL = joblib.load(MODEL_DIR / 'xgboost_model.joblib')
MODEL_FEATURES = joblib.load(MODEL_DIR / 'model_features.joblib')


def _validate_features(sensor_data: dict) -> dict:
    """Normalize the payload into the exact model feature order used in training."""
    payload = {feature: float(sensor_data.get(feature, 0.0)) for feature in MODEL_FEATURES}
    return payload


def calculate_health_score(probabilities: np.ndarray) -> float:
    """Convert XGBoost class probabilities into a continuous health score.

    The model was trained with classes [0, 1, 2] corresponding to Low Risk,
    Medium Risk, and High Risk. The health score is derived directly from the
    probability distribution:

      health = 100 * (p_low + 0.5 * p_medium)

    This means low-risk probability contributes most strongly to health, medium
    risk contributes only half as much, and high-risk probability contributes 0.
    The result remains continuous, deterministic, and directly tied to the model's
    confidence instead of a static 85/65/35 mapping.
    """
    probabilities = np.asarray(probabilities, dtype=float)
    if probabilities.size == 0:
        return 0.0
    low_risk_prob = float(probabilities[0]) if probabilities.shape[0] > 0 else 0.0
    medium_risk_prob = float(probabilities[1]) if probabilities.shape[0] > 1 else 0.0
    score = 100.0 * (low_risk_prob + (0.5 * medium_risk_prob))
    return round(float(np.clip(score, 0.0, 100.0)), 1)


def _band_score(value: float, ideal_min: float, ideal_max: float, hard_min: float, hard_max: float) -> float:
    """Return a smooth 0..100 score for a simulated sensor value.

    This is intentionally a presentation/MVP heuristic around the trained model,
    not a claim about a universal biological safe range.
    """
    value = float(value)
    if ideal_min <= value <= ideal_max:
        return 100.0
    if value < ideal_min:
        if value <= hard_min:
            return 0.0
        return 100.0 * (value - hard_min) / (ideal_min - hard_min)
    if value >= hard_max:
        return 0.0
    return 100.0 * (hard_max - value) / (hard_max - ideal_max)


def calculate_simulation_condition_score(sensor_data: dict) -> float:
    """Score the simulated environment so What-If controls visibly respond.

    The trained XGBoost model remains the ML signal; this condition score provides
    continuous sensitivity for the dashboard simulation when the classifier is
    confident in one class across a broad range of inputs.
    """
    temperature = float(sensor_data['temperature'])
    humidity = float(sensor_data['humidity'])
    weight = float(sensor_data['weight'])
    sound = float(sensor_data['sound'])
    co2 = float(sensor_data['co2'])

    scores = [
        _band_score(temperature, 30.0, 38.0, 18.0, 45.0),
        _band_score(humidity, 45.0, 75.0, 20.0, 95.0),
        _band_score(weight, 20.0, 45.0, 10.0, 50.0),
        _band_score(sound, 0.25, 0.75, 0.0, 1.0),
        _band_score(co2, 450.0, 1200.0, 200.0, 2500.0),
    ]

    weighted = (
        scores[0] * 0.25
        + scores[1] * 0.20
        + scores[2] * 0.25
        + scores[3] * 0.10
        + scores[4] * 0.20
    )
    return round(float(np.clip(weighted, 0.0, 100.0)), 1)


def predict_hive_simulation_details(sensor_data: dict) -> dict:
    """Combine the trained model signal with a continuous What-If condition score."""
    model_details = predict_hive_risk_details(sensor_data)
    condition_score = calculate_simulation_condition_score(sensor_data)

    # The classifier remains the ML component. The continuous condition score is
    # blended in only for What-If simulation so the UI reacts to slider changes.
    health_score = round(
        float(np.clip((model_details['health_score'] * 0.35) + (condition_score * 0.65), 0.0, 100.0)),
        1,
    )

    if health_score >= 75.0:
        simulation_risk_class = 0
        simulation_risk_level = 'Low Risk'
    elif health_score >= 50.0:
        simulation_risk_class = 1
        simulation_risk_level = 'Medium Risk'
    else:
        simulation_risk_class = 2
        simulation_risk_level = 'High Risk'

    return {
        'risk_class': simulation_risk_class,
        'risk_level': simulation_risk_level,
        'health_score': health_score,
        'condition_score': condition_score,
        'model_risk_class': model_details['risk_class'],
        'model_risk_level': model_details['risk_level'],
        'prediction_confidence': model_details['prediction_confidence'],
        'probabilities': model_details['probabilities'],
    }


def predict_hive_simulation_forecast_7_days(sensor_data: dict) -> list[float]:
    """Generate a responsive 7-day What-If forecast from the same simulation logic."""
    base_temp = float(sensor_data['temperature'])
    base_hum = float(sensor_data['humidity'])
    base_weight = float(sensor_data['weight'])
    base_sound = float(sensor_data['sound'])
    base_co2 = float(sensor_data['co2'])
    forecast = []

    for day in range(7):
        offset = day - 3
        sim_payload = dict(sensor_data)
        sim_payload['temperature'] = float(np.clip(base_temp + offset * 0.8, 10.0, 50.0))
        sim_payload['humidity'] = float(np.clip(base_hum + offset * 1.5, 20.0, 100.0))
        sim_payload['weight'] = float(np.clip(base_weight - offset * 0.25, 10.0, 50.0))
        sim_payload['sound'] = float(np.clip(base_sound + offset * 0.02, 0.0, 1.0))
        sim_payload['co2'] = float(np.clip(base_co2 + offset * 35.0, 200.0, 2500.0))
        forecast.append(predict_hive_simulation_details(sim_payload)['health_score'])

    return forecast


def predict_hive_risk(sensor_data: dict):
    """Return the XGBoost risk class for a single sensor-data payload."""
    features = pd.DataFrame([_validate_features(sensor_data)]).reindex(columns=MODEL_FEATURES)
    prediction = XGBOOST_MODEL.predict(features)[0]
    return int(prediction)


def predict_hive_risk_details(sensor_data: dict):
    """Return the model class, risk label, confidence, and derived health score."""
    features = pd.DataFrame([_validate_features(sensor_data)]).reindex(columns=MODEL_FEATURES)
    probabilities = XGBOOST_MODEL.predict_proba(features)[0]
    risk_class = int(np.argmax(probabilities))
    risk_labels = {
        0: 'Low Risk',
        1: 'Medium Risk',
        2: 'High Risk',
    }
    health_score = calculate_health_score(probabilities)
    return {
        'risk_class': risk_class,
        'risk_level': risk_labels.get(risk_class, 'Unknown Risk'),
        'health_score': health_score,
        'prediction_confidence': round(float(probabilities[risk_class]), 4),
        'probabilities': [round(float(value), 6) for value in probabilities],
    }


def predict_hive_forecast_7_days(sensor_data: dict) -> list[float]:
    """Forecast 7 days using the real XGBoost model rather than fixed health tiers."""
    base_temp = float(sensor_data['temperature'])
    base_hum = float(sensor_data['humidity'])
    forecast = []

    for day in range(7):
        temp_shift = (day - 3) * 0.8
        humidity_shift = (day - 3) * 1.5
        sim_payload = dict(sensor_data)
        sim_payload['temperature'] = max(10.0, min(50.0, base_temp + temp_shift))
        sim_payload['humidity'] = max(15.0, min(100.0, base_hum + humidity_shift))

        details = predict_hive_risk_details(sim_payload)
        forecast.append(details['health_score'])

    return forecast


class VisionDetectionModel:
    """YOLOv8 integration seam with OpenCV image validation and mock detections."""

    def analyze_image(self, image_file):
        image_bytes = image_file.read()
        image = cv2.imdecode(
            np.frombuffer(image_bytes, dtype=np.uint8),
            cv2.IMREAD_COLOR,
        )
        if image is None:
            raise ValueError('The uploaded file is not a valid image.')

        height, width = image.shape[:2]
        return {
            'bee_count': 0,
            'detections': [],
            'image_width': width,
            'image_height': height,
            'model': 'YOLOv8 (placeholder)',
        }
