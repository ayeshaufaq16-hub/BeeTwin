import uuid

from django.db import models


class Hive(models.Model):
	id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
	name = models.CharField(max_length=255)
	location = models.CharField(max_length=255)
	status = models.CharField(max_length=50)
	health_score = models.FloatField()
	created_at = models.DateTimeField(auto_now_add=True)

	def __str__(self):
		return self.name


class SensorReading(models.Model):
	id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
	hive = models.ForeignKey(
		Hive,
		on_delete=models.CASCADE,
		related_name='sensor_readings',
	)
	temperature = models.FloatField()
	humidity = models.FloatField()
	weight = models.FloatField()
	sound_activity = models.FloatField()
	co2_level = models.FloatField()
	timestamp = models.DateTimeField(auto_now_add=True)

	def __str__(self):
		return f'{self.hive.name} sensor reading at {self.timestamp}'


class Prediction(models.Model):
	LOW = 'Low'
	MEDIUM = 'Medium'
	HIGH = 'High'
	RISK_LEVEL_CHOICES = [
		(LOW, 'Low'),
		(MEDIUM, 'Medium'),
		(HIGH, 'High'),
	]

	id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
	hive = models.ForeignKey(
		Hive,
		on_delete=models.CASCADE,
		related_name='predictions',
	)
	predicted_date = models.DateField()
	health_score = models.FloatField()
	risk_level = models.CharField(
		max_length=10,
		choices=RISK_LEVEL_CHOICES,
	)
	created_at = models.DateTimeField(auto_now_add=True)

	def __str__(self):
		return f'{self.hive.name} prediction for {self.predicted_date}'


class Alert(models.Model):
	INFO = 'Info'
	WARNING = 'Warning'
	CRITICAL = 'Critical'
	SEVERITY_CHOICES = [
		(INFO, 'Info'),
		(WARNING, 'Warning'),
		(CRITICAL, 'Critical'),
	]

	id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
	hive = models.ForeignKey(
		Hive,
		on_delete=models.CASCADE,
		related_name='alerts',
	)
	alert_type = models.CharField(max_length=100)
	message = models.TextField()
	severity = models.CharField(
		max_length=10,
		choices=SEVERITY_CHOICES,
	)
	is_read = models.BooleanField(default=False)
	timestamp = models.DateTimeField(auto_now_add=True)

	def __str__(self):
		return f'{self.severity}: {self.alert_type} for {self.hive.name}'
