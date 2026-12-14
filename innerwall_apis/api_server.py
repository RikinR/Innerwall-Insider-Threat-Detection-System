import os
from pathlib import Path

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import (
    HTTPBearer,
    HTTPAuthorizationCredentials,
    OAuth2PasswordRequestForm,
)
from pydantic import BaseModel
from pymongo import MongoClient
from datetime import datetime, timedelta
from jose import jwt, JWTError
import bcrypt

load_dotenv(Path(__file__).resolve().parent / ".env")

# ---------------------------------------------------------
# 🔹 MONGO CONNECTION
# ---------------------------------------------------------
def _require_env(name: str) -> str:
    v = os.getenv(name, "").strip()
    if not v:
        raise RuntimeError(f"Missing required environment variable: {name} (set in innerwall_apis/.env)")
    return v


MONGO_URI = _require_env("MONGO_URI")
client = MongoClient(MONGO_URI)

RAW_DB = client[_require_env("RAW_DB_NAME")]
AGG_DB = client[_require_env("AGG_DB_NAME")]
PRED_DB = client[_require_env("PRED_DB_NAME")]
USER_DB = client[_require_env("USER_DB_NAME")]

# ---------------------------------------------------------
# 🔹 JWT SETTINGS
# ---------------------------------------------------------
SECRET_KEY = _require_env("SECRET_KEY")
ALGORITHM = os.getenv("ALGORITHM", "HS256").strip() or "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", str(60 * 24)))

# ✔ FIXED: Using HTTPBearer instead of OAuth2PasswordBearer
oauth2_scheme = HTTPBearer()

# ---------------------------------------------------------
# FASTAPI APP
# ---------------------------------------------------------
app = FastAPI(title="Insider Threat API", version="4.1")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"]
)

# ---------------------------------------------------------
# JWT HELPERS
# ---------------------------------------------------------
def create_access_token(data: dict, expires_delta=None):
    to_encode = data.copy()
    expire = datetime.utcnow() + timedelta(
        minutes=ACCESS_TOKEN_EXPIRE_MINUTES
        if expires_delta is None else expires_delta
    )
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)


# ✔ FIXED: Correct JWT Bearer extraction
def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(oauth2_scheme)):
    token = credentials.credentials  # Extract actual token string

    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        email = payload.get("sub")

        if not email:
            raise HTTPException(status_code=401, detail="Invalid token")

        user = USER_DB["users"].find_one({"email": email})
        if not user:
            raise HTTPException(status_code=401, detail="User does not exist")

        return email

    except JWTError:
        raise HTTPException(status_code=403, detail="Token expired or invalid")


# ---------------------------------------------------------
# MODELS
# ---------------------------------------------------------
class RegisterModel(BaseModel):
    email: str
    password: str


# ---------------------------------------------------------
# AUTH ENDPOINTS
# ---------------------------------------------------------
@app.post("/auth/register")
def register_user(data: RegisterModel):
    if USER_DB["users"].find_one({"email": data.email}):
        raise HTTPException(status_code=400, detail="User already exists")

    hashed_pwd = bcrypt.hashpw(data.password.encode(), bcrypt.gensalt())

    USER_DB["users"].insert_one({
        "email": data.email,
        "password": hashed_pwd,
        "created_at": datetime.utcnow()
    })

    return {"message": "Registration successful"}


@app.post("/auth/login")
def login_user(form: OAuth2PasswordRequestForm = Depends()):
    user = USER_DB["users"].find_one({"email": form.username})

    if not user or not bcrypt.checkpw(form.password.encode(), user["password"]):
        raise HTTPException(status_code=400, detail="Invalid credentials")

    token = create_access_token({"sub": form.username})

    return {"access_token": token, "token_type": "bearer"}


# ---------------------------------------------------------
# 1️⃣ INDIVIDUAL USER — PREDICTION HISTORY
# ---------------------------------------------------------
@app.get("/employee/{user_id}/history")
def get_user_prediction_history(user_id: str, current_user=Depends(get_current_user)):

    prediction_docs = []

    for coll in PRED_DB.list_collection_names():
        cursor = PRED_DB[coll].find({"prediction.user_id": user_id})
        for doc in cursor:
            doc["_id"] = str(doc["_id"])
            prediction_docs.append(doc)

    if not prediction_docs:
        raise HTTPException(status_code=404, detail="No prediction history found")

    prediction_docs.sort(
        key=lambda x: x.get("processed_at", datetime.min),
        reverse=True
    )

    return {
        "user_id": user_id,
        "prediction_history": prediction_docs
    }


# ---------------------------------------------------------
# 2️⃣ ALL USERS — PREDICTION HISTORY
# ---------------------------------------------------------
@app.get("/employees/history-all")
def get_all_users_prediction_history(current_user=Depends(get_current_user)):

    output = {}

    for coll in PRED_DB.list_collection_names():
        cursor = PRED_DB[coll].find()
        for doc in cursor:
            uid = doc["prediction"]["user_id"]

            doc["_id"] = str(doc["_id"])

            if uid not in output:
                output[uid] = []

            output[uid].append(doc)

    # Sort each user's predictions
    for uid in output:
        output[uid].sort(
            key=lambda x: x.get("processed_at", datetime.min),
            reverse=True
        )

    return {
        "total_users": len(output),
        "prediction_history_all": output
    }


# ---------------------------------------------------------
# 3️⃣ INDIVIDUAL USER — AGGREGATED VALUES
# ---------------------------------------------------------
@app.get("/employee/{user_id}/aggregated")
def get_single_user_aggregated(user_id: str, current_user=Depends(get_current_user)):
    doc = AGG_DB["users_aggregated"].find_one({"user_id": user_id}, {"_id": 0})

    if not doc:
        raise HTTPException(status_code=404, detail="Aggregated data not found")

    return doc


# ---------------------------------------------------------
# 4️⃣ ALL USERS — AGGREGATED VALUES
# ---------------------------------------------------------
@app.get("/employees/aggregated")
def get_all_aggregated(current_user=Depends(get_current_user)):

    docs = list(AGG_DB["users_aggregated"].find({}, {"_id": 0}))

    return {
        "count": len(docs),
        "aggregated_data": docs
    }


# ---------------------------------------------------------
# 5️⃣ RAW LOGON EVENTS
# ---------------------------------------------------------
@app.get("/employee/{user_id}/logon")
def get_user_logon(user_id: str, current_user=Depends(get_current_user)):

    collection_name = next(
        (c for c in RAW_DB.list_collection_names() if c.startswith(user_id + "_")),
        None
    )

    if not collection_name:
        raise HTTPException(status_code=404, detail="Logon data not found")

    doc = RAW_DB[collection_name].find_one(
        {"_id": user_id},
        {"_id": 0, "logon_events": 1, "shutdown_events": 1}
    )

    if not doc:
        raise HTTPException(status_code=404, detail="No logon/shutdown events found")

    return doc


# ---------------------------------------------------------
# ROOT
# ---------------------------------------------------------
@app.get("/")
def root():
    return {
        "status": "API Running Successfully",
        "message": "Use /auth/register → /auth/login → add Bearer token"
    }
