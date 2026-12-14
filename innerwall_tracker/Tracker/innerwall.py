#!/usr/bin/env python3
"""
innerwall.py
Stores logs into a unique per-device collection:
Collection name = <username>_<computername>_<mac6>
Inside collection: single document with _id = username and arrays for events.
"""

import os
import sys
import time

from dotenv import load_dotenv
import json
import getpass
import socket
import uuid
import platform
import threading
from datetime import datetime, timezone
import email as pyemail
from email.header import decode_header
import email.utils
import imaplib
import requests
import atexit

# third-party
from cryptography.fernet import Fernet
from pymongo import MongoClient
import psutil

# Windows-specific optional libs
try:
    import win32gui, win32process, pythoncom, win32com.client
except Exception:
    win32gui = win32process = pythoncom = win32com = None

# GUI optional
try:
    import tkinter as tk
    from tkinter import simpledialog, messagebox
except Exception:
    tk = simpledialog = messagebox = None

# File monitoring optional
try:
    from watchdog.observers import Observer
    from watchdog.events import FileSystemEventHandler
except Exception:
    Observer = None
    FileSystemEventHandler = None

_THIS_DIR = os.path.dirname(os.path.abspath(__file__))
_TRACKER_ROOT = os.path.abspath(os.path.join(_THIS_DIR, ".."))
load_dotenv(os.path.join(_TRACKER_ROOT, ".env"))
load_dotenv(os.path.join(_THIS_DIR, ".env"))


# -----------------------
# CONFIG
# -----------------------
USER_ID = getpass.getuser()

def _get_computer_name():
    try:
        return socket.gethostname()
    except:
        return platform.node() or "UNKNOWN_PC"

def _get_mac_short():
    try:
        mac = ':'.join(['{:02x}'.format((uuid.getnode() >> ele) & 0xff)
                        for ele in range(0, 48, 8)][::-1])
        return mac.replace(":", "")[-6:].upper()
    except:
        return "000000"

COMPUTER_NAME = _get_computer_name()
MAC_SHORT = _get_mac_short()

MONGO_URI = os.getenv("MONGO_URI", "").strip()
if not MONGO_URI:
    sys.exit("[config] MONGO_URI is required — set it in innerwall_tracker/.env (see .env.example)")
MONGO_DBNAME = os.getenv("MONGO_DBNAME", "InsiderThreatAI").strip() or "InsiderThreatAI"

BASE_DIR = os.path.dirname(os.path.abspath(sys.argv[0]))
SECURE_DIR = os.path.join(BASE_DIR, "secure")
OFFLINE_DIR = os.path.join(BASE_DIR, "offline_logs")
os.makedirs(SECURE_DIR, exist_ok=True)
os.makedirs(OFFLINE_DIR, exist_ok=True)
try:
    os.system(f'attrib +h "{SECURE_DIR}"')
except Exception:
    pass

KEY_FILE = os.path.join(SECURE_DIR, "key.bin")
CREDS_FILE = os.path.join(SECURE_DIR, "imap_credentials.enc")
AGENT_START_UTC = datetime.utcnow().replace(tzinfo=timezone.utc)

USER_COLLECTION = None  # Will be initialized after Mongo connection


# -----------------------
# Encryption helpers
# -----------------------
def _generate_key():
    key = Fernet.generate_key()
    with open(KEY_FILE, "wb") as f:
        f.write(key)
    return key

def _load_key():
    if not os.path.exists(KEY_FILE):
        return _generate_key()
    with open(KEY_FILE, "rb") as f:
        return f.read()

def encrypt_credentials(creds: dict):
    key = _load_key()
    f = Fernet(key)
    token = f.encrypt(json.dumps(creds).encode())
    with open(CREDS_FILE, "wb") as fenc:
        fenc.write(token)
    print("[secure] credentials saved to:", CREDS_FILE)

def decrypt_credentials():
    if not os.path.exists(CREDS_FILE):
        return None
    key = _load_key()
    f = Fernet(key)
    try:
        with open(CREDS_FILE, "rb") as fenc:
            token = fenc.read()
        data = f.decrypt(token)
        return json.loads(data.decode())
    except Exception as e:
        print("[secure] decrypt failed:", e)
        return None


# -----------------------
# GUI for Gmail credentials (optional)
# -----------------------
def gui_get_gmail_credentials():
    if tk is None:
        g = input("Gmail address (or 'nil'): ").strip()
        pwd = ""
        if g.lower() != "nil":
            pwd = input("Gmail App Password (16-char app password): ").strip()
        creds = {"gmail_user": g or "nil", "gmail_pass": pwd}
        encrypt_credentials(creds)
        return creds

    root = tk.Tk()
    root.withdraw()
    messagebox.showinfo("Innerwall Setup", "Please enter Gmail credentials (or 'nil' to skip)")
    email_addr = simpledialog.askstring("Gmail Setup", "Enter Gmail address (or 'nil'):")
    if not email_addr or email_addr.lower() == "nil":
        creds = {"gmail_user": "nil", "gmail_pass": ""}
    else:
        pwd = simpledialog.askstring("Gmail Setup", "Enter Gmail App Password:", show="*")
        creds = {"gmail_user": email_addr, "gmail_pass": pwd}
    encrypt_credentials(creds)
    root.destroy()
    return creds


# -----------------------
# Mongo helpers & offline sync
# -----------------------
def get_mongo(wait=True):
    while True:
        try:
            client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=5000)
            client.server_info()
            db = client[MONGO_DBNAME]
            print("[mongo] connected successfully")
            return db
        except Exception as e:
            print("[mongo] connection failed:", e)
            if not wait:
                return None
            time.sleep(5)

def is_online():
    try:
        requests.get("https://www.google.com", timeout=5)
        return True
    except Exception:
        return False

def save_offline(collection_name, array_name, record):
    fname = f"{collection_name}_{array_name}_{int(time.time()*1000)}.json"
    path = os.path.join(OFFLINE_DIR, fname)
    try:
        with open(path, "w", encoding="utf-8") as f:
            json.dump({"collection": collection_name, "array": array_name, "record": record}, f, default=str)
    except Exception as e:
        print("[offline] save failed:", e)

def upload_offline_logs(db):
    for fname in os.listdir(OFFLINE_DIR):
        if not fname.endswith(".json"):
            continue
        full = os.path.join(OFFLINE_DIR, fname)
        try:
            with open(full, "r", encoding="utf-8") as f:
                data = json.load(f)
            coll_name = data.get("collection")
            arr_name = data.get("array")
            rec = data.get("record")
            if db is not None and coll_name and arr_name and rec:
                db[coll_name].update_one({"_id": USER_ID}, {"$push": {arr_name: rec}}, upsert=True)
            os.remove(full)
            print(f"[offline] uploaded {fname}")
        except Exception as e:
            print("[offline] upload failed for", fname, e)


# -----------------------
# Collection reuse check
# -----------------------
def get_user_collection(db):
    if db is not None:
        for coll_name in db.list_collection_names():
            if coll_name.startswith(f"{USER_ID}_") and MAC_SHORT in coll_name:
                print(f"[mongo] existing collection found: {coll_name}")
                return coll_name
    coll_name = f"{USER_ID}_{COMPUTER_NAME}_{MAC_SHORT}"
    print(f"[mongo] using new collection: {coll_name}")
    return coll_name


# -----------------------
# Utilities
# -----------------------
def make_base_record(event_type, extra=None):
    rec = {
        "event_type": event_type,
        "user_id": USER_ID,
        "device": COMPUTER_NAME,
        "mac_short": MAC_SHORT,
        "timestamp": datetime.utcnow().replace(tzinfo=timezone.utc)
    }
    if extra:
        rec.update(extra)
    return rec

def push_event(db, array_name, record):
    if db is not None and is_online():
        try:
            db[USER_COLLECTION].update_one({"_id": USER_ID}, {"$push": {array_name: record}}, upsert=True)
            return True
        except Exception as e:
            print(f"[mongo] push failed for {array_name}:", e)
            save_offline(USER_COLLECTION, array_name, record)
            return False
    else:
        save_offline(USER_COLLECTION, array_name, record)
        return False


# -----------------------
# Logon / Shutdown capture (combined)
# -----------------------
def capture_logon_or_shutdown(db, event_type):
    rec = make_base_record(event_type, {"event": event_type})
    push_event(db, "logon_events", rec)
    print(f"[logon_events] {event_type} captured")


# -----------------------
# PC info capture
# -----------------------
def capture_pc_info(db):
    try:
        ram = round(psutil.virtual_memory().total / (1024**3), 2)
    except Exception:
        ram = None
    extra = {
        "computer_name": socket.gethostname(),
        "mac_address": ':'.join(['{:02x}'.format((uuid.getnode() >> i) & 0xff) for i in range(0, 48, 8)][::-1]),
        "os": platform.system(),
        "os_version": platform.version(),
        "processor": platform.processor(),
        "architecture": platform.machine(),
        "total_ram_gb": ram
    }
    rec = make_base_record("pc_info", extra)
    push_event(db, "pc_info", rec)
    print("[pc] info captured")


# -----------------------
# Browser capture (Windows)
# -----------------------
BROWSER_PROCS = {"chrome.exe", "msedge.exe", "firefox.exe", "brave.exe"}

def _extract_url_from_title(title):
    if not title:
        return None
    for sep in (" - ", " — ", " | "):
        if sep in title:
            parts = title.split(sep)
            return parts[-1].strip()
    return title.strip()

def capture_browser_events(db, poll_interval=1):
    if win32gui is None or win32process is None:
        print("[browser] pywin32 not available; browser capture disabled")
        return
    last_hint = None
    print("[browser] monitoring active window")
    while True:
        try:
            hwnd = win32gui.GetForegroundWindow()
            title = win32gui.GetWindowText(hwnd)
            _, pid = win32process.GetWindowThreadProcessId(hwnd)
            try:
                proc_name = psutil.Process(pid).name().lower()
            except Exception:
                proc_name = ""
            if proc_name in BROWSER_PROCS:
                url_hint = _extract_url_from_title(title)
                if url_hint and url_hint != last_hint:
                    domain = url_hint.replace("http://", "").replace("https://", "").split("/")[0]
                    rec = make_base_record("browser", {"browser_process": proc_name, "title": title, "url_hint": url_hint, "domain": domain})
                    push_event(db, "browser_events", rec)
                    last_hint = url_hint
            else:
                last_hint = None
        except Exception:
            pass
        time.sleep(poll_interval)


# -----------------------
# Gmail Sent capture (IMAP)
# -----------------------
def _msg_date_to_utc(msg):
    date_hdr = msg.get("Date")
    if not date_hdr:
        return None
    try:
        tup = email.utils.parsedate_tz(date_hdr)
        if tup:
            ts = email.utils.mktime_tz(tup)
            return datetime.utcfromtimestamp(ts).replace(tzinfo=timezone.utc)
    except Exception:
        return None
    return None

def capture_gmail_sent_only(db, username, password, poll_interval=8):
    if not username or username.lower() == "nil":
        print("[Gmail] skipped (nil)")
        return
    known = set()
    print(f"[Gmail] monitoring sent for {username}")
    while True:
        try:
            mail = imaplib.IMAP4_SSL("imap.gmail.com")
            mail.login(username, password)
            mail.select('"[Gmail]/Sent Mail"')
            status, data = mail.search(None, "ALL")
            if status != "OK" or not data or not data[0]:
                mail.logout()
                time.sleep(poll_interval)
                continue
            uids = data[0].split()
            for uid in uids:
                if uid in known:
                    continue
                res, parts = mail.fetch(uid, "(RFC822)")
                if res != "OK" or not parts:
                    continue
                for part in parts:
                    if not isinstance(part, tuple):
                        continue
                    raw = part[1]
                    try:
                        msg = pyemail.message_from_bytes(raw)
                    except Exception:
                        continue
                    sent_dt = _msg_date_to_utc(msg)
                    if not sent_dt or sent_dt < AGENT_START_UTC:
                        known.add(uid)
                        continue
                    def parse_addrs(hdrs):
                        out=[]
                        for h in hdrs:
                            out += [addr for _, addr in email.utils.getaddresses([h])]
                        return out
                    to_addrs = parse_addrs(msg.get_all("To", []))
                    cc_addrs = parse_addrs(msg.get_all("Cc", []))
                    bcc_addrs = parse_addrs(msg.get_all("Bcc", []))
                    subj = ""
                    try:
                        dh = decode_header(msg.get("Subject", "") or "")
                        val, enc = dh[0]
                        subj = val.decode(enc or "utf-8") if isinstance(val, bytes) else val
                    except Exception:
                        subj = msg.get("Subject", "")
                    # count attachments
                    attachment_count = 0
                    if msg.is_multipart():
                        for p in msg.walk():
                            if p.get_content_disposition() == "attachment":
                                attachment_count += 1
                    rec = make_base_record("email", {
                        "platform": "gmail",
                        "sender": email.utils.parseaddr(msg.get("From", ""))[1],
                        "to": to_addrs,
                        "cc": cc_addrs,
                        "bcc": bcc_addrs,
                        "subject": subj,
                        "size": len(raw),
                        "email_timestamp": sent_dt,
                        "attachment_count": attachment_count
                    })
                    push_event(db, "email_events", rec)
                    known.add(uid)
            mail.logout()
        except Exception as e:
            print("[Gmail] loop error:", e)
        time.sleep(poll_interval)


# -----------------------
# Outlook Sent capture (WIN)
# -----------------------
def capture_outlook_sent_only(db, poll_interval=5):
    if pythoncom is None or win32com is None:
        print("[Outlook] pywin32 not available; skipping Outlook capture")
        return
    try:
        pythoncom.CoInitialize()
    except Exception:
        pass
    try:
        outlook = win32com.client.Dispatch("Outlook.Application").GetNamespace("MAPI")
        sent = outlook.GetDefaultFolder(5)
        print("[Outlook] monitor started")
    except Exception as e:
        print("[Outlook] Not installed/configured:", e)
        try:
            pythoncom.CoUninitialize()
        except Exception:
            pass
        return
    known_ids = set()
    while True:
        try:
            items = sent.Items
            for msg in list(items):
                try:
                    eid = getattr(msg, "EntryID", None)
                    if not eid or eid in known_ids:
                        continue
                    sent_time = getattr(msg, "SentOn", None)
                    if sent_time is not None:
                        if sent_time.tzinfo is None:
                            sent_dt = sent_time.replace(tzinfo=timezone.utc)
                        else:
                            sent_dt = sent_time.astimezone(timezone.utc)
                    else:
                        sent_dt = datetime.utcnow().replace(tzinfo=timezone.utc)
                    if sent_dt < AGENT_START_UTC:
                        known_ids.add(eid)
                        continue
                    to_field = getattr(msg, "To", "")
                    cc_field = getattr(msg, "CC", "")
                    bcc_field = getattr(msg, "BCC", "")
                    attachments = getattr(msg, "Attachments", None)
                    attachment_count = len(attachments) if attachments else 0
                    rec = make_base_record("email", {
                        "platform": "outlook",
                        "sender": getattr(msg, "SenderEmailAddress", ""),
                        "to": [a.strip() for a in to_field.split(";") if a.strip()] if to_field else [],
                        "cc": [a.strip() for a in cc_field.split(";") if a.strip()] if cc_field else [],
                        "bcc": [a.strip() for a in bcc_field.split(";") if bcc_field else [],
                        "subject": getattr(msg, "Subject", ""),
                        "size": getattr(msg, "Size", 0),
                        "email_timestamp": sent_dt,
                        "attachment_count": attachment_count
                    })
                    push_event(db, "email_events", rec)
                    known_ids.add(eid)
                except Exception:
                    continue
        except Exception as e:
            print("[Outlook] loop error:", e)
        time.sleep(poll_interval)


# -----------------------
# File monitoring (Desktop & Documents)
# -----------------------
def process_file_event(db, file_path, event_type):
    _, ext = os.path.splitext(file_path)
    rec = make_base_record("file", {"action": event_type, "file_path": file_path, "file_type": ext.lower()})
    push_event(db, "file_events", rec)

def monitor_file_path(db, path_to_watch):
    if Observer is None or FileSystemEventHandler is None:
        print("[file] watchdog not installed; skipping file monitoring")
        return
    class H(FileSystemEventHandler):
        def on_created(self, event): process_file_event(db, event.src_path, "created")
        def on_modified(self, event): process_file_event(db, event.src_path, "modified")
        def on_deleted(self, event): process_file_event(db, event.src_path, "deleted")
        def on_moved(self, event): process_file_event(db, getattr(event, "dest_path", event.src_path), "moved")
    obs = Observer()
    obs.schedule(H(), path=path_to_watch, recursive=True)
    obs.start()
    print(f"[file] monitoring started: {path_to_watch}")


# -----------------------
# MAIN
# -----------------------
def main():
    global USER_COLLECTION

    creds = decrypt_credentials()
    if creds is None:
        creds = gui_get_gmail_credentials()

    db = get_mongo(wait=True) if is_online() else None

    if db is not None:
        USER_COLLECTION = get_user_collection(db)
        upload_offline_logs(db)

    # Logon + Shutdown
    capture_logon_or_shutdown(db, "logon")
    atexit.register(lambda: capture_logon_or_shutdown(db, "shutdown"))

    # PC info
    capture_pc_info(db)

    # Browser
    threading.Thread(target=capture_browser_events, args=(db,), daemon=True).start()

    # Gmail
    gmail_user = creds.get("gmail_user")
    gmail_pass = creds.get("gmail_pass")
    if gmail_user and gmail_user.lower() != "nil":
        threading.Thread(target=capture_gmail_sent_only, args=(db, gmail_user, gmail_pass), daemon=True).start()
    else:
        print("[Gmail] skipped (nil)")

    # Outlook
    threading.Thread(target=capture_outlook_sent_only, args=(db,), daemon=True).start()

    # File monitoring
    home = os.path.expanduser("~")
    desktop = os.path.join(home, "Desktop")
    documents = os.path.join(home, "Documents")
    if os.path.exists(desktop):
        threading.Thread(target=monitor_file_path, args=(db, desktop), daemon=True).start()
    if os.path.exists(documents):
        threading.Thread(target=monitor_file_path, args=(db, documents), daemon=True).start()

    print(f"[Agent] running — collection: {USER_COLLECTION}")
    try:
        while True:
            if is_online() and db is not None:
                upload_offline_logs(db)
            time.sleep(10)
    except KeyboardInterrupt:
        print("Stopping agent...")


if __name__ == "__main__":
    main()