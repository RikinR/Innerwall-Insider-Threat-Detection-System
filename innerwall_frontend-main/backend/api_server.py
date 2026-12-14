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

# ---------------------------------------------------------
# CONFIG / MONGO
# ---------------------------------------------------------
MONGO_URI = "mongo_db_connection_string"
client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=5000)

RAW_DB = client["InsiderThreatAI"]               # capture.py raw logs
AGG_DB = client["InsiderThreatAI_Aggregated"]    # aggregator output
PRED_DB = client["Model_Predictions"]            # ML model output
USER_DB = client["User_DB"]                      # Login users

# ---------------------------------------------------------
# JWT SETTINGS
# ---------------------------------------------------------
SECRET_KEY = "CHANGE_THIS_SECRET_KEY"
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60 * 24

# Use HTTPBearer to get a single token box in Swagger
oauth2_scheme = HTTPBearer()

# ---------------------------------------------------------
# FASTAPI APP
# ---------------------------------------------------------
app = FastAPI(title="Insider Threat API", version="4.2")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ---------------------------------------------------------
# JWT HELPERS
# ---------------------------------------------------------
def create_access_token(data: dict, expires_delta: timedelta | None = None):
    expire = datetime.utcnow() + (
        expires_delta if expires_delta else timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    payload = {
        "sub": data.get("sub"),
        "exp": int(expire.timestamp())
    }
    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)


def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(oauth2_scheme)):
    if not credentials or not credentials.credentials:
        raise HTTPException(status_code=401, detail="Not authenticated")

    token = credentials.credentials

    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
    except JWTError:
        raise HTTPException(status_code=403, detail="Invalid or expired token")

    email = payload.get("sub")
    if not email:
        raise HTTPException(status_code=401, detail="Invalid token payload")

    user = USER_DB["users"].find_one({"email": email})
    if not user:
        raise HTTPException(status_code=401, detail="User not found")

    return email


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
    users = USER_DB["users"]

    if users.find_one({"email": data.email}):
        raise HTTPException(status_code=400, detail="User already exists")

    hashed_pwd = bcrypt.hashpw(data.password.encode(), bcrypt.gensalt())

    users.insert_one({
        "email": data.email,
        "password": hashed_pwd,
        "created_at": datetime.utcnow()
    })

    return {"message": "Registration successful"}


@app.post("/auth/login")
def login_user(form: OAuth2PasswordRequestForm = Depends()):
    users = USER_DB["users"]
    user = users.find_one({"email": form.username})

    if not user or not bcrypt.checkpw(form.password.encode(), user["password"]):
        raise HTTPException(status_code=400, detail="Invalid credentials")

    token = create_access_token({"sub": form.username})
    return {"access_token": token, "token_type": "bearer"}


# ---------------------------------------------------------
# 1️⃣ INDIVIDUAL USER — FULL PREDICTION HISTORY
# ---------------------------------------------------------
@app.get("/employee/{user_id}/history")
def get_user_prediction_history(user_id: str, current_user=Depends(get_current_user)):

    prediction_docs = []

    for coll in PRED_DB.list_collection_names():
        cursor = PRED_DB[coll].find({"prediction.user_id": user_id})
        for doc in cursor:
            doc["_id"] = str(doc.get("_id"))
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
# 2️⃣ ALL USERS — FULL PREDICTION HISTORY
# ---------------------------------------------------------
@app.get("/employees/history-all")
def get_all_users_prediction_history(current_user=Depends(get_current_user)):

    output = {}

    for coll in PRED_DB.list_collection_names():
        cursor = PRED_DB[coll].find()
        for doc in cursor:
            pred = doc.get("prediction", {})
            uid = pred.get("user_id")
            if not uid:
                continue

            doc["_id"] = str(doc["_id"])

            if uid not in output:
                output[uid] = []

            output[uid].append(doc)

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
# 5️⃣ RAW LOGON EVENTS — FIXED TO SEARCH USING user_id
# ---------------------------------------------------------
@app.get("/employee/{user_id}/logon")
def get_user_logon(user_id: str, current_user=Depends(get_current_user)):

    # collections follow pattern: userID_PCNAME
    collection_name = next(
        (c for c in RAW_DB.list_collection_names() if c.startswith(user_id + "_")),
        None
    )

    if not collection_name:
        raise HTTPException(status_code=404, detail="Logon data not found")

    # ✔ FIX: FIND USING user_id, NOT _id
    doc = RAW_DB[collection_name].find_one(
        {"user_id": user_id},
        {"_id": 0, "logon_events": 1, "shutdown_events": 1}
    )

    if not doc:
        raise HTTPException(status_code=404, detail="No logon/shutdown events for this user")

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
