import requests
import cv2

VIDEO = "Media/4247978-hd_1920_1080_25fps.mp4"
API_URL = "http://127.0.0.1:8000/api/vision-inspection/"

CENTER = (1040, 700)

OUTER_RX = 220
OUTER_RY = 210

INNER_RX = 165
INNER_RY = 155

START_TIME = 10
END_TIME = 20
INTERVAL = 0.25

# A detection must remain in the entrance region
# for consecutive samples before it contributes
PERSISTENCE_REQUIRED = 2


def in_ellipse(point, rx, ry):
    x, y = point
    cx, cy = CENTER

    value = (
        ((x - cx) / rx) ** 2
        + ((y - cy) / ry) ** 2
    )

    return value <= 1.0


def detect_bees(frame):
    path = "/tmp/activity_frame.jpg"
    cv2.imwrite(path, frame)

    with open(path, "rb") as image_file:
        response = requests.post(
            API_URL,
            files={
                "image": (
                    "activity_frame.jpg",
                    image_file,
                    "image/jpeg",
                )
            },
            timeout=60,
        )

    response.raise_for_status()

    data = response.json()

    return [
        (
            float(p["x"]),
            float(p["y"])
        )
        for p in data.get("predictions", [])
    ]


cap = cv2.VideoCapture(VIDEO)

if not cap.isOpened():
    raise RuntimeError("Could not open video.")

previous_inner = 0
previous_outer = 0

persistent_frames = 0
activity_events = 0

print("=" * 70)
print("BeeTwin Entrance Activity Test")
print("=" * 70)
print(f"Range: {START_TIME}s - {END_TIME}s")
print(f"Sampling: every {INTERVAL}s")
print(f"Entrance center: {CENTER}")
print("=" * 70)

current_time = START_TIME

while current_time <= END_TIME:

    cap.set(
        cv2.CAP_PROP_POS_MSEC,
        current_time * 1000
    )

    ok, frame = cap.read()

    if not ok:
        current_time += INTERVAL
        continue

    try:
        detections = detect_bees(frame)

        inner = 0
        outer = 0

        for point in detections:

            if in_ellipse(
                point,
                INNER_RX,
                INNER_RY
            ):
                inner += 1

            elif in_ellipse(
                point,
                OUTER_RX,
                OUTER_RY
            ):
                outer += 1

        # Detect sustained entrance activity.
        if inner > 0 or outer > 0:
            persistent_frames += 1
        else:
            persistent_frames = 0

        if persistent_frames == PERSISTENCE_REQUIRED:
            activity_events += 1

        activity = (
            "HIGH"
            if inner >= 3
            else "MEDIUM"
            if inner >= 1 or outer >= 2
            else "LOW"
        )

        print(
            f"{current_time:4.2f}s | "
            f"Total: {len(detections):2} | "
            f"Inner: {inner:2} | "
            f"Transition: {outer:2} | "
            f"Activity: {activity:6} | "
            f"Persistent: {persistent_frames}"
        )

        previous_inner = inner
        previous_outer = outer

    except Exception as e:
        print(
            f"{current_time:4.2f}s | ERROR: {e}"
        )

    current_time += INTERVAL

cap.release()

print("=" * 70)
print("Entrance activity test finished.")
print(f"Sustained activity events: {activity_events}")
print("=" * 70)
