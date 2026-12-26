import random
import uuid
from datetime import timedelta

from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from api.models import Alert, Hive, Prediction, SensorReading


class Command(BaseCommand):
    help = 'Clear and seed the database with 20 demo hives, 3 specific alerts, and 24 hours of timeline sensor data.'

    locations = [
        'Sector 4 - Meadow', 'Sector 1 - Clover Field', 'Sector 2 - Apple Orchard',
        'Sector 3 - Lavender Hill', 'Sector 1 - Wildflower Basin', 'North Apiary - Ridge A',
        'Sector 5 - Pine Border', 'South Apiary - Sunny Slope', 'Sector 2 - Stream Valley',
        'Sector 4 - Oak Grove', 'East Apiary - Terrace 1', 'Sector 3 - Sunflower Patch',
        'West Apiary - Heather Bluff', 'Sector 1 - Thyme Field', 'Sector 6 - Forest Edge',
        'North Apiary - Terrace 2', 'Sector 5 - Cherry Orchard', 'South Apiary - Willow Creek',
        'Sector 2 - Hillside Apiary', 'Sector 4 - Blossom Trail',
    ]

    @transaction.atomic
    def handle(self, *args, **options):
        # 1. Clear any existing data in Hives, SensorReadings, Predictions, and Alerts tables
        self.stdout.write('Clearing existing data from Hives, SensorReadings, Predictions, and Alerts tables...')
        Alert.objects.all().delete()
        Prediction.objects.all().delete()
        SensorReading.objects.all().delete()
        Hive.objects.all().delete()

        now = timezone.now()

        # 2. Generate 20 dummy Hive records (named Hive-001 through Hive-020)
        hives = []
        hive_map = {}
        fixed_uuid_hive_001 = uuid.UUID('12345678-1234-5678-1234-567812345678')

        for index in range(1, 21):
            name = f'Hive-{index:03d}'
            location = self.locations[index - 1]

            if name == 'Hive-001':
                hive_id = fixed_uuid_hive_001
                status = 'Critical'
                health_score = 55.0
            elif name == 'Hive-002':
                hive_id = uuid.uuid4()
                status = 'Warning'
                health_score = 68.0
            elif name == 'Hive-003':
                hive_id = uuid.uuid4()
                status = 'Critical'
                health_score = 48.0
            else:
                hive_id = uuid.uuid4()
                health_score = round(random.uniform(80.0, 96.0), 1)
                status = 'Healthy'

            hive = Hive.objects.create(
                id=hive_id,
                name=name,
                location=location,
                status=status,
                health_score=health_score,
            )
            hives.append(hive)
            hive_map[name] = hive

        # 3. Create exactly three specific Alert objects linked to the correct hives
        alerts_to_create = [
            {
                'hive': hive_map['Hive-001'],
                'alert_type': 'Critical',
                'severity': Alert.CRITICAL,
                'message': 'Queen Not Detected',
                'is_read': False,
            },
            {
                'hive': hive_map['Hive-002'],
                'alert_type': 'Warning',
                'severity': Alert.WARNING,
                'message': 'Low Weight',
                'is_read': False,
            },
            {
                'hive': hive_map['Hive-003'],
                'alert_type': 'Critical',
                'severity': Alert.CRITICAL,
                'message': 'High Temperature',
                'is_read': False,
            },
        ]

        alerts = []
        for alert_data in alerts_to_create:
            alerts.append(Alert.objects.create(**alert_data))

        # 4. Generate historical mock timeline data (hourly readings over last 24 hours) for Activity & Logs tabs
        total_readings = 0
        for hive in hives:
            # Baseline sensor data around 34°C, humidity around 60%
            if hive.name == 'Hive-003':
                base_temp = 38.5  # High temperature anomaly
                base_humidity = 62.0
                base_weight = 32.0
                base_sound = 88.0
                base_co2 = 1200.0
            elif hive.name == 'Hive-002':
                base_temp = 34.0
                base_humidity = 58.0
                base_weight = 18.5  # Low weight anomaly
                base_sound = 72.0
                base_co2 = 750.0
            elif hive.name == 'Hive-001':
                base_temp = 33.8
                base_humidity = 61.0
                base_weight = 30.0
                base_sound = 54.0  # Low sound activity
                base_co2 = 820.0
            else:
                base_temp = round(random.uniform(33.5, 35.0), 1)
                base_humidity = round(random.uniform(58.0, 64.0), 1)
                base_weight = round(random.uniform(28.0, 36.0), 1)
                base_sound = round(random.uniform(70.0, 85.0), 1)
                base_co2 = round(random.uniform(700.0, 950.0), 1)

            # 24 hourly readings over the last 24 hours
            for hour_offset in range(23, -1, -1):
                timestamp = now - timedelta(hours=hour_offset)
                temp = round(base_temp + random.uniform(-0.8, 0.8), 1)
                hum = round(base_humidity + random.uniform(-1.5, 1.5), 1)
                weight = round(base_weight + random.uniform(-0.2, 0.2), 1)
                sound = round(base_sound + random.uniform(-2.5, 2.5), 1)
                co2 = round(base_co2 + random.uniform(-30.0, 30.0), 1)

                reading = SensorReading.objects.create(
                    hive=hive,
                    temperature=temp,
                    humidity=hum,
                    weight=weight,
                    sound_activity=sound,
                    co2_level=co2,
                )
                SensorReading.objects.filter(pk=reading.pk).update(timestamp=timestamp)
                total_readings += 1

            # 7-day health trend predictions for charts
            for days_ago in range(6, -1, -1):
                pred_date = (now - timedelta(days=days_ago)).date()
                day_score = round(max(20.0, min(100.0, hive.health_score + random.uniform(-3.0, 3.0))), 1)
                risk = (
                    Prediction.LOW if day_score >= 80.0
                    else Prediction.MEDIUM if day_score >= 60.0
                    else Prediction.HIGH
                )
                Prediction.objects.create(
                    hive=hive,
                    predicted_date=pred_date,
                    health_score=day_score,
                    risk_level=risk,
                )

        # 5. Output a success message confirming the number of hives and alerts successfully created
        self.stdout.write(self.style.SUCCESS(
            f'Successfully created {len(hives)} hives and {len(alerts)} alerts (with {total_readings} historical sensor readings).'
        ))