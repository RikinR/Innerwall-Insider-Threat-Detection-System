# Innerwall Tracker

This component contains an endpoint agent that records selected activity signals and a batch aggregator that derives user-level features from MongoDB event records.

> **Sensitive monitoring software:** Run only on authorized devices, with appropriate notice/consent and organizational approval. Review the fields collected below before use.

## Components

| Path | Role |
|---|---|
| `Tracker/innerwall.py` | Windows-oriented agent for logon/shutdown and device information, browser title/URL hints, optional Gmail sent-mail and Outlook sent-mail metadata, and file events under Desktop/Documents |
| `Aggregator/aggregator.py` | Batch process that reads raw event collections and upserts feature documents into `users_aggregated` |

Browser and Outlook capture depend on Windows integrations; optional libraries that are unavailable disable the corresponding feature. Gmail credentials are prompted for on first run and encrypted under `Tracker/secure/`. The agent also stores offline events in `Tracker/offline_logs/` and attempts to upload them when online.

## Requirements and configuration

Python and a reachable MongoDB instance are required. From this directory, create a local environment file:

```bash
cp .env.example .env
```

| Variable | Used by | Purpose |
|---|---|---|
| `MONGO_URI` | Agent and aggregator | MongoDB connection string |
| `MONGO_DBNAME` | Agent | Database for raw per-device event collections |
| `RAW_DB` | Aggregator | Source database for raw event collections |
| `AGG_DB` | Aggregator | Destination database for aggregated user features |

Install the shared requirements from this directory:

```bash
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

The `.env`, `Tracker/secure/`, and `Tracker/offline_logs/` locations are ignored by Git. Treat all three as sensitive; the encrypted credential file and its key must remain protected together. Rotate any MongoDB credentials that may have been exposed.

## Run the tracker

The agent is intended for Windows. From this component directory:

```bash
cd Tracker
python innerwall.py
```

The agent may prompt for Gmail credentials (enter `nil` to skip Gmail capture). It writes selected events to MongoDB when available and queues events locally if unavailable.

## Run the aggregator

After raw events have been collected, run the batch job from this component directory:

```bash
cd Aggregator
python aggregator.py
```

It reads the databases selected by `RAW_DB` and `AGG_DB`, then replaces/upserts documents in `users_aggregated`. Schedule it or run it after batches have arrived.

### Data-quality caveat

The current aggregator generates random Big Five personality and organization-structure fields rather than measuring them from verified source data. Do not interpret or use those generated values as factual employee attributes or as a basis for decisions.

## Project team

Co-jointly developed by **RIKIN RANKA**, **AMAN JAIN**, and **ROHIT MANNA**.

## License

See the repository [Apache License 2.0](../LICENSE). Third-party dependencies and external data retain their own licenses and terms.
