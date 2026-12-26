import math
import requests
import cv2

VIDEO = "Media/4247978-hd_1920_1080_25fps.mp4"
API_URL = "http://127.0.0.1:8000/api/vision-inspection/"

# Hive entrance
ENTRANCE_CENTER = (1040, 750)
ENTRANCE_RADIUS = 175

# Test only 10 seconds of video
START_TIME = 10
END_TIME = 20

# One Roboflow request every 0.5 seconds
INTERVAL = 0.5


def distance(point_a, point_b):
    return math.sqrt(
        (point_a[0] - point_b[0]) ** 2
        + (point_a[1] - point_b[1]) ** 2
    )


def inside_entrance(point):
    return distance(point, ENTRANCE_CENTER) <= ENTRANCE_RADIUS


def detect_bees(frame, timestamp):
    image_path = "/tmp/tracker_frame.jpg"
    cv2.imwrite(image_path, frame)

    with open(image_path, "rb") as image_file:
        response = requests.post(
            API_URL,
            files={
                "image": (
                    "tracker_frame.jpg",
                    image_file,
                    "image/jpeg",
                )
            },
            timeout=60,
        )

    response.raise_for_status()
    data = response.json()

    detections = []

    for prediction in data.get("predictions", []):
        x = float(prediction["x"])
        y = float(prediction["y"])

        detections.append({
            "center": (x, y),
            "inside": inside_entrance((x, y)),
            "confidence": float(prediction.get("confidence", 0)),
        })

    return detections


cap = cv2.VideoCapture(VIDEO)

if not cap.isOpened():
    raise RuntimeError("Could not open video.")

print("=" * 60)
print("BeeTwin Video Tracker Test")
print("=" * 60)
print(f"Video: {VIDEO}")
print(f"Test range: {START_TIME}s - {END_TIME}s")
print(f"Sampling: every {INTERVAL}s")
print(f"Entrance: {ENTRANCE_CENTER}")
print(f"Radius: {ENTRANCE_RADIUS}px")
print("=" * 60)

current_time = START_TIME

while current_time <= END_TIME:
    cap.set(cv2.CAP_PROP_POS_MSEC, current_time * 1000)

    ok, frame = cap.read()

    if not ok:
        print(f"{current_time:.1f}s | Could not read frame")
        current_time += INTERVAL
        continue

    try:
        detections = detect_bees(frame, current_time)

        inside = sum(1 for d in detections if d["inside"])
        outside = len(detections) - inside

        print(
            f"{current_time:4.1f}s | "
            f"Bees: {len(detections):2} | "
            f"Inside zone: {inside:2} | "
            f"Outside: {outside:2}"
        )

    except Exception as e:
        print(f"{current_time:4.1f}s | ERROR: {e}")

    current_time += INTERVAL

cap.release()

print("=" * 60)
print("Tracking test finished.")
print("=" * 60)
