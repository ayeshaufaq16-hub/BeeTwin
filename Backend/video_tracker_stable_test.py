import math
import requests
import cv2

VIDEO = "Media/4247978-hd_1920_1080_25fps.mp4"
API_URL = "http://127.0.0.1:8000/api/vision-inspection/"

# Confirmed entrance zone
ENTRANCE_CENTER = (1040, 700)
ENTRANCE_RX = 220
ENTRANCE_RY = 210

START_TIME = 10
END_TIME = 20
INTERVAL = 0.5

# Tracking settings
MAX_MATCH_DISTANCE = 180
MAX_MISSED = 4


def distance(a, b):
    return math.sqrt(
        (a[0] - b[0]) ** 2 +
        (a[1] - b[1]) ** 2
    )


def inside_entrance(point):
    x, y = point
    cx, cy = ENTRANCE_CENTER

    value = (
        ((x - cx) / ENTRANCE_RX) ** 2 +
        ((y - cy) / ENTRANCE_RY) ** 2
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


def find_best_matches(tracks, detections):
    candidates = []

    for track_id, track in tracks.items():
        for detection_index, detection in enumerate(detections):

            dist = distance(
                track["center"],
                detection["center"]
            )

            if dist <= MAX_MATCH_DISTANCE:
                candidates.append(
                    (dist, track_id, detection_index)
                )

    # Closest pairs get matched first.
    candidates.sort(key=lambda item: item[0])

    matched_tracks = set()
    matched_detections = set()
    matches = []

    for dist, track_id, detection_index in candidates:

        if track_id in matched_tracks:
            continue

        if detection_index in matched_detections:
            continue

        matches.append(
            (track_id, detection_index, dist)
        )

        matched_tracks.add(track_id)
        matched_detections.add(detection_index)

    return matches, matched_tracks, matched_detections


tracks = {}
next_id = 1

cap = cv2.VideoCapture(VIDEO)

if not cap.isOpened():
    raise RuntimeError("Could not open video.")

print("=" * 70)
print("BeeTwin Stable Bee Tracking Test")
print("=" * 70)
print(f"Video: {VIDEO}")
print(f"Test range: {START_TIME}s - {END_TIME}s")
print(f"Sampling: every {INTERVAL}s")
print(f"Entrance: {ENTRANCE_CENTER}")
print(f"Entrance size: {ENTRANCE_RX} x {ENTRANCE_RY}")
print(f"Maximum match distance: {MAX_MATCH_DISTANCE}px")
print(f"Maximum missed samples: {MAX_MISSED}")
print("=" * 70)

current_time = START_TIME

while current_time <= END_TIME:

    cap.set(
        cv2.CAP_PROP_POS_MSEC,
        current_time * 1000
    )

    ok, frame = cap.read()

    if not ok:
        print(
            f"{current_time:4.1f}s | Could not read frame"
        )
        current_time += INTERVAL
        continue

    try:

        detections = detect_bees(frame)

        matches, matched_tracks, matched_detections = (
            find_best_matches(tracks, detections)
        )

        events = []

        # Update matched tracks
        for track_id, detection_index, match_distance in matches:

            detection = detections[detection_index]

            old_inside = tracks[track_id]["inside"]
            new_inside = inside_entrance(
                detection["center"]
            )

            if not old_inside and new_inside:
                events.append(
                    f"Bee {track_id} ENTERED"
                )

            elif old_inside and not new_inside:
                events.append(
                    f"Bee {track_id} EXITED"
                )

            tracks[track_id]["previous_center"] = (
                tracks[track_id]["center"]
            )

            tracks[track_id]["center"] = (
                detection["center"]
            )

            tracks[track_id]["inside"] = new_inside
            tracks[track_id]["missed"] = 0

        # Mark unmatched existing tracks as temporarily missing
        for track_id in list(tracks.keys()):

            if track_id not in matched_tracks:

                tracks[track_id]["missed"] += 1

                if tracks[track_id]["missed"] > MAX_MISSED:
                    del tracks[track_id]

        # Create IDs only for genuinely unmatched detections
        for detection_index, detection in enumerate(detections):

            if detection_index in matched_detections:
                continue

            track_id = next_id
            next_id += 1

            tracks[track_id] = {
                "center": detection["center"],
                "previous_center": detection["center"],
                "inside": inside_entrance(
                    detection["center"]
                ),
                "missed": 0,
            }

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
print("Stable bee tracking test finished.")
print("=" * 70)
