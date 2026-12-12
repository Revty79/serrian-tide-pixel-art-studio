"""Read one local picture and return only estimated posture landmarks."""

import json
from pathlib import Path
import sys


def detect(model, picture):
    import mediapipe as mp

    vision = mp.tasks.vision
    options = vision.PoseLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(
            model_asset_path=str(model), delegate=mp.tasks.BaseOptions.Delegate.CPU
        ),
        running_mode=vision.RunningMode.IMAGE,
        num_poses=2,
        min_pose_detection_confidence=0.5,
        min_pose_presence_confidence=0.5,
    )
    with vision.PoseLandmarker.create_from_options(options) as detector:
        result = detector.detect(mp.Image.create_from_file(str(picture)))
    if len(result.pose_landmarks) != 1 or len(result.pose_world_landmarks) != 1:
        return {"status": "multiple" if len(result.pose_landmarks) > 1 else "none"}
    return {
        "status": "detected",
        "marks": [
            [screen.x, screen.y, world.x, world.y, world.z,
             min(screen.visibility or 0, screen.presence or 0)]
            for screen, world in zip(result.pose_landmarks[0], result.pose_world_landmarks[0])
        ],
    }


if __name__ == "__main__":
    output = Path(sys.argv[2])
    model = Path(__file__).with_name("pose_landmarker_lite.task")
    try:
        report = detect(model, Path(sys.argv[1]))
    except (ImportError, OSError, RuntimeError, ValueError):
        report = {"status": "unavailable"}
    temporary = output.with_suffix(".tmp")
    temporary.write_text(json.dumps(report, allow_nan=False), encoding="utf-8")
    temporary.replace(output)
