# SUSwallet

### Team Members
| Name | Student ID |
| :--- | :--- |
| **Muhammad Usman Waqar Khan** | 33738 |
| **Mekan Cherkezov** | 33623 |
| **Tunar Karimov** | 35008 |

## App Overview

**SUSWallet** is a cross-platform mobile application built with Flutter that provides university students and staff with a single
digital platform to deposit funds, allocate them to their physical Student ID card (SUCard), and track card-tap payments across the
three main campus services – printing, shuttle transportation, and cafeteria dining.

Campus members previously relied on the third-party application SoliClub to deposit money into their SUCard and distribute it
across campus services. With SoliClub discontinuing its service, students no longer have access to a unified mobile platform to
manage their balance for daily campus transactions. Because campus printing, shuttle transportation, and cafeteria dining
operations are each managed by separate vendors with independent and unrelated financial accounts, funds allocated to one
service (e.g., 100 TL allocated to printing) cannot be spent or redistributed to another service (e.g., shuttles) and must be isolated in dedicated vendor sub-wallets prior to vendor settlement.

The app is intended for undergraduate and graduate students, faculty members, and administrative staff who use their SUCard to
pay for campus shuttles, printing stations, and cafeteria dining. In addition, it allows campus vendors to receive and settle service
payments.

Users log in with their university credentials, load funds into the unallocated Main Wallet, transfer specific amounts into
dedicated SUCard Service Sub-Wallets (Printing, Shuttle, and Cafeteria), view their SUCard status, simulate card taps and refunds,
and track their transaction history.

## What the app does (Step 5)

- **Login and session:** university accounts log in with their `@sabanciuniv.edu` email. The session is kept after the app is closed, and expired sessions or inactive accounts return to the Login screen with a message.
- **Wallets:** live balances for the Main Wallet and the Shuttle, Cafeteria and Printing wallets.
- **Deposit and top up:** deposit into the Main Wallet from a saved card (or a simulated bank card), then move money into a service wallet (up to ₺50.000 per top up).
- **Saved Cards:** add, edit, remove and choose a default funding card (Settings → Saved Cards). Only the nickname, network, last four digits and expiry are stored.
- **Transactions:** full, read-only history with wallet filters and a monthly summary.
- **Simulation tools:** simulate a SUCard tap at a campus vendor and refund the last tap.
- **Profile:** edit name and phone, upload or remove a profile photo (gallery or camera), change password. Name, phone and photo changes are saved together with **Save changes**.
- **Dark Mode & saved UI state:** Dark Mode, the last selected bottom tab, and the last transaction filter are saved on the device and restored when the app is reopened.
- **Offline caching:** previously loaded wallets, transactions (all five filters), and saved cards stay visible offline with an offline banner and last-updated time, and refresh automatically when the connection returns.

## Tech stack

| Part | Technology |
| :--- | :--- |
| Mobile app (`suswallet-mobile/`) | Flutter **3.47.6** (Dart **3.13.5**), `flutter_riverpod` for shared state, `dio` for the REST API, `shared_preferences` for session and UI preferences, `sqflite` for offline data caching, `connectivity_plus` to refresh when the connection returns, `image_picker` for the profile photo |
| Backend API (`suswallet-backend/`) | Laravel 13 REST API with Laravel Sanctum login tokens, SQLite database by default |

## Offline use and saved data

- **`shared_preferences`:** stores the login token, last profile, Dark Mode choice, last selected tab, and last transaction filter.
- **SQLite (`sqflite`):** caches wallets, recent transactions, filtered transaction lists with monthly summaries, saved cards (nickname, network, last four digits, expiry), and last-updated timestamps.
- **Security & user separation:** passwords and full card numbers are never stored locally. Cached data is scoped per user ID and cleared on logout or session end, and corrupted local data is safely ignored.
- **Stale-data indicator & refresh:** an **Offline** banner displays the last update time and a **Refresh** button. Data refreshes automatically when connectivity returns, when the app resumes after an outage, or after any deposit, top up, tap, refund, or card update.

## Running the project locally

You need **PHP 8.4.1 or newer** (with the `bcmath`, `pdo_sqlite` and `fileinfo` extensions), **Composer**, **Flutter 3.47.6** and an Android emulator (or iOS simulator).

### 1. Start the backend

From `suswallet-backend/`:

```powershell
composer install
copy .env.example .env          # macOS/Linux: cp .env.example .env
php artisan key:generate
php artisan storage:link
```

Open `suswallet-backend/.env` and set `SEED_DEMO_PASSWORD` to the test password given in the Step 5 PDF. Then create the database and start the server:

```powershell
if (-not (Test-Path database/database.sqlite)) { New-Item -ItemType File -Path database/database.sqlite }   # macOS/Linux: touch database/database.sqlite
php artisan migrate:fresh --seed --no-interaction
php artisan serve
```

The API is now at `http://127.0.0.1:8000/api/v1`. Keep this terminal open.

> The test account email and password are in the Step 5 PDF, not in this public repository.

### 2. Run the app

From `suswallet-mobile/`, with an emulator running:

```powershell
flutter pub get
flutter run
```

The app finds the backend automatically: `http://10.0.2.2:8000` on the Android emulator, `http://127.0.0.1:8000` on the iOS simulator. For a physical phone on the same Wi-Fi, see `suswallet-mobile/README.md`.

### 3. Build the release APK

From `suswallet-mobile/`:

```powershell
flutter build apk --release
```

This APK connects to `http://10.0.2.2:8000`, so it works on an **Android emulator** with the backend running on the same computer. For a physical phone on the same Wi-Fi, start the backend with `php artisan serve --host=0.0.0.0 --port=8000` and build with:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=http://<PC_IP>:8000/api/v1
```

## Tests

```powershell
# Backend (uses an in-memory SQLite database)
cd suswallet-backend
php artisan test --compact

# Mobile (no backend needed)
cd ../suswallet-mobile
flutter analyze
flutter test
```

## Known bugs and limitations

- Offline, the app only shows saved data. Deposits, top ups, card taps, and card or profile changes need a connection.
- The first login needs a connection.
- After an offline restart, the profile photo shows as initials until the connection returns.
- Payments and card taps are simulated.
- Lost cards cannot be blocked or frozen from inside the app.

## Troubleshooting

- **`composer install` says your PHP version is too old:** the locked packages need PHP 8.4.1 or newer. Check with `php -v`.
- **`php artisan serve` fails on port 8000:** run `php artisan serve --port=8001` and start the app with `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1`.
- **The app shows "Can't reach the SUSWallet server":** make sure `php artisan serve` is still running, then press **Retry** or pull down to refresh.
- **Seeding fails with `SEED_DEMO_PASSWORD must be set`:** set it in `suswallet-backend/.env` as described above.
- **A new profile photo doesn't appear:** run `php artisan storage:link` in `suswallet-backend/` so uploaded photos are served.
- **The emulator's gallery is empty:** use **Take a photo**, or drag an image file onto the emulator window first.