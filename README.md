# BatteryTwin: Predictive Battery Intelligence

**100% On-Device Digital Twin, Stochastic Mission Forecaster, and Comfort-Constrained Hardware Controller for Android**

BatteryTwin replaces passive, backward-looking OS battery estimates ("hours remaining") and late `20%` Battery Saver thresholds with an **on-device calibrated digital twin**. Before you start a demanding mission (GPS navigation, camera stills, 1080p/720p video recording on 4G/5G), BatteryTwin simulates **800 stochastic rollouts** to the next charger, ranks comfort-minimal energy-saving levers, actively controls real Android hardware, and audits every run in a persisted **Mission Receipt**.

---

## Solution Architecture

![BatteryTwin Solution Architecture](batterytwin_architecture.png)

---

## Core Capabilities

### 01 · Live Twin (`lib/ui/screens/twin_dashboard_screen.dart`)
- **Live Hardware Telemetry (`BatteryTelemetryCollector`):** Reads real Android `BatteryManager` current (µA now & average), voltage (mV), temperature (°C), charge/energy counters (µAh/nWh), screen brightness, Battery Saver state, and `TelephonyManager` radio classification (`Wi-Fi`, `4G LTE`, `5G NR`, `Offline`) over `MethodChannel("com.batterytwin/telemetry")`.
- **Sensor Noise Suppression (`PowerSignalFilter`):** Combines a 5-sample rolling median filter with a 1D Kalman filter (`Fuel Gauge` mode), with automatic `SOC Delta` fallback if a device hides hardware current.
- **Online Device Calibration (`PowerModel`):** L2-regularized online LMS calibration adapts component power weights continuously on-device, capturing non-linear **Navigation + 5G + High-Brightness** co-heating and `> 35 °C` thermal slope effects.
- **Background Foreground Sampler (`TwinSamplingService`):** Persistent Android Foreground Service (`dataSync`) collecting samples every 10 s while locked.

### 02 · What-If Mission Simulator (`lib/ui/screens/simulator_screen.dart`)
- **Off-Thread Monte Carlo (`ForecastCoordinator` + `MonteCarloEngine`):** Runs **800 AR(1)** temporally correlated stochastic rollouts in a background Dart `Isolate.run` (`300 ms` slider debounce, stale-epoch discard, and rollout cache) to render `P10 / P50 / P90` survival bands and dynamic voltage-sag shutdown cutoff.
- **Comfort-Constrained MPC (`PolicyEngine`):** Ranks automated levers (`L1 Subtle` → `L4 Survival`) by minutes gained per comfort point lost while strictly obeying user `720p` / `1080p` video and minimum-brightness comfort floors.
- **Interactive Controls:** Includes `30s Time-Warp` mission replay, `Inject Drift` surprise-drain testing, **Learned vs Manual** charging arrival prediction (`ChargingPredictor`), and direct Android Settings advisories (`Network`, `Battery Saver`).

### 03 · Mission Runner & A/B Lab (`lib/ui/screens/mission_runner_screen.dart`)
- **Real Hardware Actuation:** Applies in-app screen brightness caps (`screen_brightness`), switches GPS between 1 Hz high accuracy and distance-filtered balanced cadence (`geolocator`), records 2-minute segmented MP4 clips (`VideoRecorderService` via `CameraX`) across comfort-tier transitions, and manages `FLAG_KEEP_SCREEN_ON`.
- **Deferred Background Sync (`DeferredSyncQueue`):** Holds synthetic 1 MB sync transfers when paused and flushes on Wi-Fi recovery, charger plug-in, 15-minute safety cap, or mission end — with a built-in `127.0.0.1` loopback HTTP server for offline/airplane-mode testing.
- **Ordered Shutdown Guard (`ShutdownGuard`):** When live battery enters `SOC <= cutoff + 3%` (or 10-min shutdown risk `>= 40%`), executes strictly in order:
  1. Finalize active MP4 video segment
  2. Flush sync queue on Wi-Fi/charging (or persist without network)
  3. Save Mission Receipt to SQLite
  4. Drop to L4 survival tier
  5. Post calm system notification
- **Pre-Flight Locked A/B Experiment (`ExperimentProtocol` + `ExperimentRunner`):** Enforces 7 protocol checks (unplugged, Airplane mode off, Battery Saver off, same network, `±3 °C` temp, `±2%` start SOC, user confirmation) before running `Arm A (Unmanaged)` vs `Arm B (BatteryTwin)` with coulomb-counter energy tracking and `ComfortScore`.

### 04 · Intel, Benchmarks & Proof (`lib/ui/screens/proof_screen.dart`)
- **Scientific Provenance (`ModelCardScreen` + `DataSourceBadge`):** Every chart is tagged `Measured (live)`, `Simulated (calibrated twin)`, or `Seeded demo data`; every model parameter is tagged `Literature-informed`, `Hand-set initial value`, or `Learned on this device`.
- **Validation Suite (`BenchmarkRunner` + `BacktestRunner`):** 4-policy comparison (`Unmanaged`, `Conventional 20% Saver`, `Smart Reactive`, `BatteryTwin MPC`), calibration reliability diagram with Brier score (`n = 120`), and 5-row Ablation Study.
- **Mission Receipts (`MissionReceiptScreen`):** Component-level predicted vs. modelled mWh breakdown, unexplained residual, applied lever timestamps, finalized MP4 segment log, and sync queue stats.

---

## Tech Stack & Project Structure

| Layer | Technologies |
| :--- | :--- |
| **Framework & UI** | Flutter (`Dart SDK ^3.13.2`), Material 3, `fl_chart ^1.3.2` |
| **State & Concurrency** | `flutter_riverpod ^3.5.0`, Dart `Isolate.run` |
| **Native Android** | Kotlin (`minSdk 26`, `compileSdk 36`, `targetSdk 36`), `BatteryManager`, `TelephonyManager`, `UsageStatsManager`, Foreground Service |
| **Sensors & Media** | `camera ^0.12.2` (`camera_android_camerax`), `geolocator ^14.1.2`, `screen_brightness ^2.1.12`, `battery_plus ^7.1.2`, `connectivity_plus ^7.3.1` |
| **Persistence** | Local SQLite via `sqflite ^2.4.6` (`batterytwin.db` v2 — 8 tables: `telemetry_samples`, `kv_store`, `calibration_log`, `video_segments`, `sync_jobs`, `experiment_runs`, `experiment_samples`, `mission_receipts`) |

```text
BatteryTwin/
├── android/                        # Kotlin native collectors, Foreground Service, Manifest & Gradle config
│   └── app/src/main/kotlin/com/batterytwin/batterytwin/
│       ├── MainActivity.kt
│       ├── BatteryTelemetryCollector.kt
│       ├── TwinSamplingService.kt
│       └── UsageRoutineCollector.kt
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── data/                   # GreenHub priors, MethodChannel bridge, SQLite DB (v2)
│   │   ├── models/                 # TelemetrySample, PowerFingerprint, MissionContract, LeverAction, MissionReceipt
│   │   ├── state/                  # Riverpod TwinController
│   │   └── twin/                   # Kalman filter, PowerModel, MonteCarlo, PolicyEngine, Isolates, Video/Sync/Guard/A-B
│   └── ui/
│       ├── app_shell.dart          # 4-tab NavigationBar shell
│       ├── screens/                # Home, Plan, Runner, Proof, Model Card, Mission Receipt
│       └── widgets/                # Fan chart, Lever waterfall, Ablation table, Reliability diagram, Badges
├── test/                           # 27 automated unit & widget tests across 9 suites
├── batterytwin_architecture.png    # Solution architecture diagram
├── pubspec.yaml
└── README.md
```

---

## Getting Started

### Prerequisites
- Flutter SDK (`>= 3.13`) & Android SDK (`API 26–36`)
- Physical Android device recommended (emulators lack real hardware fuel-gauge current and camera/radio sensors)

### Install, Analyze & Run Tests
```bash
flutter pub get
flutter analyze
flutter test --concurrency=1
```

### Build & Install Release APK
```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

---

## Privacy & Security
- **100% On-Device Processing:** All telemetry sampling, Kalman filtering, LMS calibration, Monte Carlo forecasting, SQLite storage, and MP4 recording stay local to the device—zero user data leaves the phone.
- **No Credentials / Secrets Tracked:** Local SDK paths (`android/local.properties`), signing keys (`*.keystore`, `*.jks`, `key.properties`), and build artifacts (`build/`, `.dart_tool/`, `.gradle/`) are excluded via `.gitignore`.
