<div align="center">

# Innerwall
### Insider Threat Detection & Behavioral Analytics

**A research prototype combining endpoint telemetry, behavioral feature engineering, hybrid machine learning, explainable predictions, and a Flutter dashboard.**

[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
![Python](https://img.shields.io/badge/Python-ML%20%26%20APIs-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/API-FastAPI-009688?logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Dashboard-Flutter-02569B?logo=flutter&logoColor=white)
![MongoDB](https://img.shields.io/badge/Storage-MongoDB-47A248?logo=mongodb&logoColor=white)

</div>

> **Project status:** Prototype / academic project. It is not a turnkey, production-ready employee-monitoring product. The components require local configuration, model artifacts, and an intentional integration step before they form a continuous end-to-end pipeline.

---

## What it does

Innerwall explores how organizational activity signals can be transformed into interpretable behavioral risk indicators. The repository brings together:

- **Endpoint telemetry** for selected logon, device, browser, email, and file activity.
- **MongoDB-backed collection and aggregation** for raw event records and user-level features.
- **An ML research pipeline** for data preparation, Isolation Forest anomaly detection, and XGBoost classification.
- **Explainable inference** that returns a risk score, anomaly score, verdict, and SHAP-based feature explanations.
- **An authenticated API and Flutter dashboard** for viewing aggregated employee information and stored prediction history.

## System overview

```mermaid
flowchart LR
    subgraph Endpoint["Endpoint collection"]
        Agent["Python tracker<br/>(Windows-oriented)"]
        Offline["Local offline queue"]
    end

    subgraph Data["MongoDB data layer"]
        Raw[("Raw event collections")]
        Aggregator["Feature aggregator"]
        Aggregate[("Aggregated features")]
        Predictions[("Prediction history")]
        Accounts[("Application accounts")]
    end

    subgraph ML["ML research & inference"]
        Dataset["CERT / prepared data"]
        ETL["Preprocessing & feature engineering"]
        Models["Isolation Forest + XGBoost"]
        Explain["FastAPI inference + SHAP"]
    end

    subgraph App["Application"]
        API["FastAPI data API<br/>JWT authentication"]
        UI["Flutter dashboard"]
    end

    Agent -->|"events when connected"| Raw
    Agent -->|"when offline"| Offline
    Offline -->|"sync on reconnect"| Raw
    Raw --> Aggregator --> Aggregate
    Dataset --> ETL --> Models --> Explain
    Aggregate --> API
    Predictions --> API
    Accounts --> API
    API <--> UI
    Explain -. "prediction persistence / handoff<br/>is not automated in this repository" .-> Predictions
```

### Important integration boundary

The tracker and aggregator use MongoDB. Separately, the model inference service accepts a feature document and returns a prediction. The dashboard API reads prediction history from the `PRED_DB` MongoDB database, but the inference endpoint does **not** write its results into that database. Connecting inference output to prediction storage is therefore a deployment/integration task, not an already-working automatic stage.

## Repository map

| Component | Purpose | Useful entry points |
|---|---|---|
| [`innerwall_tracker/`](innerwall_tracker/README.md) | Endpoint activity collection and batch feature aggregation | [`Tracker/innerwall.py`](innerwall_tracker/Tracker/innerwall.py), [`Aggregator/aggregator.py`](innerwall_tracker/Aggregator/aggregator.py) |
| [`innerwall_apis/`](innerwall_apis/README.md) | MongoDB-backed FastAPI service, registration/login, JWT-protected employee and prediction reads | [`api_server.py`](innerwall_apis/api_server.py) |
| [`innerwall_insider_threat_detection_ai-main/`](innerwall_insider_threat_detection_ai-main/README.md) | Dataset transformation, notebooks, model training, hybrid inference, and explainability | `data_transformation_and_preprocessing/`, `model_training_and_evaluation/`, `inference/`, `deployment/` |
| [`innerwall_frontend-main/`](innerwall_frontend-main/README.md) | Flutter web/mobile dashboard, authentication screens, employee views, and insights | `lib/main.dart`, `lib/service/api_service.dart` |
| `Final Project Report Innerwall.docx` | Project report | Root directory |

## Technologies

| Area | Technologies |
|---|---|
| Endpoint collection | Python, `psutil`, `pymongo`, `watchdog`, optional Windows `pywin32`, `cryptography` |
| Storage and data preparation | MongoDB, pandas, Parquet/PyArrow, DuckDB |
| Machine learning | scikit-learn Isolation Forest, XGBoost, SHAP |
| HTTP services | FastAPI, Uvicorn, JWT, bcrypt |
| Dashboard | Flutter / Dart, `http`, `fl_chart`, Material 3 |

## Getting started

### Prerequisites

- Python and pip for the backend, tracker, and ML components.
- A MongoDB deployment for the tracker, aggregator, and dashboard API.
- Flutter SDK matching the Dart constraint in [`pubspec.yaml`](innerwall_frontend-main/pubspec.yaml) to run the dashboard.
- For model inference: trained model files at the expected paths (see [Model artifacts](#model-artifacts)).
- For the ML notebooks: the relevant dataset files, which are not included in this repository.

### 1. Configure MongoDB and secrets

Create local environment files from the provided templates:

```bash
cp innerwall_apis/.env.example innerwall_apis/.env
cp innerwall_tracker/.env.example innerwall_tracker/.env
```

Fill in your own MongoDB connection string and database names. In `innerwall_apis/.env`, generate a unique, long `SECRET_KEY`. Keep real credentials out of source control; `.env` files are ignored. Never use the example values in a deployment.

The tracker uses `MONGO_URI` and `MONGO_DBNAME`; the aggregator uses `MONGO_URI`, `RAW_DB`, and `AGG_DB`. The API uses `MONGO_URI`, `RAW_DB_NAME`, `AGG_DB_NAME`, `PRED_DB_NAME`, `USER_DB_NAME`, and `SECRET_KEY`. See each component README and `.env.example` for the complete variable list.

### 2. Start the dashboard data API

```bash
cd innerwall_apis
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
uvicorn api_server:app --reload --host 127.0.0.1 --port 8000
```

Interactive API documentation is available at `http://127.0.0.1:8000/docs`.

### 3. Run the Flutter dashboard

In another terminal:

```bash
cd innerwall_frontend-main
flutter pub get
flutter run -d chrome
```

The API client currently targets `http://127.0.0.1:8000` in [`api_service.dart`](innerwall_frontend-main/lib/service/api_service.dart). For a physical device or a deployed environment, configure the client to use a reachable API host and HTTPS as appropriate.

### 4. Run collection and aggregation (optional)

The tracker is intended for Windows endpoints; optional Windows integrations are disabled when their libraries or applications are unavailable. Review the collection behavior and obtain appropriate authorization and consent before running it.

```bash
cd innerwall_tracker
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cd Tracker
python innerwall.py
```

Run the aggregator separately, after raw event data is available:

```bash
cd innerwall_tracker/Aggregator
python aggregator.py
```

The tracker can save events in its local `Tracker/offline_logs/` folder while MongoDB is unavailable and attempts to upload them when connectivity returns. The folder is gitignored because it may contain sensitive records.

### 5. Run the model inference API (optional)

Install the inference dependencies and ensure the model files exist as described below. From the repository root:

```bash
python -m venv .venv-ml
source .venv-ml/bin/activate
pip install -r innerwall_insider_threat_detection_ai-main/deployment/requirements.txt
cd innerwall_insider_threat_detection_ai-main
PYTHONPATH=deployment python -m uvicorn deployment.server:app --host 127.0.0.1 --port 8001
```

The inference API listens on port `8001` in this example to avoid colliding with the dashboard data API on `8000`. Check `GET /` for service/model status and `POST /analyze` for inference. Its request must include the complete numeric feature set expected by the trained models; missing model features produce an inference error. This endpoint is separate from the Flutter app's configured data API.

## Machine-learning workflow

The AI subproject contains an exploratory/research workflow:

1. **Ingest and compress:** convert source CSV files to Parquet.
2. **Load and query:** build DuckDB datasets from the prepared files.
3. **Aggregate features:** derive user-level features from event tables.
4. **Prepare training data:** run unsupervised and supervised preprocessing/labeling notebooks.
5. **Train and evaluate:** train an Isolation Forest and an XGBoost classifier; inspect threshold and evaluation notebooks.
6. **Infer and explain:** calculate an anomaly signal, pass features to the classifier, and return a risk decision with SHAP-derived feature contributions.

The inference implementation in [`inference_with_XAI_package.py`](innerwall_insider_threat_detection_ai-main/deployment/inference_with_XAI_package.py) currently uses a configured classifier threshold of `0.3207`. This is a project setting, not a universally valid operational threshold. Re-evaluate calibration and error costs for any new dataset or environment.

### Model artifacts

The inference server expects these files relative to the AI project directory:

```text
innerwall_insider_threat_detection_ai-main/
└── models/
    ├── unsupervised/
    │   └── iforest_model.pkl
    └── supervised/
        └── XGBClassifier_model.pkl
```

Model files and datasets are not committed. Prepare compatible artifacts using the training workflow, then place them at these paths or update the paths in `deployment/server.py`. Only load pickle files from a trusted source.

### Dataset

The AI project documentation refers to the CMU CERT Insider Threat Test Dataset. Dataset files are not included here; obtain them from the [CMU Software Engineering Institute CERT dataset page](https://kilthub.cmu.edu/articles/dataset/Insider_Threat_Test_Dataset/12841247) and check the dataset's own terms and license before use. Dataset rights are separate from this repository's software license.

## API reference

### Dashboard data API (`innerwall_apis`)

| Method | Route | Authentication | Purpose |
|---|---|---|---|
| `POST` | `/auth/register` | No | Register with email and password |
| `POST` | `/auth/login` | No | Obtain a bearer token |
| `GET` | `/employee/{user_id}/history` | Bearer token | Read a user's prediction history |
| `GET` | `/employees/history-all` | Bearer token | Read prediction history grouped by user |
| `GET` | `/employee/{user_id}/aggregated` | Bearer token | Read one user's aggregated features |
| `GET` | `/employees/aggregated` | Bearer token | Read all aggregated user features |
| `GET` | `/employee/{user_id}/logon` | Bearer token | Read a user's logon/shutdown events |
| `GET` | `/` | No | Basic service status |

### Model inference API (`innerwall_insider_threat_detection_ai-main/deployment`)

| Method | Route | Purpose |
|---|---|---|
| `GET` | `/` | Inference service and model-loaded status |
| `POST` | `/analyze` | Score one user feature record and return a risk verdict and explanation |

Use the running service's `/docs` endpoint to inspect the live OpenAPI schema. The `/analyze` endpoint accepts a JSON feature object; the exact required fields depend on the trained model artifacts' `feature_names_in_`.

## Data, privacy, and responsible use

This project processes potentially sensitive employee activity. Depending on enabled integrations, collected fields can include device identifiers, timestamps, browser title/URL hints, email addresses/subjects/recipients, and file paths. Before any real-world use:

- Obtain documented organizational authorization and informed notice/consent where required.
- Define a narrow purpose, collection scope, retention period, and access controls; avoid collecting message content or other unnecessary data.
- Use TLS, least-privilege database credentials, secret management, and secure storage for tracker credential/key files.
- Restrict API access. The current API has broad CORS settings and permits any authenticated account to request organization-wide employee history; it does not implement role-based authorization or per-user data scoping.
- Validate data quality, model calibration, false-positive rates, bias, and local legal requirements.
- Treat scores as review signals only. Do not make employment or disciplinary decisions solely from automated outputs; require qualified human review and a process for correction/appeal.

**Prototype limitations observed in the current implementation:** the aggregator assigns random Big Five and organization-structure values, so those fields must not be interpreted as measured employee attributes. Tracker capture capabilities vary by operating system and installed integrations. No automated pipeline currently sends inference results to the prediction-history database.

## Development notes

- Component-specific setup and configuration: see each subproject README linked in the [repository map](#repository-map).
- The repository includes analysis notebooks and expects local datasets/model files that are excluded from version control.
- The `innerwall_frontend-main/backend/api_server.py` file is a separate legacy/demo backend with hard-coded placeholder configuration. Use `innerwall_apis/api_server.py` as the documented dashboard API; do not deploy the demo backend with real data.
- No unified root-level build or automated integration-test command is currently provided. Run each component in its own environment and validate the database/API/model handoffs independently.

## License

Original project contributions are licensed under the [Apache License 2.0](LICENSE), copyright **RIKIN RANKA**. This license does not relicense third-party code, dependencies, assets, or datasets; verify and preserve their original licenses and notices before redistribution.

## Project team

Co-jointly developed by **RIKIN RANKA**, **AMAN JAIN**, and **ROHIT MANNA**.

## Contact

**RIKIN RANKA** · [ranka.rikin.02@gmail.com](mailto:ranka.rikin.02@gmail.com)
