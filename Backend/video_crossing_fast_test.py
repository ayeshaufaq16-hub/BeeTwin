import math
import requests
import cv2

VIDEO = "Media/4247978-hd_1920_1080_25fps.mp4"
API_URL = "http://127.0.0.1:8000/api/vision-inspection/"

# Confirmed entrance center
CENTER = (1040, 700)

# Outer and inner entrance zones
OUTER_RX = 220
OUTER_RY = 210

INNER_RX = 165
INNER_RY = 155

START_TIME = 10
END_TIME = 15
INTERVAL = 0.25

MAX_MATCH_DISTANCE = 180
MAX_MISSED = 4


def ellipse_value(point, rx, ry):
    x, y = point
    cx, cy = CENTER

    return (
        ((x - cx) / rx) ** 2
        + ((y - cy) / ry) ** 2
    )


def zone(point):
    outer = ellipse_value(
        point,
        OUTER_RX,
        OUTER_RY
    )

    inner = ellipse_value(
        point,
        INNER_RX,
        INNER_RY
    )

    if inner <= 1:
        return "INNER"

    if outer <= 1:
        return "TRANSITION"

    return "OUTSIDE"


def distance(a, b):
    return math.sqrt(
        (a[0] - b[0]) ** 2 +
        (a[1] - b[1]) ** 2
    )


def detect_bees(frame):
    image_path = "/tmp/crossing_frame.jpg"
    cv2.imwrite(image_path, frame)

    with open(image_path, "rb") as image_file:
        response = requests.post(
            API_URL,
            files={
                "image": (
                    "crossing_frame.jpg",
                    image_file,
                    "image/jpeg"
                )
            },
            timeout=60,
        )

    response.raise_for_status()

    data = response.json()

    detections = []

    for prediction in data.get("predictions", []):
        detections.append({
            "center": (
                float(prediction["x"]),
                float(prediction["y"])
            ),
            "confidence": float(
                prediction.get("confidence", 0)
            )
        })

    return detections


tracks = {}
next_id = 1

entered_count = 0
exited_count = 0

cap = cv2.VideoCapture(VIDEO)

if not cap.isOpened():
    raise RuntimeError("Could not open video.")

print("=" * 70)
print("BeeTwin Entrance Crossing Test")
print("=" * 70)
print(f"Video: {VIDEO}")
print(f"Range: {START_TIME}s - {END_TIME}s")
print(f"Sampling: every {INTERVAL}s")
print(f"Center: {CENTER}")
print(f"Outer zone: {OUTER_RX} x {OUTER_RY}")
print(f"Inner zone: {INNER_RX} x {INNER_RY}")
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

        candidates = []

        for track_id, track in tracks.items():
            for detection_index, detection in enumerate(detections):

                dist = distance(
                    track["center"],
                    detection["center"]
                )

                if dist <= MAX_MATCH_DISTANCE:
                    candidates.append(
                        (
                            dist,
                            track_id,
                            detection_index
                        )
                    )

        candidates.sort()

        matched_tracks = set()
        matched_detections = set()
        matches = []

        for dist, track_id, detection_index in candidates:

            if track_id in matched_tracks:
                continue

            if detection_index in matched_detections:
                continue

            matches.append(
                (
                    track_id,
                    detection_index
                )
            )

            matched_tracks.add(track_id)
            matched_detections.add(detection_index)

        events = []

        # Update matched bees
        for track_id, detection_index in matches:

            detection = detections[detection_index]
            new_center = detection["center"]

            previous_zone = tracks[track_id]["zone"]
            current_zone = zone(new_center)

            # Outside/transition -> inner = entering
            if (
                previous_zone in ("OUTSIDE", "TRANSITION")
                and current_zone == "INNER"
            ):
                if tracks[track_id]["direction"] != "ENTERED":
                    entered_count += 1
                    events.append(
                        f"Bee {track_id} ENTERED"
                    )

                    tracks[track_id]["direction"] = "ENTERED"

            # Inner -> transition/outside = leaving
            elif (
                previous_zone == "INNER"
                and current_zone in ("TRANSITION", "OUTSIDE")
            ):
                if tracks[track_id]["direction"] == "ENTERED":
                    exited_count += 1
                    events.append(
                        f"Bee {track_id} EXITED"
                    )

                    tracks[track_id]["direction"] = "EXITED"

            tracks[track_id]["center"] = new_center
            tracks[track_id]["zone"] = current_zone
            tracks[track_id]["missed"] = 0

        # Missing existing tracks
        for track_id in list(tracks.keys()):

            if track_id not in matched_tracks:

                tracks[track_id]["missed"] += 1

                if tracks[track_id]["missed"] > MAX_MISSED:
                    del tracks[track_id]

        # New tracks
        for detection_index, detection in enumerate(detections):

            if detection_index in matched_detections:
                continue

            track_id = next_id
            next_id += 1

            current_zone = zone(
                detection["center"]
            )

            tracks[track_id] = {
                "center": detection["center"],
                "zone": current_zone,
                "direction": None,
                "missed": 0,
            }

        inside_count = sum(
            1
            for track in tracks.values()
            if track["zone"] == "INNER"
        )

        transition_count = sum(
            1
            for track in tracks.values()
            if track["zone"] == "TRANSITION"
        )

        print(
            f"{current_time:4.1f}s | "
            f"Detections: {len(detections):2} | "
            f"Active: {len(tracks):2} | "
            f"Inner: {inside_count:2} | "
            f"Transition: {transition_count:2} | "
            f"Entered: {entered_count:2} | "
            f"Exited: {exited_count:2}"
        )

        for event in events:
            print(f"          >>> {event}")

    except Exception as e:
        print(
            f"{current_time:4.1f}s | ERROR: {e}"
        )

    current_time += INTERVAL

cap.release()

print("=" * 70)
print("Entrance crossing test finished.")
print(f"Total entered: {entered_count}")
print(f"Total exited: {exited_count}")
print("=" * 70)
