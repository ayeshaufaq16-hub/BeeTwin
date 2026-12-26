<p align="center">
  <img src="docs/logo.png" width="130" alt="BeeTwin logo">
</p>

<h1 align="center">BeeTwin</h1>

<p align="center"><b>An AI-powered digital twin prototype for beehive monitoring</b></p>

<p align="center">Final Year Project · Group 14 · University of South Asia</p>

<p align="center">
  <img src="docs/laptop.png" width="720" alt="BeeTwin analytics dashboard on a laptop">
</p>

## About

Checking a beehive usually means wearing a protective suit, travelling to the hive and opening it, which disturbs the bees. BeeTwin gives each hive a virtual copy that can be viewed on a phone or computer. A beekeeper can see the hive's condition and test "what if" changes without touching the real hive.

## Group members

- **Ayesha Ufaq**
- **Kanwal Zahra**
- **Rida Akram**

## Features

- **3D digital twin** of the hive with its temperature, humidity, weight, sound and CO₂
- **What-if simulation** that returns a new health score, a risk level and a 7-day outlook
- **Bee detection** on a recorded hive video, turned into Low, Medium or High activity
- **Dashboard, analytics, predictions, alerts and reports** for 20 demo hives
- **One Flutter codebase** for web, iPhone and Android

<p align="center">
  <img src="docs/digital-twin.png" height="380" alt="3D digital twin of a hive">
  <img src="docs/phone-home.png" height="380" alt="Hive overview on a phone">
  <img src="docs/phone-forecast.png" height="380" alt="7-day outlook on a phone">
</p>

<p align="center">
  <img src="docs/reports.png" width="720" alt="Hive health report">
</p>

## How it works

```mermaid
flowchart LR
    A[Flutter app<br>web and phone] <--> B[Django REST API]
    B <--> C[(MySQL)]
    B --> D[XGBoost<br>hive health model]
    B --> E[Roboflow<br>bee detector]
    S[Hive sensors<br>planned] -.-> B
```

The simulation score combines the health model (35%) with rules for the five hive conditions (65%).

## Technology

| Part | Tools |
|---|---|
| App | Flutter, Dart |
| Backend | Python, Django REST Framework |
| Database | MySQL |
| AI | XGBoost, scikit-learn, OpenCV, Roboflow |

## Project structure

```text
Backend/         Django API, simulation logic and trained model files
FrontEnd/        Flutter app for web, iPhone and Android
ModelTraining/   Notebook used to explore the data and train the model
docs/            Images used on this page
```

## Run it locally

You need Python 3.12, Flutter and MySQL.

**1. Create the database**

```sql
CREATE DATABASE beetwin CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

**2. Start the backend**

```bash
cd Backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # then fill in your own values
set -a; source .env; set +a
python manage.py migrate
python seed.py              # creates demo data and replaces existing hive data
python manage.py runserver
```

**3. Start the app**

```bash
cd FrontEnd
flutter pub get
flutter run -d chrome
```

Bee detection needs your own Roboflow key, workspace and workflow in `.env`, and a hive video in `Backend/Media/`. No keys or passwords are stored in this repository.

## Current status

BeeTwin is a working prototype.

- The demo readings are simulated. The API can receive sensor readings, but no physical hive is connected yet.
- The hive health model was trained on data from 44 hives and needs more data before real use.
- The simulation ranges are prototype settings, not fixed biological limits.
- Some analytics charts use sample values.

**Next steps:** connect a sensor kit, run a pilot with local beekeepers and retrain the model on local data.

## Data and credits

- Hive sensor data: Zhu Y. et al. (2024), [MSPB, version 1.1](https://doi.org/10.5281/zenodo.11398835), CC BY-NC 4.0. The raw data is not included here.
- Bee detection: a pre-trained model using the [Honey Bee dataset](https://universe.roboflow.com/yolov8-xcnbl/honey-bee-k90p8) on Roboflow Universe, CC BY 4.0.
- 3D hive: ["Beehive box"](https://sketchfab.com/3d-models/beehive-box-79e7f4b1d2db4e72bb51c804683da6bd) by [blenderboom](https://sketchfab.com/blenderboom), [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/).
