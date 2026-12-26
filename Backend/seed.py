import os
import django
import uuid
import random
from datetime import timedelta

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'beetwin_backend.settings')
django.setup()

from api.models import Hive, SensorReading, Prediction, Alert
from django.contrib.auth.models import User
from django.utils import timezone

# Clear previous data
print("Clearing existing data...")
Alert.objects.all().delete()
Prediction.objects.all().delete()
SensorReading.objects.all().delete()
Hive.objects.all().delete()

now = timezone.now()

hives_data = [
    {"name": "HIVE-001", "location": "Sector 4 - Meadow", "health_score": 88.0, "status": "Healthy", "fixed_uuid": uuid.UUID('12345678-1234-5678-1234-567812345678')},
    {"name": "HIVE-002", "location": "Sector 1 - Clover Field", "health_score": 94.5, "status": "Healthy"},
    {"name": "HIVE-003", "location": "Sector 2 - Apple Orchard", "health_score": 68.0, "status": "Warning"},
    {"name": "HIVE-004", "location": "Sector 3 - Lavender Hill", "health_score": 91.0, "status": "Healthy"},
    {"name": "HIVE-005", "location": "Sector 1 - Wildflower Basin", "health_score": 42.0, "status": "Critical"},
    {"name": "HIVE-006", "location": "North Apiary - Ridge A", "health_score": 85.5, "status": "Healthy"},
    {"name": "HIVE-007", "location": "Sector 5 - Pine Border", "health_score": 74.0, "status": "Warning"},
    {"name": "HIVE-008", "location": "South Apiary - Sunny Slope", "health_score": 96.0, "status": "Healthy"},
    {"name": "HIVE-009", "location": "Sector 2 - Stream Valley", "health_score": 89.2, "status": "Healthy"},
    {"name": "HIVE-010", "location": "Sector 4 - Oak Grove", "health_score": 58.5, "status": "Warning"},
    {"name": "HIVE-011", "location": "East Apiary - Terrace 1", "health_score": 92.0, "status": "Healthy"},
    {"name": "HIVE-012", "location": "Sector 3 - Sunflower Patch", "health_score": 87.0, "status": "Healthy"},
    {"name": "HIVE-013", "location": "West Apiary - Heather Bluff", "health_score": 39.5, "status": "Critical"},
    {"name": "HIVE-014", "location": "Sector 1 - Thyme Field", "health_score": 95.0, "status": "Healthy"},
    {"name": "HIVE-015", "location": "Sector 6 - Forest Edge", "health_score": 78.0, "status": "Warning"},
    {"name": "HIVE-016", "location": "North Apiary - Terrace 2", "health_score": 90.5, "status": "Healthy"},
    {"name": "HIVE-017", "location": "Sector 5 - Cherry Orchard", "health_score": 84.0, "status": "Healthy"},
    {"name": "HIVE-018", "location": "South Apiary - Willow Creek", "health_score": 63.5, "status": "Warning"},
    {"name": "HIVE-019", "location": "Sector 2 - Hillside Apiary", "health_score": 93.0, "status": "Healthy"},
    {"name": "HIVE-020", "location": "Sector 4 - Blossom Trail", "health_score": 86.5, "status": "Healthy"},
    {"name": "HIVE-021", "location": "East Apiary - Terrace 2", "health_score": 88.5, "status": "Healthy"},
    {"name": "HIVE-022", "location": "Sector 3 - Berry Garden", "health_score": 97.0, "status": "Healthy"},
    {"name": "HIVE-023", "location": "Sector 1 - Alfalfa Plain", "health_score": 83.0, "status": "Healthy"},
    {"name": "HIVE-024", "location": "North Apiary - Ridge View", "health_score": 91.5, "status": "Healthy"},
]

print(f"Creating {len(hives_data)} hives...")

created_hives = []
for h_data in hives_data:
    hive_id = h_data.get("fixed_uuid", uuid.uuid4())
    hive = Hive.objects.create(
        id=hive_id,
        name=h_data["name"],
        location=h_data["location"],
        health_score=h_data["health_score"],
        status=h_data["status"],
    )
    created_hives.append(hive)

    # Base parameters tuned to hive health
    is_critical = hive.status == "Critical"
    is_warning = hive.status == "Warning"

    base_temp = 35.0 if not (is_critical or is_warning) else (38.2 if is_critical else 36.8)
    base_hum = 62.0 if not (is_critical or is_warning) else (78.0 if is_critical else 72.0)
    base_weight = 32.0 if not (is_critical or is_warning) else (19.0 if is_critical else 24.0)
    base_sound = 76.0 if not (is_critical or is_warning) else (96.0 if is_critical else 88.0)
    base_co2 = 850.0 if not (is_critical or is_warning) else (1500.0 if is_critical else 1150.0)

    # 1. Create 20 hourly sensor readings
    readings = []
    for i in range(20):
        t_delta = timedelta(hours=20 - i)
        t_stamp = now - t_delta
        reading = SensorReading(
            hive=hive,
            temperature=round(base_temp + random.uniform(-1.0, 1.0), 1),
            humidity=round(base_hum + random.uniform(-3.0, 3.0), 1),
            weight=round(base_weight + random.uniform(-0.5, 0.5), 1),
            sound_activity=round(base_sound + random.uniform(-4.0, 4.0), 1),
            co2_level=round(base_co2 + random.uniform(-50.0, 50.0), 1),
            timestamp=t_stamp,
        )
        readings.append(reading)
    SensorReading.objects.bulk_create(readings)

    # 2. Create 7-day future predictions
    predictions = []
    pred_risk = "High" if is_critical else ("Medium" if is_warning else "Low")
    for d in range(7):
        pred_date = (now + timedelta(days=d)).date()
        score_variance = random.uniform(-2.0, 2.0)
        score = max(20.0, min(100.0, round(hive.health_score + score_variance, 1)))
        predictions.append(
            Prediction(
                hive=hive,
                health_score=score,
                risk_level=pred_risk if d > 1 else ("Low" if not is_critical else "High"),
                predicted_date=pred_date,
            )
        )
    Prediction.objects.bulk_create(predictions)

    # 3. Create alerts for critical and warning hives, and select healthy ones
    if is_critical:
        Alert.objects.create(
            hive=hive,
            alert_type="Critical Temperature Anomaly",
            message=f"Critical temperature and CO2 spikes detected in {hive.name} ({hive.location}). Urgent colony inspection advised.",
            severity="Critical",
            is_read=False,
        )
        Alert.objects.create(
            hive=hive,
            alert_type="Rapid Weight Loss",
            message=f"Significant mass reduction in {hive.name}. Possible colony absconding or severe honey depletion.",
            severity="Critical",
            is_read=False,
        )
    elif is_warning:
        Alert.objects.create(
            hive=hive,
            alert_type="High Humidity Warning",
            message=f"Moisture levels in {hive.name} have exceeded 75% for 6 consecutive hours. Check top ventilation.",
            severity="Warning",
            is_read=False,
        )
        if random.random() > 0.5:
            Alert.objects.create(
                hive=hive,
                alert_type="Acoustic Frequency Elevation",
                message=f"Elevated piping frequencies in {hive.name} may indicate pre-swarming preparation.",
                severity="Warning",
                is_read=True,
            )
    elif random.random() > 0.6:
        Alert.objects.create(
            hive=hive,
            alert_type="Inspection Routine",
            message=f"Optimal brood development conditions verified in {hive.name}.",
            severity="Info",
            is_read=True,
        )

print(f"Successfully seeded {len(created_hives)} hives with sensor readings, 7-day predictions, and alerts!")
print(f"Fixed UUID Hive: HIVE-001 -> 12345678-1234-5678-1234-567812345678")

# Create/update the demo MVP login so a fresh setup is immediately usable.
admin_username = os.getenv('BEETWIN_ADMIN_USERNAME', 'admin')
admin_email = os.getenv('BEETWIN_ADMIN_EMAIL', 'admin@beetwin.local')
admin_password = os.environ['BEETWIN_ADMIN_PASSWORD']
admin_user, created = User.objects.get_or_create(
    username=admin_username,
    defaults={'email': admin_email, 'is_staff': True, 'is_superuser': True},
)
admin_user.email = admin_email
admin_user.is_staff = True
admin_user.is_superuser = True
admin_user.set_password(admin_password)
admin_user.save()
print(f"Demo login ready: {admin_username}")
