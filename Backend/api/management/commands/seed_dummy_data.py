import random
from datetime import timedelta

from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from api.models import Alert, Hive, Prediction, SensorReading


class Command(BaseCommand):
    help = 'Clear and seed the database with realistic BeeTwin demo data.'

    hive_data = [
        ('Hive-001', 'North Meadow', 'Healthy', 85.0),
        ('Hive-002', 'Orchard Row', 'Needs Inspection', 65.0),
        ('Hive-003', 'South Field', 'Critical', 45.0),
        ('Hive-004', 'Garden Plot', 'Active', 92.0),
    ]

    alert_data = [
        ('Temperature', 'High temperature detected in brood nest', Alert.WARNING),
        ('Weight', 'Weight drop indicates potential swarming', Alert.CRITICAL),
        ('Humidity', 'Humidity levels are above the preferred range', Alert.WARNING),
        ('Activity', 'Unusual sound activity detected', Alert.INFO),
        ('Inspection', 'Routine hive inspection is recommended', Alert.INFO),
    ]

    @transaction.atomic
    def handle(self, *args, **options):
        Alert.objects.all().delete()
        Prediction.objects.all().delete()
        SensorReading.objects.all().delete()
        Hive.objects.all().delete()

        hives = [
            Hive.objects.create(
                name=name,
                location=location,
                status=status,
                health_score=health_score,
            )
            for name, location, status, health_score in self.hive_data
        ]

        current_time = timezone.now()
        for hive in hives:
            for reading_number in range(10):
                reading_timestamp = current_time - timedelta(
                    hours=(24 * (9 - reading_number) / 9),
                )
                reading = SensorReading.objects.create(
                    hive=hive,
                    temperature=round(random.uniform(32.0, 37.0), 2),
                    humidity=round(random.uniform(55.0, 75.0), 2),
                    weight=round(random.uniform(25.0, 35.0), 2),
                    sound_activity=round(random.uniform(70.0, 95.0), 2),
                    co2_level=round(random.uniform(800.0, 1200.0), 2),
                )
                SensorReading.objects.filter(pk=reading.pk).update(
                    timestamp=reading_timestamp,
                )

            if hive.health_score > 80:
                risk_level = Prediction.LOW
            elif hive.health_score >= 50:
                risk_level = Prediction.MEDIUM
            else:
                risk_level = Prediction.HIGH

            Prediction.objects.create(
                hive=hive,
                predicted_date=timezone.localdate() + timedelta(days=7),
                health_score=hive.health_score,
                risk_level=risk_level,
            )

            for alert_type, message, severity in random.sample(
                self.alert_data,
                random.randint(2, 3),
            ):
                Alert.objects.create(
                    hive=hive,
                    alert_type=alert_type,
                    message=message,
                    severity=severity,
                    is_read=random.choice([True, False]),
                )

        self.stdout.write(
            self.style.SUCCESS(
                'Successfully seeded 4 hives, 40 sensor readings, '
                '4 predictions, and alerts into the database.',
            ),
        )
