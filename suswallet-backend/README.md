# SUSWallet Backend (Laravel 13 API)

> **Version:** `v1.0` (Complete) · **API Prefix:** `/api/v1` · **Health Check:** `GET /up`

REST API for the **SUSWallet** mobile application ([`../suswallet-mobile/`](../suswallet-mobile/README.md)), built with **Laravel 13**, **Laravel Sanctum 4**, **SQLite** (zero-setup default for local development; PostgreSQL optional), atomic `DB::transaction()` services, and `bcmath` Turkish Lira (`TRY`) arithmetic. See the root [README.md](../README.md) for the full project overview.

---

## Requirements

- **PHP 8.4.1+** with `bcmath`, `pdo_sqlite`, `fileinfo` (avatar uploads), and `gd` (`UploadedFile::fake()->image()` in PHPUnit) extensions enabled (`pdo_pgsql` optional for PostgreSQL). The committed `composer.lock` installs Symfony 8.1 packages, which require PHP 8.4.1 or newer.
- **Composer**

---

## Quickstart (Zero-Setup SQLite + `php artisan serve`)

Run all commands inside `suswallet-backend/`:

1. Install PHP dependencies and copy `.env.example` (already configured for `DB_CONNECTION=sqlite`):

   ```powershell
   composer install
   copy .env.example .env          # macOS/Linux: cp .env.example .env
   ```

2. **Set `SEED_DEMO_PASSWORD` before seeding:** Open `.env` and set `SEED_DEMO_PASSWORD` to the demo student password provided in `CS310_Group22_Step5.pdf` (demo credentials are intentionally omitted from this public repository).

3. Create the SQLite database file if it does not already exist:

   ```powershell
   if (-not (Test-Path database/database.sqlite)) { New-Item -ItemType File -Path database/database.sqlite }
   ```
   *(macOS/Linux: `touch database/database.sqlite`)*

4. Generate the app key, link public avatar storage, migrate/seed, and start the local server:

   ```powershell
   php artisan key:generate
   php artisan storage:link
   php artisan migrate:fresh --seed --no-interaction
   php artisan serve
   ```

- **Android Emulator:** Connects automatically to `http://10.0.2.2:8000/api/v1`.
- **iOS Simulator / Desktop:** Connects automatically to `http://127.0.0.1:8000/api/v1`.
- **Physical Device on Wi-Fi:** Run `php artisan serve --host=0.0.0.0 --port=8000` and launch Flutter with `--dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1`.

### Optional PostgreSQL Setup

To use a local PostgreSQL database (`suswallet_db`) instead of SQLite, comment out `DB_CONNECTION=sqlite` in `.env`, uncomment the `DB_CONNECTION=pgsql` block, supply your local Postgres credentials, and run `php artisan migrate:fresh --seed`.

---

## API Endpoint Summary (`/api/v1`)

All protected routes require a valid Sanctum Bearer token (`auth:sanctum`) and an active student account (`EnsureActiveStudent`, which revokes the token and returns `403 ACCOUNT_INACTIVE` for inactive accounts). A standard framework health check is also available at `GET /up`.

| Method | Endpoint | Auth / Middleware | Purpose |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/auth/login` | Public (`throttle:10,1`) | Sign in with `@sabanciuniv.edu` and issue Sanctum bearer token |
| `POST` | `/api/v1/auth/forgot-password` | Public (`throttle:10,1`) | Reset password using matching email + Student ID |
| `GET` | `/api/v1/auth/me` | `auth:sanctum`, `EnsureActiveStudent` | Fetch authenticated student profile |
| `POST` | `/api/v1/auth/logout` | `auth:sanctum`, `EnsureActiveStudent` | Revoke current Sanctum bearer token |
| `PUT` | `/api/v1/auth/password` | `auth:sanctum`, `EnsureActiveStudent` | Change password and revoke other device tokens |
| `GET` | `/api/v1/profile` | `auth:sanctum`, `EnsureActiveStudent` | Read student profile |
| `PATCH`, `POST` | `/api/v1/profile` | `auth:sanctum`, `EnsureActiveStudent` | Update name/phone or upload/clear avatar (`/storage/avatars/...`) |
| `GET` | `/api/v1/payment-cards` | `auth:sanctum`, `EnsureActiveStudent` | List saved funding cards (`is_default` first) |
| `POST` | `/api/v1/payment-cards` | `auth:sanctum`, `EnsureActiveStudent` | Add saved funding card |
| `PATCH` | `/api/v1/payment-cards/{paymentCard}` | `auth:sanctum`, `EnsureActiveStudent` | Update card details or default funding card |
| `DELETE` | `/api/v1/payment-cards/{paymentCard}` | `auth:sanctum`, `EnsureActiveStudent` | Remove saved funding card |
| `GET` | `/api/v1/wallets` | `auth:sanctum`, `EnsureActiveStudent` | Read Main Wallet and active Service Wallets |
| `GET` | `/api/v1/transactions` | `auth:sanctum`, `EnsureActiveStudent` | Filtered ledger history (`ALL`/`MAIN`/vendor) + monthly summary |
| `POST` | `/api/v1/transactions/deposit` | `auth:sanctum`, `EnsureActiveStudent` | Deposit to Main Wallet (optional `payment_card_id` attribution) |
| `POST` | `/api/v1/transactions/allocate` | `auth:sanctum`, `EnsureActiveStudent` | One-way transfer from Main Wallet to a Service Wallet |
| `POST` | `/api/v1/transactions/tap` | `auth:sanctum`, `EnsureActiveStudent` | Simulate SUCard tap at Shuttle, Cafeteria, or Printing |
| `POST` | `/api/v1/transactions/refund-last-tap` | `auth:sanctum`, `EnsureActiveStudent` | Refund most recent unrefunded card tap |

---

## Code Formatting & Automated Tests

```powershell
# Verify or apply Laravel Pint code style rules
php vendor/bin/pint --test --format agent
php vendor/bin/pint --format agent

# Run all 4 PHPUnit suites (121 tests on SQLite :memory:)
php artisan test --compact
```

Test suites:
- `tests/Unit/MoneyAndEnumsTest.php` — `bcmath` arithmetic, Turkish Lira formatting, enums, and wallet defaults.
- `tests/Unit/ProfilePhoneTest.php` — `User::maskedPhone()`, `App\Rules\PhoneNumber`, and Unicode-safe `User::initials()`.
- `tests/Feature/SusWalletApiTest.php` — auth, wallets, atomic ledger & idempotency matrix, query-count regressions, rate limits, active-account enforcement, and payment cards CRUD.
- `tests/Feature/ProfileApiTest.php` — HTTP phone validation/masking/clearing, 2 MB avatar boundary & MIME checks, and atomic avatar rollback on DB failure.

---

## v1.0 Release & Offline QA Notes

- **SQLite Concurrency Defaults:** `config/database.php` enables `journal_mode = WAL`, `synchronous = NORMAL`, `transaction_mode = IMMEDIATE`, and `busy_timeout = 5000` (all env-overridable) so local QA tools (e.g., `tinker`) and multi-process servers can access `database/database.sqlite` without writer-blocks-reader stalls. Sibling `-wal`/`-shm` files remain gitignored via `/database/*.sqlite*`.
- **Avatar Media Link:** Ensure `public/storage` exists (`php artisan storage:link`) before testing profile photo uploads from the mobile app or release APK so `/storage/avatars/...` serves over HTTP.
- **Multi-User Isolation QA:** `DatabaseSeeder` provisions `student@sabanciuniv.edu` (₺1.250,00 Main, 2 cards, 10 transactions) plus 3 clean teammate accounts (`tunarkarimov@sabanciuniv.edu`, `mekancherkezov@sabanciuniv.edu`, `usmankhan@sabanciuniv.edu` with ₺0,00 wallets and 0 cards) sharing `SEED_DEMO_PASSWORD`.
- **Rate Limits & Offline Testing:** Public `/auth/login` and `/auth/forgot-password` enforce `throttle:10,1` (`429 RATE_LIMIT_EXCEEDED`). To test mobile offline caching, stop `php artisan serve` (`Ctrl+C`), verify cached reads + offline banner on the device, then restart `php artisan serve` (`--host=0.0.0.0 --port=8000` for physical Wi-Fi devices).
