from rest_framework import serializers

from .models import Alert, Hive, Prediction, SensorReading


class SensorReadingSerializer(serializers.ModelSerializer):
    class Meta:
        model = SensorReading
        fields = '__all__'


class PredictionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Prediction
        fields = '__all__'


class HiveSerializer(serializers.ModelSerializer):
    timeline = SensorReadingSerializer(source='sensor_readings', many=True, read_only=True)
    history = PredictionSerializer(source='predictions', many=True, read_only=True)

    class Meta:
        model = Hive
        fields = '__all__'
        read_only_fields = ('timeline', 'history')


class AlertSerializer(serializers.ModelSerializer):
    class Meta:
        model = Alert
        fields = '__all__'
