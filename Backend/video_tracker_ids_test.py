import math
import requests
import cv2

VIDEO = "Media/4247978-hd_1920_1080_25fps.mp4"
API_URL = "http://127.0.0.1:8000/api/vision-inspection/"

# Confirmed hive entrance zone
ENTRANCE_CENTER = (1040, 700)
ENTRANCE_RX = 220
ENTRANCE_RY = 210

START_TIME = 10
END_TIME = 20
INTERVAL = 0.5

# Maximum movement allowed between two samples for the same bee
MAX_MATCH_DISTANCE = 140

# Keep a track alive for this many missed samples
MAX_MISSED = 2


def inside_entrance(point):
    x, y = point
    cx, cy = ENTRANCE_CENTER

    value = (
        ((x - cx) / ENTRANCE_RX) ** 2
        + ((y - cy) / ENTRANCE_RY) ** 2
    )

    return value <= 1.0


def detect_bees(frame):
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
        detections.append({
            "center": (
                float(prediction["x"]),
                float(prediction["y"]),
            ),
            "confidence": float(
                prediction.get("confidence", 0)
            ),
        })

    return detections


def distance(point_a, point_b):
    return math.sqrt(
        (point_a[0] - point_b[0]) ** 2
        + (point_a[1] - point_b[1]) ** 2
    )


tracks = {}
next_id = 1

cap = cv2.VideoCapture(VIDEO)

if not cap.isOpened():
    raise RuntimeError("Could not open video.")

print("=" * 70)
print("BeeTwin Bee ID Tracking Test")
print("=" * 70)
print(f"Video: {VIDEO}")
print(f"Test range: {START_TIME}s - {END_TIME}s")
print(f"Sampling: every {INTERVAL}s")
print(f"Entrance center: {ENTRANCE_CENTER}")
print(f"Entrance size: {ENTRANCE_RX} x {ENTRANCE_RY}")
print("=" * 70)

current_time = START_TIME

while current_time <= END_TIME:

    cap.set(cv2.CAP_PROP_POS_MSEC, current_time * 1000)
    ok, frame = cap.read()

    if not ok:
        print(f"{current_time:.1f}s | Could not read frame")
        current_time += INTERVAL
        continue

    try:
        detections = detect_bees(frame)

        unmatched_detections = set(range(len(detections)))
        assignments = {}

        # Match existing tracks to the closest detection
        candidates = []

        for track_id, track in tracks.items():
            for index, detection in enumerate(detections):
                if index not in unmatched_detections:
                    continue

                dist = distance(
                    track["center"],
                    detection["center"],
                )

                if dist <= MAX_MATCH_DISTANCE:
                    candidates.append(
                        (dist, track_id, index)
                    )

        candidates.sort()

        used_tracks = set()

        for dist, track_id, index in candidates:
            if track_id in used_tracks:
                continue

            if index not in unmatched_detections:
                continue

            assignments[index] = track_id
            unmatched_detections.remove(index)
            used_tracks.add(track_id)

        # Create new tracks for unmatched detections
        for index in unmatched_detections:
            assignments[index] = next_id

            tracks[next_id] = {
                "center": detections[index]["center"],
                "inside": inside_entrance(
                    detections[index]["center"]
                ),
                "missed": 0,
            }

            next_id += 1

        events = []

        # Update tracks
        for index, track_id in assignments.items():

            detection = detections[index]
            new_center = detection["center"]
            new_inside = inside_entrance(new_center)

            old_inside = tracks[track_id]["inside"]

            if not old_inside and new_inside:
                events.append(
                    f"Bee {track_id} ENTERED"
                )

            elif old_inside and not new_inside:
                events.append(
                    f"Bee {track_id} EXITED"
                )

            tracks[track_id]["center"] = new_center
            tracks[track_id]["inside"] = new_inside
            tracks[track_id]["missed"] = 0

        # Increase missed count for tracks not detected
        assigned_track_ids = set(assignments.values())

        for track_id in list(tracks.keys()):
            if track_id not in assigned_track_ids:
                tracks[track_id]["missed"] += 1

                if tracks[track_id]["missed"] > MAX_MISSED:
                    del tracks[track_id]

        inside_count = sum(
            1
            for track in tracks.values()
            if track["inside"]
        )

        print(
            f"{current_time:4.1f}s | "
            f"Detections: {len(detections):2} | "
            f"Active IDs: {len(tracks):2} | "
            f"Inside: {inside_count:2}"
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
print("Bee ID tracking test finished.")
print("=" * 70)
