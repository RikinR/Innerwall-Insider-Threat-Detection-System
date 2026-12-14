# Innerwall Data API

FastAPI service that provides account registration and login, JWT-protected reads from MongoDB, and access to aggregated employee data, raw logon events, and stored model prediction history.

> This API is a project prototype. It is not connected automatically to the separate ML inference service, and it does not persist predictions produced by that service.

## Requirements

- Python and pip
- A MongoDB deployment with the databases/collections configured below

## Configuration

From this directory, copy the example file and add your local values:

```bash
cp .env.example .env
```

| Variable | Required | Purpose |
|---|---:|---|
| `MONGO_URI` | Yes | MongoDB connection string |
| `RAW_DB_NAME` | Yes | Database containing raw endpoint events |
| `AGG_DB_NAME` | Yes | Database containing the `users_aggregated` collection |
| `PRED_DB_NAME` | Yes | Database containing prediction-history collections |
| `USER_DB_NAME` | Yes | Database containing registered application users |
| `SECRET_KEY` | Yes | Secret used to sign JWT access tokens |
| `ALGORITHM` | No | JWT algorithm; defaults to `HS256` |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | No | Token lifetime in minutes; defaults to `1440` |

Use unique, strong secrets and a MongoDB user with only the permissions this service needs. `.env` is gitignored; do not commit real connection strings or JWT secrets. If a secret has ever been committed, rotate it.

## Run locally

```bash
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
uvicorn api_server:app --reload --host 127.0.0.1 --port 8000
```

Open `http://127.0.0.1:8000/docs` for the interactive OpenAPI page. The API loads `innerwall_apis/.env` when `api_server.py` is imported.

## Routes

| Method | Route | Auth | Description |
|---|---|---|---|
| `GET` | `/` | No | Basic API status |
| `POST` | `/auth/register` | No | Create an account with an email and password |
| `POST` | `/auth/login` | No | Authenticate using form fields `username` (email) and `password`; returns a bearer token |
| `GET` | `/employee/{user_id}/history` | Bearer token | Retrieve the user's prediction history |
| `GET` | `/employees/history-all` | Bearer token | Retrieve prediction history grouped by user |
| `GET` | `/employee/{user_id}/aggregated` | Bearer token | Retrieve one user's aggregated features |
| `GET` | `/employees/aggregated` | Bearer token | Retrieve all aggregated feature documents |
| `GET` | `/employee/{user_id}/logon` | Bearer token | Retrieve the user's logon and shutdown event arrays |

For protected routes, send `Authorization: Bearer <access_token>`. Prediction history is read from documents containing a nested `prediction.user_id` field. The model service does not currently write those documents; another process or integration must populate the prediction database.

## Security and deployment notes

- All authenticated accounts can currently request organization-wide aggregated data and prediction history. Role-based authorization and per-user access scoping are not implemented.
- CORS currently allows all origins. Restrict it to trusted application origins before deployment.
- Use HTTPS, protect MongoDB credentials, and review data retention and access logging before handling real employee data.
- Bind to `127.0.0.1` for local development. Do not expose the development server (`--reload`) directly to the public internet.

## Project team

Co-jointly developed by **RIKIN RANKA**, **AMAN JAIN**, and **ROHIT MANNA**.

## License

See the repository [Apache License 2.0](../LICENSE). Third-party dependencies and data retain their own licenses and terms.
