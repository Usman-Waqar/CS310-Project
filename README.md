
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
dedicated SUCard Service Sub-Wallets (Printing, Shuttle, and Cafeteria), manage their SUCard status (e.g., NFC card linking
and instant card freeze if lost), simulate or perform NFC card taps for testing, and track their real-time tap history.

## What the app does (Step 3)

- **Login and session:** university accounts log in with their `@sabanciuniv.edu` email. The session is kept after the app is closed, and expired sessions or inactive accounts return to the Login screen with a message.
- **Wallets:** live balances for the Main Wallet and the Shuttle, Cafeteria and Printing wallets.
- **Deposit and top up:** deposit into the Main Wallet from a saved card (or a simulated bank card), then move money into a service wallet.
- **Saved Cards:** add, edit, remove and choose a default funding card (Settings → Saved Cards). Only the nickname, network, last four digits and expiry are stored.
- **Transactions:** full, read-only history with wallet filters and a monthly summary.
- **Simulation tools:** simulate a SUCard tap at a campus vendor and refund the last tap.
- **Profile:** edit name and phone, upload or remove a profile photo (gallery or camera), change password. Name, phone and photo changes are saved together with **Save changes**.
- **Dark Mode:** a Light/Dark switch in Settings, saved on the device and restored when the app is reopened.

## Tech stack

| Part | Technology |
| :--- | :--- |
| Mobile app (`suswallet-mobile/`) | Flutter **3.47.6** (Dart **3.13.5**), `flutter_riverpod` for shared state, `dio` for the REST API, `shared_preferences` for the saved session and Dark Mode, `image_picker` for the profile photo |
| Backend API (`suswallet-backend/`) | Laravel 13 REST API with Laravel Sanctum login tokens, SQLite database by default |

All data goes through the Laravel API: the app never stores balances, cards or transactions on its own.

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

Open `suswallet-backend/.env` and set `SEED_DEMO_PASSWORD` to the test password given in the Step 3 PDF. Then create the database and start the server:

```powershell
if (-not (Test-Path database/database.sqlite)) { New-Item -ItemType File -Path database/database.sqlite }   # macOS/Linux: touch database/database.sqlite
php artisan migrate:fresh --seed --no-interaction
php artisan serve
```

The API is now at `http://127.0.0.1:8000/api/v1`. Keep this terminal open.

> The test account email and password are in the Step 3 PDF, not in this public repository.

### 2. Run the app

From `suswallet-mobile/`, with an emulator running:

```powershell
flutter pub get
flutter run
```

The app finds the backend automatically: `http://10.0.2.2:8000` on the Android emulator, `http://127.0.0.1:8000` on the iOS simulator. For a physical phone on the same Wi-Fi, see `suswallet-mobile/README.md`.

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

## Troubleshooting

- **`composer install` says your PHP version is too old:** the locked packages need PHP 8.4.1 or newer. Check with `php -v`.
- **`php artisan serve` fails on port 8000:** run `php artisan serve --port=8001` and start the app with `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8001/api/v1`.
- **The app shows "Can't reach the SUSWallet server":** make sure `php artisan serve` is still running, then press **Retry** or pull down to refresh.
- **Seeding fails with `SEED_DEMO_PASSWORD must be set`:** set it in `suswallet-backend/.env` as described above.
- **A new profile photo doesn't appear:** run `php artisan storage:link` in `suswallet-backend/` so uploaded photos are served.
- **The emulator's gallery is empty:** use **Take a photo**, or drag an image file onto the emulator window first.

