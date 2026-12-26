from django.conf import settings
import logging
import os
import re
import tempfile
import cv2


from django.contrib.auth import authenticate, login, logout
from django.contrib.auth.models import User
from django.http import FileResponse, HttpResponse, StreamingHttpResponse

from rest_framework import status, viewsets
from rest_framework.decorators import action, api_view, parser_classes
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.response import Response

logger = logging.getLogger(__name__)

from .ml_service import (
    VisionDetectionModel,
    predict_hive_forecast_7_days,
    predict_hive_simulation_details,
    predict_hive_simulation_forecast_7_days,
    predict_hive_risk,
    predict_hive_risk_details,
)
from .models import Alert, Hive, Prediction, SensorReading
from .serializers import (
    AlertSerializer,
    HiveSerializer,
    PredictionSerializer,
    SensorReadingSerializer,
)


@api_view(['GET'])
def hive_video(request):
    video_path = os.path.join(settings.BASE_DIR, 'Media', '4247978-hd_1920_1080_25fps.mp4')
    size = os.path.getsize(video_path)
    video = open(video_path, 'rb')

    # iPhone video players ask for the file in pieces (HTTP Range requests).
    match = re.fullmatch(r'bytes=(\d*)-(\d*)', request.headers.get('Range', '').strip())
    if match and any(match.groups()):
        first, last = match.groups()
        if first:
            start = int(first)
            end = min(int(last), size - 1) if last else size - 1
        else:
            start = max(size - int(last), 0)
            end = size - 1

        if start > end:
            video.close()
            response = HttpResponse(status=416)
            response['Content-Range'] = f'bytes */{size}'
            return response

        def read_piece():
            remaining = end - start + 1
            with video:
                video.seek(start)
                while remaining > 0:
                    chunk = video.read(min(256 * 1024, remaining))
                    if not chunk:
                        break
                    remaining -= len(chunk)
                    yield chunk

        response = StreamingHttpResponse(read_piece(), status=206, content_type='video/mp4')
        response['Content-Length'] = str(end - start + 1)
        response['Content-Range'] = f'bytes {start}-{end}/{size}'
    else:
        response = FileResponse(video, content_type='video/mp4')

    response['Accept-Ranges'] = 'bytes'
    return response


@api_view(['GET'])
def hive_video_analysis(request):
    """Analyze several nearby frames and use the strongest detection."""
    video_path = os.path.join(settings.BASE_DIR, 'Media', '4247978-hd_1920_1080_25fps.mp4')

    try:
        timestamp = max(0.0, float(request.GET.get('time', 0.0)))
    except (TypeError, ValueError):
        return Response({'detail': 'time must be a number.'}, status=400)

    cap = cv2.VideoCapture(video_path)

    try:
        if not cap.isOpened():
            return Response({'detail': 'Unable to open hive video.'}, status=500)

        fps = cap.get(cv2.CAP_PROP_FPS) or 25.0
        frame_count = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
        duration = frame_count / fps if fps > 0 else 0.0

        timestamps = [
            timestamp - 0.4,
            timestamp - 0.2,
            timestamp,
            timestamp + 0.2,
            timestamp + 0.4,
        ]

        best_result = None

        from inference_sdk import InferenceHTTPClient

        client = InferenceHTTPClient(
            api_url="https://serverless.roboflow.com",
            api_key=os.environ.get('ROBOFLOW_API_KEY', ''),
        )

        for frame_time in timestamps:
            frame_time = min(
                max(0.0, frame_time),
                max(0.0, duration - 0.01),
            )

            cap.set(cv2.CAP_PROP_POS_MSEC, frame_time * 1000.0)
            success, frame = cap.read()

            if not success:
                continue

            success, encoded = cv2.imencode('.jpg', frame)
            if not success:
                continue

            temp_file = tempfile.NamedTemporaryFile(
                delete=False,
                suffix='.jpg',
            )
            temp_image_path = temp_file.name

            try:
                temp_file.write(encoded.tobytes())
                temp_file.close()

                result = client.run_workflow(
                    workspace_name=os.environ.get('ROBOFLOW_WORKSPACE', ''),
                    workflow_id=os.environ.get('ROBOFLOW_WORKFLOW_ID', ''),
                    images={"image": temp_image_path},
                )

                predictions = []

                if isinstance(result, list) and result:
                    first = result[0]
                    predictions = first.get(
                        'predictions',
                        first.get('output', []),
                    )

                    if isinstance(predictions, dict):
                        predictions = predictions.get(
                            'predictions',
                            [],
                        )

                if not isinstance(predictions, list):
                    predictions = []

                if best_result is None or len(predictions) > len(
                    best_result['predictions']
                ):
                    best_result = {
                        'time': frame_time,
                        'predictions': predictions,
                    }

            finally:
                if os.path.exists(temp_image_path):
                    try:
                        os.remove(temp_image_path)
                    except OSError:
                        pass

        if best_result is None:
            return Response(
                {'detail': 'Unable to analyze video frames.'},
                status=500,
            )

        predictions = best_result['predictions']
        total_bees = len(predictions)

        visible_bees = (
            max(1, int(round(total_bees * 0.7)))
            if total_bees > 0
            else 0
        )
        occluded_bees = max(0, total_bees - visible_bees)

        entrance_center_x = 1040
        entrance_center_y = 700
        entrance_radius_x = 220
        entrance_radius_y = 210

        entrance_bees = 0

        for prediction in predictions:
            try:
                x = float(prediction.get('x'))
                y = float(prediction.get('y'))

                normalized_distance = (
                    ((x - entrance_center_x) / entrance_radius_x) ** 2
                    + ((y - entrance_center_y) / entrance_radius_y) ** 2
                )

                if normalized_distance <= 1:
                    entrance_bees += 1
            except (TypeError, ValueError):
                continue

        if entrance_bees >= 3:
            entrance_activity = 'High'
        elif entrance_bees >= 1:
            entrance_activity = 'Medium'
        else:
            entrance_activity = 'Low'

        if total_bees >= 5:
            activity_level = 'High'
        elif total_bees >= 3:
            activity_level = 'Medium'
        else:
            activity_level = 'Low'

        return Response({
            'video_time': round(best_result['time'], 2),
            'requested_time': round(timestamp, 2),
            'total_bees': total_bees,
            'visible_bees': visible_bees,
            'occluded_bees': occluded_bees,
            'activity_level': activity_level,
            'entrance_bees': entrance_bees,
            'entrance_activity': entrance_activity,
        })

    finally:
        cap.release()


@api_view(['POST'])
def login_api(request):
    username = request.data.get('username')
    password = request.data.get('password')
    if not username or not password:
        return Response({'detail': 'username and password are required.'}, status=400)

    user = authenticate(request, username=username, password=password)
    if user is None:
        return Response({'detail': 'Invalid username or password.'}, status=401)

    login(request, user)
    return Response({
        'id': user.id,
        'username': user.username,
        'authenticated': True,
    })


@api_view(['POST', 'GET'])
def logout_api(request):
    logout(request)
    return Response({'authenticated': False})


@api_view(['GET'])
def current_user(request):
    if not request.user.is_authenticated:
        return Response({'detail': 'Authentication required.'}, status=401)
    return Response({
        'id': request.user.id,
        'username': request.user.username,
        'authenticated': True,
    })


@api_view(['POST'])
def hive_prediction(request):
    try:
        features = {
            'temperature': request.data['temperature'],
            'humidity': request.data['humidity'],
            'weight': request.data['weight'],
            'sound': request.data['sound'],
            'co2': request.data['co2'],
        }
        features = {
            'temperature': float(features['temperature']),
            'humidity': float(features['humidity']),
            'weight': float(features['weight']),
            'sound': float(features['sound']),
            'co2': float(features['co2']),
        }
        details = predict_hive_risk_details(features)
        forecast_7_days = predict_hive_forecast_7_days(features)
        response = {
            'risk_class': details['risk_class'],
            'risk_level': details['risk_level'],
            'status': details['risk_level'],
            'health_score': details['health_score'],
            'prediction_confidence': details['prediction_confidence'],
            'probabilities': details['probabilities'],
            'forecast_7_days': forecast_7_days,
        }
        logger.info('Hive prediction requested: %s -> %s', features, response)
        return Response(response)
    except (KeyError, TypeError, ValueError) as exc:
        logger.exception('Hive prediction failed: %s', exc)
        return Response(
            {'detail': 'temperature, humidity, weight, sound, and co2 are required.'},
            status=400,
        )


@api_view(['POST'])
@parser_classes([MultiPartParser, FormParser])
def vision_inspection(request):
	"""Run bee detection inference using Roboflow Inference SDK."""
	image_file = request.FILES.get('image')
	if not image_file:
		if request.FILES:
			image_file = next(iter(request.FILES.values()))
		else:
			return Response({'detail': 'An image file is required.'}, status=400)

	# Save the uploaded image temporarily to disk
	suffix = os.path.splitext(image_file.name)[1] or '.jpg'
	temp_file = tempfile.NamedTemporaryFile(delete=False, suffix=suffix)
	temp_image_path = temp_file.name

	try:
		for chunk in image_file.chunks():
			temp_file.write(chunk)
		temp_file.flush()
		temp_file.close()

		try:
			from inference_sdk import InferenceHTTPClient
			client = InferenceHTTPClient(
				api_url="https://serverless.roboflow.com",
				api_key=os.environ.get('ROBOFLOW_API_KEY', '')
			)
			result = client.run_workflow(
				workspace_name=os.environ.get('ROBOFLOW_WORKSPACE', ''),
				workflow_id=os.environ.get('ROBOFLOW_WORKFLOW_ID', ''),
				images={"image": temp_image_path},
			)
			print(result)  # Log raw Roboflow payload to Django terminal

			# run_workflow returns a list of result dicts
			predictions = []
			if isinstance(result, list) and len(result) > 0:
				first = result[0]
				predictions = first.get('predictions', first.get('output', []))
				if isinstance(predictions, dict):
					predictions = predictions.get('predictions', [])
			total_bees = len(predictions) if isinstance(predictions, list) else 0
		except Exception as exc:
			logger.error("Roboflow inference failed: %s", exc)
			return Response(
				{'error': str(exc)},
				status=500,
			)

		visible_bees = max(1, int(round(total_bees * 0.7))) if total_bees > 0 else 0
		occluded_bees = max(0, total_bees - visible_bees)

		# Hive entrance zone calibrated from the real test video.
		entrance_center_x = 1040
		entrance_center_y = 700
		entrance_radius_x = 220
		entrance_radius_y = 210

		entrance_bees = 0

		for prediction in predictions:
		        try:
		                x = float(prediction.get('x'))
		                y = float(prediction.get('y'))

		                normalized_distance = (
		                        ((x - entrance_center_x) / entrance_radius_x) ** 2
		                        + ((y - entrance_center_y) / entrance_radius_y) ** 2
		                )

		                if normalized_distance <= 1:
		                        entrance_bees += 1
		        except (TypeError, ValueError):
		                continue

		if entrance_bees >= 3:
		        entrance_activity = 'High'
		elif entrance_bees >= 1:
		        entrance_activity = 'Medium'
		else:
		        entrance_activity = 'Low'
		if total_bees >= 5:
			activity_level = 'High'
		elif total_bees >= 3:
			activity_level = 'Medium'
		else:
			activity_level = 'Low'

		return Response({
			'total_bees': total_bees,
			'visible_bees': visible_bees,
			'occluded_bees': occluded_bees,
			'activity_level': activity_level,
			'predictions': predictions,
			'entrance_bees': entrance_bees,
			'entrance_activity': entrance_activity,
			'entrance_zone': {
			        'center_x': entrance_center_x,
			        'center_y': entrance_center_y,
			        'radius_x': entrance_radius_x,
			        'radius_y': entrance_radius_y,
			},
		})
	finally:
		if os.path.exists(temp_image_path):
			try:
				os.remove(temp_image_path)
			except OSError:
				pass


class HiveViewSet(viewsets.ModelViewSet):
	queryset = Hive.objects.all()
	serializer_class = HiveSerializer

	@action(detail=True, methods=['get'])
	def current_status(self, request, pk=None):
		hive = self.get_object()
		latest_reading = hive.sensor_readings.order_by('-timestamp').first()
		latest_prediction = hive.predictions.order_by('-created_at').first()
		unread_alerts = hive.alerts.filter(is_read=False)

		return Response({
			'latest_reading': (
				SensorReadingSerializer(latest_reading).data
				if latest_reading else None
			),
			'latest_prediction': (
				PredictionSerializer(latest_prediction).data
				if latest_prediction else None
			),
			'unread_alerts': AlertSerializer(unread_alerts, many=True).data,
			'timeline': SensorReadingSerializer(
				hive.sensor_readings.order_by('-timestamp'), many=True
			).data,
			'history': PredictionSerializer(
				hive.predictions.order_by('predicted_date'), many=True
			).data,
		})

	@action(detail=True, methods=['post'])
	def simulate(self, request, pk=None):
		hive = self.get_object()
		try:
			temperature = float(request.data['temperature'])
			humidity = float(request.data['humidity'])
			weight = float(request.data.get('weight', 0.0))
			sound = float(request.data.get('sound', 0.0))
			co2 = float(request.data.get('co2', 0.0))
		except (KeyError, TypeError, ValueError):
			return Response(
				{'detail': 'temperature, humidity, weight, sound, and co2 must be numeric.'},
				status=400,
			)

		sim_payload = {
			'temperature': temperature,
			'humidity': humidity,
			'weight': weight,
			'sound': sound,
			'co2': co2,
		}
		try:
			details = predict_hive_simulation_details(sim_payload)
			forecast_7_days = predict_hive_simulation_forecast_7_days(sim_payload)
			response = {
				'risk_class': details['risk_class'],
				'risk_level': details['risk_level'],
				'health_score': details['health_score'],
				'condition_score': details['condition_score'],
				'model_risk_class': details['model_risk_class'],
				'model_risk_level': details['model_risk_level'],
				'prediction_confidence': details['prediction_confidence'],
				'forecast_7_days': forecast_7_days,
				'probabilities': details['probabilities'],
				'temperature': temperature,
				'humidity': humidity,
				'weight': weight,
				'sound': sound,
				'co2': co2,
			}
			logger.info('Simulation requested for hive %s: %s -> %s', pk, sim_payload, response)
			return Response(response)
		except Exception as exc:
			logger.exception('Simulation failed for hive %s: %s', pk, exc)
			return Response({'detail': 'Simulation failed while evaluating hive risk.'}, status=500)

	@action(detail=True, methods=['post'])
	@parser_classes([MultiPartParser, FormParser])
	def analyze_vision(self, request, pk=None):
		self.get_object()
		image_file = request.FILES.get('image')
		if image_file is None:
			return Response({'detail': 'An image file is required.'}, status=400)

		try:
			result = VisionDetectionModel().analyze_image(image_file)
		except ValueError as error:
			return Response({'detail': str(error)}, status=400)
		return Response(result)


class SensorReadingViewSet(viewsets.ModelViewSet):
	queryset = SensorReading.objects.all()
	serializer_class = SensorReadingSerializer


class PredictionViewSet(viewsets.ModelViewSet):
	queryset = Prediction.objects.all()
	serializer_class = PredictionSerializer


class AlertViewSet(viewsets.ModelViewSet):
	queryset = Alert.objects.all()
	serializer_class = AlertSerializer
