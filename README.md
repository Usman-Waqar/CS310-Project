# SUSWallet

> **Version:** `v1.0` (Complete) · Cross-platform campus multi-service digital wallet built with **Flutter** and **Laravel 13**.

### Team Members
| Name | Student ID |
| :--- | :--- |
| **Muhammad Usman Waqar Khan** | 33738 |
| **Mekan Cherkezov** | 33623 |
| **Tunar Karimov** | 35008 |

## Overview

**SUSWallet** is a cross-platform mobile application and REST API that gives Sabancı University students and staff a single digital platform to deposit funds, allocate balances to their physical Student ID card (SUCard) across campus services, and track card-tap payments.

After the discontinuation of SoliClub, campus members needed a unified mobile platform for daily SUCard spending. Because campus **Shuttle**, **Cafeteria**, and **Printing** operations are managed by independent vendors with separate financial accounts, funds allocated to one service cannot be redistributed to another and are isolated in dedicated vendor sub-wallets.

Users sign in with their `@sabanciuniv.edu` university account, deposit funds into an unallocated **Main Wallet**, make one-way transfers into dedicated **Shuttle**, **Cafeteria**, and **Printing** sub-wallets, inspect their SUCard status, simulate card taps and refunds, and browse their complete transaction history — even offline.

## Key Features (`v1.0`)

- **Authentication & Persistent Session:** Sign in with `@sabanciuniv.edu` credentials or reset passwords via email + Student ID. Sessions persist across app restarts; revoked tokens (`401`) or inactive accounts (`403`) return cleanly to Login with a clear message.
- **Multi-Wallet Balances:** Live balances for the Main Wallet and isolated Shuttle, Cafeteria, and Printing wallets backed by exact `bcmath` / integer-kuruş Turkish Lira (`₺`) arithmetic.
- **Deposit & One-Way Top Up:** Deposit into the Main Wallet from a saved funding card (or simulated bank card) with idempotency-key double-charge protection, then transfer funds one-way into service wallets (up to ₺50.000 per top up).
- **Saved Funding Cards:** Full add, edit, delete, and default-card management (`Settings → Saved Cards`). Only card nickname, network (`Visa`/`Mastercard`/`Troy`), last 4 digits, and expiry are stored.
- **Transactions & Monthly Summary:** Read-only transaction history with 5 wallet filters (`All`, `Main`, `Shuttle`, `Cafeteria`, `Printing`), context-aware transfer signs, and a server-computed monthly deposited/spent summary.
- **Simulation Tools:** Test a campus vendor SUCard tap with default or custom amounts and reverse the most recent unrefunded tap.
- **Profile & Photo Uploads:** Edit name and validated phone number, upload or remove a profile photo (gallery/camera, up to 2 MB) staged together under **Save changes**, and change password.
- **Dark Mode & Saved UI State:** Light/Dark theme, last selected bottom tab, and last selected transaction filter are saved on-device and restored automatically on restart.
- **Offline Caching & Auto-Sync:** Previously loaded wallets, transactions (all 5 filter views), monthly summaries, and saved cards remain available offline with an **Offline** banner, last-updated timestamp, and automatic refresh when connectivity returns or the app resumes.

## Tech Stack

| Component | Stack |
| :--- | :--- |
| **Mobile App** ([`suswallet-mobile/`](suswallet-mobile/README.md)) | **Flutter 3.47.6** (Dart **3.13.5**), `flutter_riverpod` for state, `dio` for REST networking, `shared_preferences` for session & UI preferences, `sqflite` for offline SQLite caching, `connectivity_plus` for reconnect auto-sync, `image_picker` for profile photos, bundled **Poppins** `.ttf` fonts |
| **Backend API** ([`suswallet-backend/`](suswallet-backend/README.md)) | **Laravel 13** REST API (`/api/v1`) with **Laravel Sanctum 4** Bearer authentication, atomic `DB::transaction()` services, `bcmath` decimal math, and **SQLite** (`WAL` / `NORMAL` / `IMMEDIATE`) by default (PostgreSQL optional) |

## Offline Support & Local Persistence

- **`SharedPreferences`:** Stores the Sanctum login token, last profile snapshot, Dark Mode preference, last selected bottom tab, and last transaction filter.
- **SQLite (`sqflite`):** Persists wallets, recent transactions, canonical `ALL` transactions (filtered on-device across all 5 views with exact server sign parity), monthly summaries, saved cards, and sync timestamps.
- **Privacy & User Isolation:** Passwords and full card numbers are never stored locally. Cached records are scoped by `user_id`, corrupted local data falls back safely without crashing, and all user-scoped caches and UI state are cleared on logout, session expiry, or account switch.
- **Stale Indicator & Refresh:** When offline, a docked **Offline** banner shows the last-updated time and a **Refresh** action. Data refreshes automatically on reconnect, foreground resume, pull-to-refresh, and write-through after mutations.

## Running Locally

### Prerequisites

- **PHP 8.4.1+** with `bcmath`, `pdo_sqlite`, `fileinfo`, and `gd` extensions enabled (`pdo_pgsql` optional for PostgreSQL)
- **Composer**
- **Flutter 3.47.6** (Dart 3.13.5) and an Android emulator (or iOS simulator / physical Android device)

### 1. Start the Backend API

From `suswallet-backend/` (see [`suswallet-backend/README.md`](suswallet-backend/README.md) for PostgreSQL and advanced notes):

```powershell
composer install
copy .env.example .env          # macOS/Linux: cp .env.example .env
php artisan key:generate
php artisan storage:link
```

Open `suswallet-backend/.env` and set `SEED_DEMO_PASSWORD` to the test account password provided in `CS310_Group22_Step5.pdf` (demo credentials are intentionally kept out of this public repository). Then initialize the SQLite database and start the server:

```powershell
if (-not (Test-Path database/database.sqlite)) { New-Item -ItemType File -Path database/database.sqlite }   # macOS/Linux: touch database/database.sqlite
php artisan migrate:fresh --seed --no-interaction
php artisan serve
```

The API is now live at `http://127.0.0.1:8000/api/v1`. Keep this terminal open.

### 2. Run the Mobile App

From `suswallet-mobile/`, with an emulator running (see [`suswallet-mobile/README.md`](suswallet-mobile/README.md) for physical Wi-Fi devices and architecture details):

```powershell
flutter pub get
flutter run
```

The client selects the backend URL automatically:
- **Android emulator:** `http://10.0.2.2:8000/api/v1`
- **iOS simulator / desktop:** `http://127.0.0.1:8000/api/v1`
- **Physical device on Wi-Fi:** Start the backend with `php artisan serve --host=0.0.0.0 --port=8000` and run `flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1`.

### 3. Build the Release APK

From `suswallet-mobile/`:

```powershell
# Default emulator build (targets http://10.0.2.2:8000/api/v1)
flutter build apk --release

# Physical phone on the same Wi-Fi network
flutter build apk --release --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
```

## Automated Tests

```powershell
# Backend — 121 tests across 4 PHPUnit suites (SQLite :memory:)
cd suswallet-backend
php vendor/bin/pint --test --format agent
php artisan test --compact

# Mobile — 17 offline unit & widget test files (no live backend required)
cd ../suswallet-mobile
flutter analyze
flutter test
```

## Known Limitations

- **Read-only offline mode:** Offline mode serves cached balances, transactions, and saved cards; deposits, top ups, simulated card taps/refunds, and profile or card edits require connectivity.
- **First sign-in requires connectivity:** Initial authentication must reach the backend before offline caching is populated.
- **Offline profile avatars:** After a cold offline restart, profile avatars fall back to user initials until connectivity returns (not persisted to disk).
- **Simulated payments & hardware:** Bank deposits, saved card payments, and SUCard taps are simulated; physical NFC linking and in-app card freezing are outside v1.0 scope.

## Troubleshooting

- **`composer install` reports PHP version too old:** Locked Symfony 8.1 packages require PHP 8.4.1+. Verify with `php -v`.
- **Port 8000 already in use:** Run `php artisan serve --port=8001` and launch Flutter with `--dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1`.
- **App shows "Can't reach the SUSWallet server":** Confirm `php artisan serve` is running, then tap **Refresh** / **Retry** or pull down to refresh.
- **Seeding fails with `SEED_DEMO_PASSWORD must be set`:** Set `SEED_DEMO_PASSWORD` in `suswallet-backend/.env` as shown above.
- **Uploaded profile photo does not load:** Run `php artisan storage:link` inside `suswallet-backend/` so `/storage/avatars/...` is served.
- **Android emulator gallery is empty:** Use **Take a photo**, or drag an image file onto the emulator window first.
