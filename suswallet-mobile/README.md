# SUSWallet Mobile (Flutter)

> **Version:** `v1.0` (Complete) · Flutter client for the SUSWallet Laravel API ([`../suswallet-backend/`](../suswallet-backend/README.md)). See the root [README.md](../README.md) for the full project overview.

## Requirements

- **Flutter 3.47.6** (stable channel, **Dart 3.13.5**). Check with `flutter --version`.
- Android SDK with **NDK 28.2.13676358**
  (Android Studio → Settings → Languages & Frameworks → Android SDK → SDK Tools → NDK (Side by side)).
- Local Laravel backend running on port `8000` (PHP 8.4.1+ and Composer — see [`../suswallet-backend/README.md`](../suswallet-backend/README.md)).

## Screens & API Mapping

| Screen / Sheet | Location | Backend Endpoints |
| :--- | :--- | :--- |
| Login, Forgot password | `features/auth/` | `POST /auth/login`, `POST /auth/forgot-password` |
| Home (balances, service tiles, recent activity) | `features/home/` | `GET /auth/me`, `GET /wallets`, `GET /transactions?wallet=ALL&limit=3` |
| Home → Simulation tools (card tap, refund last tap) | `features/home/` | `POST /transactions/tap`, `POST /transactions/refund-last-tap` |
| Deposit sheet (saved-card picker), Top up sheet (≤ ₺50.000) | `features/transfers/` | `GET /payment-cards`, `POST /transactions/deposit`, `POST /transactions/allocate` |
| Services (Main + Shuttle, Cafeteria, Printing wallets) | `features/services/` | `GET /wallets` |
| Transactions (read-only history, 5 wallet filters, monthly summary) | `features/transactions/` | `GET /transactions?wallet=ALL` *(filtered on-device across all 5 views)* |
| Settings → Saved Cards (add, edit, remove, default card) | `features/settings/` | `GET`, `POST`, `PATCH`, `DELETE /payment-cards` |
| Settings (Dark Mode switch), Profile, SUCard & Security, Change password, Terms, About, Log out | `features/settings/` | `PUT /auth/password`, `POST /auth/logout` |
| Edit profile (name, validated phone, staged gallery/camera photo ≤ 2 MB) | `features/settings/` | `PATCH /profile`, `POST /profile` (multipart upload) |

Every data screen handles loading, empty, and error states cleanly, keeps previously loaded data visible during failed refreshes, and supports pull-to-refresh on Home, Services, Transactions, and Saved Cards.

## Architecture, Persistence & Offline Caching

```text
Screens & Sheets (features/, widgets/)
    → Riverpod Controllers (state/: CachedController, SyncStatusController, SessionController)
    → SusWalletRepository (data/) + ApiClient (core/api/, Dio + Bearer token)
    → Local Storage (core/storage/: SqfliteCacheStore + SharedPreferences)
    → Laravel 13 API (/api/v1)
```

- **Models (`lib/models/`):** `UserProfile`, `Wallet`, `Vendor`, `WalletBundle`, `LedgerTransaction`, `LedgerResult`, `MonthlySummary`, `TransactionListData`, `PaymentCard`. All `fromJson` factories handle missing or `null` fields safely.
- **SQLite Cache (`lib/core/storage/sqflite_cache_store.dart`):** Persists `wallets`, `recent_transactions` (`RECENT`), canonical `all_transactions` (`ALL`) paired with `monthly_summary`, `payment_cards`, and per-resource `updated_at` timestamps in `suswallet_cache.db` (scoped by `user_id`). Transactions filter views (`All`, `Main`, `Shuttle`, `Cafeteria`, `Printing`) and context-aware `ALLOCATION` signs are derived on-device from the canonical `ALL` cache, allowing instant offline filter switching with zero cross-tab staleness. Corrupted rows or database files recover automatically without crashing.
- **Preferences (`lib/core/storage/`):** `SharedPreferences` stores the Sanctum bearer token, last `UserProfile` snapshot, Dark Mode choice (`suswallet.theme_mode`), last selected bottom tab (`ShellTab`), and last selected transaction filter (`TransactionFilterOption`). Passwords and full card numbers are never stored locally.
- **Offline Banner & Auto-Sync (`lib/widgets/offline_banner.dart`, `lib/core/sync/`):** `CachedController` serves cached data immediately on startup and refreshes silently in the background. When offline, a docked **Offline** banner displays the last-updated timestamp and a **Refresh** action. Data refreshes automatically when connectivity returns (`connectivity_plus`), when the app resumes from background, or via write-through updates after deposits, top ups, taps, refunds, and card/profile mutations.
- **Session Isolation & Timeouts:** `ApiClient` configures connect/receive/send timeouts and a `CancelToken`-backed 2-second logout timeout so offline sign-out never hangs. Logout, `401`, `403 ACCOUNT_INACTIVE`, and account switches wipe all local caches and saved UI state and discard late in-flight responses from prior sessions.
- **Exact Money & Bundled Typography:** Money uses integer kuruş (`Money`) with UUIDv4 `idempotency_key` protection on all financial mutations. Five **Poppins** `.ttf` weights are bundled locally under `assets/fonts/` for guaranteed offline typography.

## Project Structure

```text
lib/
├── main.dart, app.dart        # ProviderScope, SQLite init, session gate, reconnect/resume sync
├── core/
│   ├── api/                   # Dio ApiClient (Bearer token, timeouts), ApiConfig, ApiException
│   ├── media/                 # Profile photo picker (image_picker)
│   ├── storage/               # SqfliteCacheStore, LocalCacheStore, SessionStorage, ThemeStorage, UiStateStorage
│   ├── sync/                  # connectivity_plus online-change stream
│   ├── theme/                 # Light/dark AppPalette, bundled Poppins theme, service styles
│   └── utils/                 # Integer-kuruş Money helpers, DateLabels, PhoneNumber and CardExpiry validators
├── models/                    # Typed JSON models with null-safe defaults
├── data/                      # SusWalletRepository (typed /api/v1 methods)
├── state/                     # Riverpod providers (CachedController, SyncStatus, Session, Wallets, Transactions, Cards)
├── widgets/                   # Shared cards, headers, form fields, docked OfflineBanner
└── features/                  # auth, shell, home, services, transfers, transactions, settings
assets/
├── fonts/                     # Bundled Poppins Regular/Medium/SemiBold/Bold/ExtraBold + OFL.txt
├── icon/                      # SUSWallet app launcher & adaptive foreground source icons
└── images/                    # Local assets (sucard_badge.png)
```

## Running Locally

Start the Laravel backend first on port `8000` (see [`../README.md`](../README.md)). Then, with an Android emulator or iOS simulator running:

```powershell
cd suswallet-mobile
flutter pub get
flutter run
```

> Demo account credentials are provided in `CS310_Group22_Step5.pdf` and are intentionally excluded from this public repository.

The API base URL is selected automatically:
- **Android emulator:** `http://10.0.2.2:8000/api/v1`
- **iOS simulator / desktop:** `http://127.0.0.1:8000/api/v1`
- **Physical phone on the same Wi-Fi:** Start the backend with `php artisan serve --host=0.0.0.0 --port=8000`, then run:

  ```powershell
  flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
  ```

## Building the Release APK

The release app talks to the local backend over plain HTTP, like the debug app. Requests and profile photos go through Dart's own HTTP client, so no extra Android network setting is needed. The APK is signed with the debug key, which is enough for installing it directly.

```powershell
# Default Android emulator release APK (connects to http://10.0.2.2:8000/api/v1)
flutter build apk --release

# Physical Android device on the same Wi-Fi network
flutter build apk --release --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
```

The output APK is generated at `build/app/outputs/flutter-apk/app-release.apk` (gitignored — never commit APKs or signing keys). To regenerate Android launcher icons after changing `assets/icon/`, run `dart run flutter_launcher_icons`.

## Automated Tests

```powershell
flutter analyze
flutter test
```

All **18 test files** run 100% offline using in-memory fakes and `sqflite_common_ffi` (no running backend required):

| Test File | Scope | Covers |
| :--- | :---: | :--- |
| `test/money_test.dart` | Unit | Turkish Lira formatting, signs, parsing, and input conversions (`₺1.250,00`) |
| `test/models_test.dart` | Unit | JSON round trips, avatar URL resolution, and missing/`null` field safety |
| `test/repository_test.dart` | Unit | Endpoint paths, headers, payloads, `422` field errors, and multipart avatar upload |
| `test/api_client_test.dart` | Unit | `401` / `403 ACCOUNT_INACTIVE` session revocation, stale-token guards, and `CancelToken` timeout |
| `test/persistence_storage_test.dart` | Unit | `SqfliteCacheStore` (`sqflite_common_ffi`) & `InMemoryCacheStore`, corrupt DB/row recovery, `UiStateStorage`/`ThemeStorage`/`SessionStorage`, multi-user isolation |
| `test/phone_number_test.dart` | Unit + Widget | Phone normalization & validation parity with backend + `EditProfileScreen` rejection |
| `test/saved_cards_test.dart` | Unit + Widget | `PaymentCardsController`, `ExpiryInputFormatter`, Saved Cards CRUD UI, Deposit card picker & 4xx key rotation |
| `test/offline_caching_test.dart` | Unit + Widget | On-device transaction filter parity, offline cold start across all screens/filters, `OfflineBanner`, write-through persistence, reconnect/resume auto-sync, multi-user isolation, fast offline logout |
| `test/app_flow_test.dart` | Widget | End-to-end Login → Home → Deposit, Services → Top up, Transactions, Edit Profile, Simulation tools |
| `test/auth_forms_test.dart` | Widget | Repeated submit protection and unexpected error display on auth forms |
| `test/change_password_test.dart` | Widget | Change password mismatch validation, confirmation dialog, submission, and error handling |
| `test/dark_mode_test.dart` | Widget | Dark Mode toggle persistence and startup restoration |
| `test/home_services_states_test.dart` | Widget | Loading, empty, error, pull-to-refresh states, and default simulation fare sync |
| `test/profile_photo_test.dart` | Widget | Staged gallery/camera photo pick, 2 MB limit, confirmation diff, and partial-failure retry |
| `test/session_end_test.dart` | Widget | Expired `401`, inactive `403`, and Log Out navigation reset & state clearing |
| `test/small_screen_test.dart` | Widget | `320×568` small-screen & `1.5×` text-scale rendering across Home, SUCard & Security, and Card Form |
| `test/top_up_limit_test.dart` | Widget | `₺50.000` top-up cap, `Max` chip behavior, and network-retry vs 4xx idempotency-key handling |
| `test/ui_state_restore_test.dart` | Widget | Last selected bottom tab and transaction filter persistence & reset on session end |

## Known Limitations

- **Read-only offline mode:** Cached balances, transactions, and saved cards remain viewable offline, while financial mutations and card/profile edits require connectivity.
- **First login requires connectivity:** Initial sign-in must reach the Laravel API before local caching is populated.
- **Offline profile avatars:** After a cold offline restart, profile avatars fall back to user initials until connectivity returns.
- **Simulated payments:** Bank deposits, funding cards, and SUCard taps are simulated; physical NFC linking and in-app card freeze are outside v1.0 scope.
