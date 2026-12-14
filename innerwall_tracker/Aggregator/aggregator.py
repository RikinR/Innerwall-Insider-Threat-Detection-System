#!/usr/bin/env python3
import os
from pathlib import Path

from dotenv import load_dotenv
import pymongo
from datetime import datetime, timezone, time
import random

load_dotenv(Path(__file__).resolve().parent.parent / ".env")
load_dotenv(Path(__file__).resolve().parent / ".env")

# ---------------------------------------------------------
# CONFIG
# ---------------------------------------------------------
MONGO_URI = os.getenv("MONGO_URI", "").strip()
if not MONGO_URI:
    raise SystemExit("MONGO_URI is required — set it in innerwall_tracker/.env (see .env.example)")
RAW_DB = os.getenv("RAW_DB", "InsiderThreatAI").strip() or "InsiderThreatAI"
AGG_DB = os.getenv("AGG_DB", "InsiderThreatAI_Aggregated").strip() or "InsiderThreatAI_Aggregated"

# Working hours for IT sector
WORK_START = time(9, 0, 0)
WORK_END   = time(18, 0, 0)


# ---------------------------------------------------------
# HELPERS
# ---------------------------------------------------------
def is_work_hour(dt: datetime):
    if not dt:
        return False
    t = dt.time()
    weekday = dt.weekday()
    return (weekday < 5) and (WORK_START <= t <= WORK_END)

def is_weekend(dt: datetime):
    if not dt:
        return False
    return dt.weekday() >= 5

def frac(a, b):
    return float(a) / float(b) if b else 0.0

def generate_big5():
    return {
        "openness": round(random.uniform(0.1, 0.9), 3),
        "conscientiousness": round(random.uniform(0.1, 0.9), 3),
        "extraversion": round(random.uniform(0.1, 0.9), 3),
        "agreeableness": round(random.uniform(0.1, 0.9), 3),
        "neuroticism": round(random.uniform(0.1, 0.9), 3),
    }

def generate_random_org_fields():
    return {
        "unique_roles": random.randint(1, 3),
        "unique_business_units": random.randint(1, 3),
        "unique_functional_units": random.randint(1, 3),
        "unique_departments": random.randint(1, 3),
        "unique_teams": random.randint(1, 3),
        "unique_supervisors": random.randint(1, 2),
        "role_changed": random.choice([0, 1]),
        "department_changed": random.choice([0, 1]),
        "team_changed": random.choice([0, 1])
    }


# ---------------------------------------------------------
# MAIN AGGREGATION LOGIC
# ---------------------------------------------------------
def aggregate_user(doc):
    user_id = doc["_id"]
    collection_name = doc["__collection_name__"]

    logon = doc.get("logon_events", [])
    shutdown = doc.get("shutdown_events", [])
    browser = doc.get("browser_events", [])
    emails = doc.get("email_events", [])

    # -------------------------------------------------------
    # LOGON METRICS
    # -------------------------------------------------------
    total_logon_events = len(logon) + len(shutdown)
    logon_unique_pcs = len(set([evt.get("device") for evt in logon]))

    after_hours_logons = sum(not is_work_hour(evt.get("timestamp")) for evt in logon)
    weekend_logons = sum(is_weekend(evt.get("timestamp")) for evt in logon)

    logon_ratio = frac(total_logon_events, total_logon_events + len(browser) + len(emails))
    logon_after_hours_ratio = frac(after_hours_logons, total_logon_events)
    logon_weekend_ratio = frac(weekend_logons, total_logon_events)

    # -------------------------------------------------------
    # HTTP / BROWSER METRICS
    # -------------------------------------------------------
    total_http_events = len(browser)
    http_unique_pcs = len(set([evt.get("device") for evt in browser]))
    unique_urls_visited = len(set([evt.get("url_hint") for evt in browser if evt.get("url_hint")]))

    after_hours_http = sum(not is_work_hour(evt.get("timestamp")) for evt in browser)
    weekend_http = sum(is_weekend(evt.get("timestamp")) for evt in browser)

    http_after_hours_ratio = frac(after_hours_http, total_http_events)
    http_weekend_ratio = frac(weekend_http, total_http_events)

    # -------------------------------------------------------
    # EMAIL METRICS
    # -------------------------------------------------------
    total_emails = len(emails)
    email_unique_pcs = len(set([evt.get("device") for evt in emails]))

    unique_recipients = len(set(sum([evt.get("to", []) for evt in emails], [])))
    unique_cc = len(set(sum([evt.get("cc", []) for evt in emails], [])))
    unique_bcc = len(set(sum([evt.get("bcc", []) for evt in emails], [])))
    unique_senders = len(set([evt.get("sender") for evt in emails]))

    total_email_size = sum(evt.get("size", 0) for evt in emails)
    avg_email_size = total_email_size / total_emails if total_emails else 0

    # -------------------------------------------------------
    # UPDATED ATTACHMENT LOGIC (REAL + FALLBACK)
    # -------------------------------------------------------
    def infer_attach(size):
        if size > 2 * 1024 * 1024:
            return 2
        if size > 300 * 1024:
            return 1
        return 0

    attachments_list = []
    for evt in emails:
        if "attachment_count" in evt:
            attachments_list.append(evt["attachment_count"])   # REAL
        else:
            attachments_list.append(infer_attach(evt.get("size", 0)))  # FALLBACK

    total_attachments = sum(attachments_list)
    avg_attachments = total_attachments / total_emails if total_emails else 0

    # -------------------------------------------------------
    # BEHAVIORAL + ORG FIELDS
    # -------------------------------------------------------
    personality = generate_big5()
    org_fields = generate_random_org_fields()

    # -------------------------------------------------------
    # FINAL OUTPUT DOCUMENT
    # -------------------------------------------------------
    final = {
        "user_id": user_id,

        # --- LOGON ---
        "total_logon_events": total_logon_events,
        "logon_unique_pcs": logon_unique_pcs,
        "after_hours_logons": after_hours_logons,
        "weekend_logons": weekend_logons,
        "logon_ratio": logon_ratio,
        "logon_after_hours_ratio": logon_after_hours_ratio,
        "logon_weekend_ratio": logon_weekend_ratio,

        # --- HTTP ---
        "total_http_events": total_http_events,
        "http_unique_pcs": http_unique_pcs,
        "unique_urls_visited": unique_urls_visited,
        "after_hours_http": after_hours_http,
        "weekend_http": weekend_http,
        "http_after_hours_ratio": http_after_hours_ratio,
        "http_weekend_ratio": http_weekend_ratio,

        # --- EMAIL ---
        "total_emails": total_emails,
        "email_unique_pcs": email_unique_pcs,
        "unique_recipients": unique_recipients,
        "unique_cc": unique_cc,
        "unique_bcc": unique_bcc,
        "unique_senders": unique_senders,
        "total_email_size": total_email_size,
        "avg_email_size": avg_email_size,
        "total_attachments": total_attachments,
        "avg_attachments": avg_attachments,

        # --- BEHAVIORAL ---
        **personality,

        # --- ORG ---
        **org_fields,
    }

    return final


# ---------------------------------------------------------
# PROCESS ALL USER COLLECTIONS
# ---------------------------------------------------------
def main():
    client = pymongo.MongoClient(MONGO_URI)
    raw_db = client[RAW_DB]
    agg_db = client[AGG_DB]

    print("[INFO] Connected to MongoDB")

    for coll_name in raw_db.list_collection_names():
        if coll_name.startswith("system."):
            continue

        print(f"[AGG] Processing: {coll_name}")
        user_id = coll_name.split("_")[0]
        doc = raw_db[coll_name].find_one({"_id": user_id})

        if not doc:
            print(f"[WARN] No document found for {coll_name}")
            continue

        doc["__collection_name__"] = coll_name

        result = aggregate_user(doc)

        agg_db["users_aggregated"].replace_one(
            {"_id": coll_name}, result, upsert=True
        )

        print(f"[✔] Aggregated: {coll_name}")

    print("[DONE]")


if __name__ == "__main__":
    main()