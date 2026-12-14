# Innerwall Dashboard

Flutter dashboard for signing in to the Innerwall API and viewing aggregated employee information, prediction history, and model-generated insights.

## Requirements

- Flutter SDK and a Dart SDK satisfying the constraint in [`pubspec.yaml`](pubspec.yaml)
- The Innerwall data API running and reachable by the device/browser
- MongoDB data already populated for the views you want to display

## Run locally

Start the API by following [`innerwall_apis/README.md`](../innerwall_apis/README.md). Then, from this directory:

```bash
flutter pub get
flutter run -d chrome
```

To run on another Flutter target, list available devices with `flutter devices` and choose the desired target with `flutter run -d <device>`.

## API connection

The API client in `lib/service/api_service.dart` currently uses:

```text
http://127.0.0.1:8000
```

This works for local development when the browser and API run on the same machine. A physical phone's `127.0.0.1` points to the phone itself, not the development computer. For another device or deployment, configure a reachable API host and use HTTPS. The API must allow requests from the dashboard's origin.

The dashboard uses the API's registration/login routes and bearer token for employee data, aggregates, and prediction history. The separate `backend/api_server.py` in this folder is a legacy/demo backend with hard-coded placeholder connection and signing values; use [`innerwall_apis/api_server.py`](../innerwall_apis/api_server.py) for the documented API, and do not deploy the demo backend with real data.

## Main app areas

- Authentication: login and signup views.
- Employee overview: aggregated employee data and prediction summaries.
- Insights: risk/anomaly scores and available model explanations.
- Settings and profile UI.

Displayed information depends on the shape and availability of MongoDB data returned by the API. Prediction history is not produced by the dashboard or automatically persisted by the separate inference service.

## Project team

Co-jointly developed by **RIKIN RANKA**, **AMAN JAIN**, and **ROHIT MANNA**.

## License

See the repository [Apache License 2.0](../LICENSE). Third-party Flutter packages and bundled assets retain their own licenses and terms.
