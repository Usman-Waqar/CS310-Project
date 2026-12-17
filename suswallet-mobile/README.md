# SUSWallet Mobile (Flutter)

Flutter client for the SUSWallet Laravel API in `../suswallet-backend`.

## Requirements

- **Flutter 3.47.6** (stable channel, Dart 3.13.5). Check with `flutter --version`.
- Android SDK with **NDK 28.2.13676358**
  (Android Studio → Settings → Languages & Frameworks → Android SDK → SDK Tools → NDK (Side by side)).
- The backend running locally: PHP 8.4.1+ and Composer (see `../README.md`).

## Screens and data

| Screen | Where | API |
| :--- | :--- | :--- |
| Login, Forgot password | `features/auth` | `POST /auth/login`, `POST /auth/forgot-password` |
| Home (balances, service tiles, recent transactions) | `features/home` | `GET /auth/me`, `GET /wallets`, `GET /transactions?limit=3` |
| Home → Simulation tools (card tap, refund last tap) | `features/home` | `POST /transactions/tap`, `POST /transactions/refund-last-tap` |
| Deposit pop-up (choose a saved card), Top up pop-up | `features/transfers` | `GET /payment-cards`, `POST /transactions/deposit`, `POST /transactions/allocate` |
| Services | `features/services` | `GET /wallets` |
| Transactions (read-only history, wallet filters, monthly summary) | `features/transactions` | `GET /transactions?wallet=…` |
| Settings → Saved Cards (add, edit, remove, default card) | `features/settings` | `GET`, `POST`, `PATCH`, `DELETE /payment-cards` |
| Settings (Dark Mode switch, saved in SharedPreferences), Profile, SUCard & Security, Change password, Terms, About, Log out | `features/settings` | `PUT /auth/password`, `POST /auth/logout` |
| Edit profile (name, phone, profile photo from gallery or camera, saved with **Save changes**) | `features/settings` | `PATCH /profile`, `POST /profile` (photo upload) |

Every screen that loads data shows a loading indicator, a message when there
is nothing to show, and an error with **Retry** when the server can't be
reached. Pull down to refresh on Home, Services, Transactions and Saved Cards.

## How data flows

```text
Screen (features/)  →  Riverpod provider (state/)  →  SusWalletRepository (data/)
                    →  ApiClient (core/api/, dio + Bearer token)  →  Laravel API
```

- **Models** (`lib/models/`): `UserProfile`, `Wallet`, `Vendor`, `WalletBundle`,
  `LedgerTransaction`, `LedgerResult`, `MonthlySummary`, `TransactionListData`,
  `PaymentCard`. Each has `fromJson` and `toJson`, and missing or `null` fields
  fall back to safe defaults instead of crashing.
- **State** (`lib/state/`): the signed-in student (`sessionProvider`), wallets,
  recent and filtered transactions, saved cards (`paymentCardsProvider`) and
  money actions (`ledgerActionsProvider`). A deposit, top up, card tap or card
  change updates every screen that shows the same data, without a manual refresh.
- **Saved on the device** (`lib/core/storage/`): the login token and last
  profile are kept in `SharedPreferences`, so a student stays signed in after
  restarting the app. The Dark Mode choice is saved there too, under
  `suswallet.theme_mode`.
  If the server rejects the token (`401`) or reports an inactive account
  (`403 ACCOUNT_INACTIVE`), the app closes every open page and returns to Login
  with a message.

Money is handled as integer kuruş on the client so amounts never drift, and
every deposit, top up and card tap sends a UUID `idempotency_key`, so a retried
request is never charged twice.

## Project structure

```text
lib/
├── main.dart, app.dart        # ProviderScope, session gate (Login vs main app), sign-out messages
├── core/
│   ├── api/                   # Dio client (Bearer token), base URL, ApiException
│   ├── media/                 # Profile photo picker (image_picker)
│   ├── storage/               # SharedPreferences: token, cached profile, theme
│   ├── theme/                 # Light and dark colours, Poppins theme, per-service styles
│   └── utils/                 # Integer-kuruş Money helpers (₺1.250,00), time labels
├── models/                    # Typed models with fromJson / toJson
├── data/                      # SusWalletRepository: one method per endpoint
├── state/                     # Riverpod providers and controllers
├── widgets/                   # Shared cards, headers, form fields
└── features/                  # auth, shell (bottom nav), home, services, transfers,
                               # transactions, settings
assets/images/                 # Local images (SUCard badge)
```

## Running

Start the backend first (see `../README.md`): it must be running on port 8000.
Then start an Android emulator and, from `suswallet-mobile/`:

```powershell
flutter pub get
flutter run
```

The test account is given in the Step 3 PDF, not in this repository.

The API base URL is picked automatically:

- Android emulator: `http://10.0.2.2:8000/api/v1`
- iOS simulator / web / desktop: `http://127.0.0.1:8000/api/v1`
- Physical phone: run `php artisan serve --host=0.0.0.0 --port=8000`, then

  ```powershell
  flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
  ```

Plain HTTP to the dev server is allowed in Android debug builds only
(`android/app/src/debug/AndroidManifest.xml`).

## Tests

```powershell
flutter analyze
flutter test
```

All tests run against in-memory fakes, so no backend is needed:

| File | Covers |
| :--- | :--- |
| `test/money_test.dart` | Turkish Lira formatting and parsing (`₺1.250,00`) |
| `test/models_test.dart` | JSON → model → JSON round trips, missing and `null` fields |
| `test/repository_test.dart` | Requests the repository sends and responses it parses |
| `test/api_client_test.dart` | Which errors end the session (`401`, `403 ACCOUNT_INACTIVE`) |
| `test/app_flow_test.dart` | Login → Home → Deposit, Services → Top up, read-only Transactions, Settings → Edit profile, Simulation tools |
| `test/saved_cards_test.dart` | Saved Cards add / edit / remove, the card choice in Deposit |
| `test/home_services_states_test.dart` | Loading, empty and error states on Home and Services |
| `test/session_end_test.dart` | Expired session, inactive account and Log Out |
| `test/dark_mode_test.dart` | Dark Mode switch saved in SharedPreferences and restored on start-up |
| `test/profile_photo_test.dart` | Profile photo preview, upload and removal with Save changes, "No changes to save." |
