# Innerwall ML Pipeline

Research and inference components for preparing user-activity features, training anomaly-detection and classification models, and returning explainable insider-threat risk estimates.

> This is a research prototype, not a production-ready monitoring or decision system. Dataset files and trained model artifacts are excluded from this repository.

## Workflow

```mermaid
flowchart LR
    Data["CERT / prepared event data"] --> Ingest["CSV → Parquet"]
    Ingest --> DuckDB["DuckDB loading"]
    DuckDB --> Features["User-level feature engineering"]
    Features --> Prepare["Supervised / unsupervised preparation"]
    Prepare --> IF["Isolation Forest"]
    Prepare --> XGB["XGBoost classifier"]
    IF --> Infer["Inference + SHAP explanations"]
    XGB --> Infer
    Infer --> Result["Risk score, anomaly score, verdict, drivers"]
```

### Main folders

| Path | Purpose |
|---|---|
| `data_transformation_and_preprocessing/` | CSV/Parquet ingestion, DuckDB loading, feature aggregation, preprocessing, EDA, and labeling |
| `model_training_and_evaluation/` | Isolation Forest and XGBoost training/evaluation notebooks, including threshold selection |
| `inference/` | Fake-data generation, hybrid inference, and explainability experiments |
| `deployment/` | FastAPI inference endpoint and the shared inference/XAI implementation |

## Data and model prerequisites

The AI workflow expects prepared data files, and the inference service expects two trusted pickle model artifacts. Neither datasets nor model files are included in this repository.

The project documentation refers to the [CMU CERT Insider Threat Test Dataset](https://kilthub.cmu.edu/articles/dataset/Insider_Threat_Test_Dataset/12841247). Obtain it from its publisher and review its separate license and terms. Follow the preprocessing notebooks and scripts to create the DuckDB files and tables required by training.

Place compatible trained models at paths relative to this directory:

```text
models/
├── unsupervised/iforest_model.pkl
└── supervised/XGBClassifier_model.pkl
```

The model files are loaded with Python pickle. Only load artifacts from a trusted source. The model's expected input feature names are taken from the trained artifacts, so inputs must contain the complete feature set those models expect.

## Run the inference API

From this directory, create an environment and install the deployment dependencies:

```bash
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r deployment/requirements.txt
```

Start the API with the AI project directory as the working directory so the relative model paths resolve:

```bash
PYTHONPATH=deployment python -m uvicorn deployment.server:app --host 127.0.0.1 --port 8001
```

On Windows PowerShell, set the module path before starting Uvicorn:

```powershell
$env:PYTHONPATH = "deployment"
python -m uvicorn deployment.server:app --host 127.0.0.1 --port 8001
```

The port `8001` keeps this service separate from the dashboard data API, which commonly uses `8000`. Open `http://127.0.0.1:8001/docs` for the live schema.

| Method | Route | Description |
|---|---|---|
| `GET` | `/` | Reports whether the service is online and both models loaded |
| `POST` | `/analyze` | Scores one user feature object and returns a prediction with explanations |

The JSON response includes `user_id`, `risk_score`, `anomaly_score`, `verdict`, `threshold_used`, and an `explanation` object. Scores are represented on a 0–100 scale in this implementation. A missing model artifact prevents the models from loading; missing required input features results in an inference error.

The classifier threshold currently configured in `deployment/inference_with_XAI_package.py` is `0.3207`. Reassess calibration, performance, and acceptable error rates for each dataset and intended use; this constant is not a generally valid operational threshold.

## Model and explanation approach

- **Isolation Forest** estimates how unusual a feature record is relative to the data used to train it.
- **XGBoost** estimates a supervised insider-risk probability using the trained feature set, including the anomaly feature when required by the classifier.
- **SHAP** feature contributions are formatted into ranked risk drivers and human-readable explanations. Explanation generation can fail independently of scoring; check the response's explanation fields.

Use the evaluation notebooks to inspect precision, recall, F1, confusion matrices, and precision-recall performance. Do not claim a model-performance result unless it is measured on the relevant held-out data and documented.

## Running experiments

Install the broader dependencies in `requirements.txt` for data preparation, notebooks, and training. The repository has no single automated test command; follow the relevant notebook/script sequence and validate the expected data tables, feature columns, and model artifacts at each stage.

Fake-data and hybrid-inference scripts under `inference/` may expect local datasets or model files at configured paths. Review those paths and inputs before running them.

## Integration boundary

The inference API returns predictions but does not write them to MongoDB. `innerwall_apis` reads prediction-history documents from its configured prediction database, so a separate persistence/handoff integration is needed before predictions appear in the dashboard.

## Responsible use

Behavioral risk scores can be wrong, biased, or misleading. Use only with appropriate authorization, notice/consent, data minimization, access controls, and retention limits. Treat outputs as signals for qualified human review, never as the sole basis for employment, disciplinary, or other consequential decisions. Some upstream aggregation fields are randomly generated in the current implementation and must not be interpreted as measured employee attributes.

## Project team

Co-jointly developed by **RIKIN RANKA**, **AMAN JAIN**, and **ROHIT MANNA**.

## License

See the repository [Apache License 2.0](../LICENSE). Dataset files, third-party code, and dependencies retain their own licenses and terms.
