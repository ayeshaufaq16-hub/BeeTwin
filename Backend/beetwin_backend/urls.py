"""
URL configuration for beetwin_backend project.

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/5.2/topics/http/urls/
Examples:
Function views
    1. Add an import:  from my_app import views
    2. Add a URL to urlpatterns:  path('', views.home, name='home')
Class-based views
    1. Add an import:  from other_app.views import Home
    2. Add a URL to urlpatterns:  path('', Home.as_view(), name='home')
Including another URLconf
    1. Import the include() function: from django.urls import include, path
    2. Add a URL to urlpatterns:  path('blog/', include('blog.urls'))
"""
from django.contrib import admin
from django.urls import include, path
from rest_framework.routers import DefaultRouter

from api.views import (
    AlertViewSet,
    HiveViewSet,
    PredictionViewSet,
    SensorReadingViewSet,
    current_user,
    hive_prediction,
    login_api,
    logout_api,
    vision_inspection,
    hive_video,
    hive_video_analysis,


)


router = DefaultRouter()
router.register('hives', HiveViewSet, basename='hive')
router.register('sensor-readings', SensorReadingViewSet, basename='sensor-reading')
router.register('predictions', PredictionViewSet, basename='prediction')
router.register('alerts', AlertViewSet, basename='alert')

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/login/', login_api, name='login-api'),
    path('api/logout/', logout_api, name='logout-api'),
    path('api/me/', current_user, name='current-user'),
    path('api/hive-prediction/', hive_prediction, name='hive-prediction'),
    path('api/vision-inspection/', vision_inspection, name='vision-inspection'),
    path('api/hive-video/', hive_video, name='hive-video'),
    path('api/hive-video-analysis/', hive_video_analysis, name='hive-video-analysis'),
    path('api/', include(router.urls)),
]
