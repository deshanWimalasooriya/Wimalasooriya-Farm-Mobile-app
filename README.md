<div align="center">

<!-- Animated Wave Header Banner -->
<img src="https://capsule-render.vercel.app/api?type=waving&color=0:0B3D2E,50:198754,100:D4AF37&height=210&section=header&text=Wimalasooriya%20Farms%20Admin&fontSize=42&fontColor=FFFFFF&fontAlignY=38&desc=Enterprise%20Poultry%20Operations%20%E2%80%A2%20Finance%20%E2%80%A2%20Equity%20Command%20Center&descSize=16&descAlignY=60&descColor=F8F9FA&animation=fadeIn" width="100%" alt="Wimalasooriya Farms Admin Banner" />

<br />

<img src="assets/logo/Corporate_logo_design_for_farm_9c195630.jpg" width="96" height="96" alt="Wimalasooriya Farms Crest" style="border-radius: 50%;" />

<br />

<!-- Animated Typing SVG Subtitles -->
<a href="https://github.com/Wimalasooriya-Farm">
  <img src="https://readme-typing-svg.demolab.com?font=Inter&weight=600&size=20&duration=3200&pause=900&color=D4AF37&center=true&vCenter=true&multiline=false&width=760&height=42&lines=Central+Operations+Command+Center+for+Wimalasooriya+Farms;Flock%2C+Finance%2C+Fleet%2C+Bulk+Orders+%26+Labor+Management;Shareholder+Approvals%2C+Dividend+Cycles+%26+Egg+Bag+Fulfillment;Master+Firestore+Security+Rules+%26+In-App+OTA+Release+Updater" alt="Typing SVG" />
</a>

<br />

<!-- Tech Stack & Release Badges -->
![Flutter](https://img.shields.io/badge/Flutter-Mobile%20Admin-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.11.3-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%26%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)
![Android](https://img.shields.io/badge/Android-API%2021%2B%20%7C%20JVM%2017-3DDC84?style=for-the-badge&logo=android&logoColor=black)
![Release](https://img.shields.io/badge/Release-v1.0.2%2B3-198754?style=for-the-badge&logo=semanticrelease&logoColor=white)

</div>

---

## 1. Project Overview & 3-App Ecosystem Hub

**Wimalasooriya Farms Admin App** (`wimalasooriya_farm`, Android package `com.wimalasooriya.wimalasooriya_farm`) is the **central administrative command center** for poultry production, financial accounting, wholesale fulfillment, fleet & workforce governance, commercial shop loyalty, and private equity operations at **Wimalasooriya Farms (Kurunegala)**.

Because this repository owns the authoritative admin workflows across every operational collection, it also serves as the **single source of truth for `firestore.rules`**, enforcing unified Role-Based Access Control (RBAC) across the 3-app Firebase suite:

| Application | Repository | Primary Audience | Core Responsibility |
| :--- | :--- | :--- | :--- |
| **1. Admin App** *(this repo)* | `Wimalasooriya-Farm-Mobile-app` | Farm Owners & Managers | Full farm ledger, flock & fleet control, bulk & shop fulfillment, shareholder onboarding & dividend distribution, live support, OTA updates, and **master `firestore.rules`** |
| **2. Customer App** | `Wimalasooriya-Farm-Customerx-app` | Commercial Shops & Wholesale Buyers | Live wholesale order placement, real-time status tracking, loyalty badge tiering, and Egg Bag bonus redemptions |
| **3. Shareholder App** | `Wimalasooriya-Farm-Shareholder-s-app` | Farm Investors & Equity Holders | Self-registration onboarding, live portfolio valuation, dividend statements, buy-more / exit share requests, and investor support |

> [!NOTE]
> Role-based routing at startup ([`lib/main.dart`](lib/main.dart)) blocks non-administrative accounts (`customer`, `shareholder`, `investor`) from entering the management workspace and directs them to their dedicated client applications.

---

## 2. Interactive System & Cross-App Architecture

```mermaid
flowchart LR
    subgraph ADMIN["Wimalasooriya Farms Admin App (Master Hub)"]
        OPS["Operations & Ledger: Flock, Finance, Fleet, Team & QR ID Cards"]
        B2B["Customer Lifecycle: Bulk Orders, Shops Map, History & Egg Bag Claims"]
        EQ["Investor Governance: Pending Approvals, Dividends & Share Requests"]
        SUP["Support Inbox & OTA Checker: farm_settings/app_config + main_settings"]
    end

    subgraph FB["Firebase Cloud Platform & Master firestore.rules"]
        AUTH["Firebase Authentication"]
        FS_OPS[("farm_metrics, flock_ledger, egg_logs, financial_ledger, workers, vehicles, bulk_orders, activity_logs")]
        FS_CUST[("users, orders, egg_bag_claims, notifications")]
        FS_EQ[("shareholders, farm_settings/equity, monthly_profit_logs, dividend_cycles, dividend_payouts, share_requests")]
        FS_CHAT[("support_chats + messages, farm_settings")]
    end

    subgraph CLIENTS["Connected Client Applications"]
        CUST_APP["Customer App (Wimalasooriya-Farm-Customerx-app)"]
        SH_APP["Shareholder App (Wimalasooriya-Farm-Shareholder-s-app)"]
    end

    ADMIN --> AUTH
    OPS --> FS_OPS
    B2B --> FS_CUST
    EQ --> FS_EQ
    EQ --> FS_CUST
    SUP --> FS_CHAT

    FS_CUST <--> CUST_APP
    FS_EQ <--> SH_APP
    FS_CHAT <--> CUST_APP
    FS_CHAT <--> SH_APP
    AUTH <--> CUST_APP
    AUTH <--> SH_APP
```

---

## 3. Core Operational Modules (`lib/screens/` & `lib/widgets/`)

Every module below maps directly to verified screens, services, and custom UI widgets in this codebase:

- **Executive Dashboard & Daily Tasks** — [`dashboard_screen.dart`](lib/screens/dashboard_screen.dart), [`home_screen.dart`](lib/screens/home_screen.dart), [`activity_log_screen.dart`](lib/screens/activity_log_screen.dart), [`scrollable_chart_viewport.dart`](lib/widgets/scrollable_chart_viewport.dart)
  - Horizontally scrollable `fl_chart` production vs. sales and income vs. expense analytics across Weekly, Monthly, and Yearly ranges with pinned Y-axes and PDF/CSV report exports.
  - Operational home KPIs, interactive Daily Operational Tasks checklist, live Farm Notification alerts, and a searchable multi-category `activity_logs` audit trail.
- **Flock & Production Management** — [`flock_screen.dart`](lib/screens/flock_screen.dart), [`flock_size_chart_card.dart`](lib/widgets/flock_size_chart_card.dart)
  - Executive **Flock Size Over Time** card with `7D` / `30D` / `90D` / `1Y` / `All` range filters, tabular-figure KPIs, and interactive tooltips.
  - Batch hen additions/removals, Daily Egg Yield logging, and Home Usage / Breakage reductions with atomic `farm_metrics/inventory` updates and SnackBar Undo rollback.
- **Farm Finance, Profit Logs & Dividend Cycles** — [`finance_screen.dart`](lib/screens/finance_screen.dart)
  - Dedicated workflows for Egg Sales (editable unit price & live calculation), Staff Salary Payments, Vehicle & Factory Maintenance, and Feed/Medicine catalog expenses.
  - Live Net Profit summary card, chronological Monthly Profit cards linking straight into dividend distribution, and recent-transaction Undo support.
- **Commercial Bulk Orders & Egg Bag Fulfillment** — [`bulk_orders_screen.dart`](lib/screens/bulk_orders_screen.dart), [`admin_shops_screen.dart`](lib/screens/admin_shops_screen.dart), [`admin_panel_screen.dart`](lib/screens/admin_panel_screen.dart)
  - Commercial Bulk Order dispatch lifecycle synced into the financial ledger (`bulk_orders`).
  - Shop **Egg Bag Claims** approval & fulfillment with atomic egg inventory deduction, plus executive metallic custom-painted **Loyalty Badge Icons** and tier guide ([`loyalty_badge_icon.dart`](lib/widgets/loyalty_badge_icon.dart), [`loyalty_badge_guide_sheet.dart`](lib/widgets/loyalty_badge_guide_sheet.dart)).
  - System configuration console (`admin_panel_screen.dart`) for company metadata, default egg pricing, hen capacity, daily task management, and catalog curation.
- **Shop Registry, Customer History & Route Map** — [`admin_shops_screen.dart`](lib/screens/admin_shops_screen.dart), [`customer_registration_screen.dart`](lib/screens/customer_registration_screen.dart), [`customer_history_screen.dart`](lib/screens/customer_history_screen.dart), [`customer_map_screen.dart`](lib/screens/customer_map_screen.dart), [`customer_home_screen.dart`](lib/screens/customer_home_screen.dart)
  - Interactive `flutter_map` (`latlong2`) shop & farm route map equipped with [`MapNorthLockButton`](lib/widgets/map_north_lock_button.dart) for North-Up rotation locking.
  - One-Tap native dialer calling via [`phone_call_helper.dart`](lib/utils/phone_call_helper.dart), shop order approval/cancellation workflows, and customer order history.
- **Fleet & Delivery Logistics** — [`fleet_screen.dart`](lib/screens/fleet_screen.dart)
  - Vehicle registry, Fleet Groups, driver assignments, per-vehicle `maintenance_history` sub-collection tracking, and Sri Lankan legal compliance alerts (Insurance, Revenue License, Eco Test, and Fitness Certificate expiry windows).
- **Team, Labor & Digital Worker ID Cards** — [`team_labor_screen.dart`](lib/screens/team_labor_screen.dart), [`worker_id_card_preview.dart`](lib/widgets/worker_id_card_preview.dart)
  - Worker onboarding, dynamic custom roles, Labor Groups, QR-coded payroll execution, and exportable PNG/shared digital corporate ID cards (`screenshot` + `share_plus`).
- **Shareholder Approvals, Equity & Real-Time Support Chat** — [`shareholders_screen.dart`](lib/screens/shareholders_screen.dart), [`support_chat_screen.dart`](lib/screens/support_chat_screen.dart), [`shareholder_report_service.dart`](lib/services/shareholder_report_service.dart), [`user_profile_screen.dart`](lib/screens/user_profile_screen.dart)
  - **Live Pending Shareholder Sign-Ups**: Streams `users` where `role == 'shareholder'` alongside active `shareholders` docs, enabling one-tap **Approve** (atomic transaction creating `shareholders/{uid}` with optional starting shares & updating `farm_settings/equity`) or **Reject** confirmation.
  - 4-tab Equity workbench (**Overview**, **Profits & Payouts**, **Share Requests**, **Audit Ledger**) with PDF equity/dividend reports (`pdf` + `printing`).
  - Unified real-time Support Chat Inbox & Threads segmented across `Internal`, `Customers`, and `Shareholders` with live unread counters.
- **Remote Update Checker & Master Security Rules** — [`admin_update_checker_service.dart`](lib/services/admin_update_checker_service.dart), [`firestore.rules`](firestore.rules)
  - Semantic version checker against Firestore `farm_settings/app_config` (falling back to `farm_settings/main_settings`) supporting optional and forced update prompts via `package_info_plus` and `url_launcher`.
  - Centralized Firestore security rules governing all 3 apps (`users`, `shareholders`, `egg_bag_claims`, `orders`, `activity_logs`, `support_chats`, and operational ledgers).

---

## 4. Animated UI Walkthrough & Mobile Screens Gallery

<div align="center">

### Live Admin Walkthrough

<img src="docs/media/admin_walkthrough.gif" width="280" alt="Wimalasooriya Farms Admin App Walkthrough" />

<br />
<br />

### Mobile Screens Showcase

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/media/admin_dashboard.png" width="210" alt="Executive Dashboard" /><br />
      <strong>1. Executive Dashboard</strong>
    </td>
    <td align="center" width="25%">
      <img src="docs/media/flock_finance.png" width="210" alt="Flock and Finance" /><br />
      <strong>2. Flock &amp; Finance</strong>
    </td>
    <td align="center" width="25%">
      <img src="docs/media/orders_customers.png" width="210" alt="Orders Egg Bags and Shops" /><br />
      <strong>3. Orders, Egg Bags &amp; Shops</strong>
    </td>
    <td align="center" width="25%">
      <img src="docs/media/shareholders_chat.png" width="210" alt="Shareholder Approvals and Support Chat" /><br />
      <strong>4. Shareholder Approvals &amp; Support Chat</strong>
    </td>
  </tr>
</table>

<details>
<summary><strong>Preview Existing Interface Captures (assets/interface/)</strong></summary>
<br />
<table>
  <tr>
    <td align="center"><img src="assets/interface/Dashboard.jpeg" width="170" alt="Dashboard Capture" /><br /><sub>Dashboard</sub></td>
    <td align="center"><img src="assets/interface/Flock.jpeg" width="170" alt="Flock Capture" /><br /><sub>Flock &amp; Eggs</sub></td>
    <td align="center"><img src="assets/interface/Finance.jpeg" width="170" alt="Finance Capture" /><br /><sub>Financial Ledger</sub></td>
    <td align="center"><img src="assets/interface/Home.jpeg" width="170" alt="Home Capture" /><br /><sub>Operations Home</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="assets/interface/login.jpg" width="170" alt="Login Capture" /><br /><sub>Login</sub></td>
    <td align="center"><img src="assets/interface/nav%20bar.jpg" width="170" alt="Navigation Bar Capture" /><br /><sub>Curved Nav Bar</sub></td>
    <td align="center"><img src="assets/interface/Side%20menu%20bar.jpeg" width="170" alt="Side Menu Capture" /><br /><sub>Admin Drawer</sub></td>
    <td align="center"><sub>Drop updated captures into <code>docs/media/</code> (<a href="docs/media/README.md">media guide</a>)</sub></td>
  </tr>
</table>
</details>

</div>

---

## 5. Master Firestore Collections & Security Architecture

This repository maintains [`firestore.rules`](firestore.rules) centrally so **one deployment** governs access across Admin, Customer, and Shareholder apps without schema drift or privilege escalation:

- Role helper functions (`isSignedIn()`, `userRole()`, `isAdmin()`) validate callers via `users/{request.auth.uid}`.
- Self-service customers can create `Pending` orders, trigger atomic `egg_bag_claims` (`eggBagBalance` / `totalEggBagClaimed` validation inside `isValidEggBagClaimUpdate()`), and access only their own `support_chats/customer_{uid}` threads.
- Investors can read their own `shareholders/{uid}`, `shareholder_monthly_dividends`, `dividend_settlements`, `dividend_payouts`, create `share_requests`, and message via `support_chats/shareholder_{uid}`.
- Only authenticated admins (`admin`, `manager`, `owner` roles) can write financial, inventory, equity, approval, and configuration documents, while `activity_logs` is append-only (`allow update, delete: if false;`).

| Collection / Path | Access Scope | Purpose in Ecosystem |
| :--- | :--- | :--- |
| `users/{uid}` | Self read/safe update; Admin full access | Unified profiles, roles (`Admin`, `Customer`, `shareholder`), shop coordinates, loyalty balance, and pending approval status |
| `shareholders/{uid}` | Owner investor read; Admin read/write | Active shareholder cap-table profiles (`sharesOwned`, `totalInvestedLkr`, bank details, dividend balances, `joinedAt`) |
| `monthly_profit_logs` | Signed-in read; Admin write | Confirmed monthly and quarterly farm profit distributions linked to equity payouts |
| `dividend_cycles` | Signed-in read; Admin write | Declared quarterly/periodic dividend pool cycles and allocation metadata |
| `dividend_payouts` | Investor-scoped read; Admin write | Per-shareholder payout entitlements generated per dividend cycle |
| `share_requests` | Investor create/read own; Admin resolve | Buy-more and buy-back / exit requests resolved atomically by Admin |
| `orders` | Customer create/read own; Admin full access | B2B wholesale shop egg orders, status workflow, and delivery assignment |
| `egg_bag_claims` | Customer create/read own; Admin fulfill | Loyalty free-egg bag redemptions tied to atomic stock & balance updates |
| `support_chats` | Admin + thread participant / UID-scoped | Real-time multi-channel messaging (`Internal`, `Customer`, `Shareholder`) with `messages` sub-collections |
| `activity_logs` | Admin read & create only (immutable) | Crash-proof audit trail across Flock, Finance, Orders, Loyalty, Equity, Support, and Settings |
| `farm_settings` | Signed-in read; Admin write | Global settings (`main_settings`, `app_config` OTA versioning, `equity` pool & cap configuration) |

Additional Admin operational collections managed via `DatabaseService` & `EquityService`: `farm_metrics` (`current`, `inventory`, `shareholder_summary`), `flock_ledger`, `egg_logs`, `financial_ledger`, `feed_medicine_logs`, `workers`, `labor_groups`, `salary_payments`, `vehicles` (plus `maintenance_history`), `vehicle_groups`, `bulk_orders`, `daily_tasks`, `share_transactions`, `dividend_settlements`, `shareholder_monthly_dividends`, and `notifications`.

---

## 6. Tech Stack, Directory Tree & Release Build Guide

### Verified Dependencies (`pubspec.yaml`)

| Category | Packages & Versions | Usage |
| :--- | :--- | :--- |
| **Core Framework** | `flutter` (SDK), Dart `^3.11.3`, `cupertino_icons: ^1.0.8` | Cross-platform Material 3 UI & runtime |
| **State Management** | `flutter_riverpod: ^2.6.1` | Reactive stream/state providers (`farm_providers.dart`) |
| **Firebase Backend** | `firebase_core: ^5.1.0`, `cloud_firestore: ^7.1.0`, `firebase_auth: ^7.0.1` | Authentication, secondary user provisioning & atomic Firestore transactions |
| **Charts & Maps** | `fl_chart: ^1.3.1`, `flutter_map: ^7.0.2`, `latlong2: ^0.9.1` | Horizontally scrollable dashboard analytics, flock trends & North-locked shop maps |
| **Documents & QR** | `pdf: ^3.11.1`, `printing: ^5.13.4`, `qr_flutter: ^4.1.0`, `screenshot: ^3.0.0`, `share_plus: ^10.1.4` | Equity/dashboard PDF reports, worker QR ID cards & file sharing |
| **System & UI Helpers** | `google_fonts: ^8.2.1`, `intl: ^0.20.3`, `shared_preferences: ^2.5.6`, `connectivity_plus: ^6.1.3`, `package_info_plus: ^8.1.2`, `url_launcher: ^6.3.1`, `path_provider: ^2.1.5` | Typography, formatting, offline monitoring, OTA version checks & one-tap calling |

### Repository Structure

```text
Wimalasooriya-Farm-Mobile-app/
├── android/
│   └── app/build.gradle.kts        # Android config (JVM 17, applicationId, release signing via key.properties)
├── assets/
│   ├── interface/                  # Reference UI screenshots (Dashboard, Flock, Finance, Home, Login, Nav)
│   └── logo/                       # Corporate farm crest (Corporate_logo_design_for_farm_9c195630.jpg)
├── docs/
│   └── media/                      # UI walkthrough GIF & 4-column showcase image targets (+ media guide)
├── lib/
│   ├── core/
│   │   ├── constants/              # Asset paths (app_assets.dart)
│   │   ├── theme/                  # Dark/light palettes, Material theme & Riverpod theme provider
│   │   └── widgets/                # Curved bottom nav bar, admin drawer & custom vector icons
│   ├── models/                     # equity_models.dart, farm_models.dart
│   ├── providers/                  # Unified Riverpod stream & filter providers (farm_providers.dart)
│   ├── screens/                    # 21 feature screens (Dashboard, Flock, Finance, Orders, Shops, Fleet, Team, Equity, Chat, Audit)
│   ├── services/                   # Database, Auth, Equity, Support Chat, Activity Log, PDF Report & OTA Update services
│   ├── utils/                      # SnackBar alerts & one-tap phone dialer helper
│   └── widgets/                    # Flock chart card, scrollable chart viewport, North-lock toggle, Loyalty badges, Worker ID card
├── test/                           # Unit & 360dp responsive widget test suites
├── firestore.rules                 # Master RBAC security rules for Admin, Customer & Shareholder apps
└── pubspec.yaml                    # App metadata (v1.0.2+3) & dependencies
```

### Local Setup, Verification & Signed Release APK (PowerShell)

1. **Clone & Install Dependencies**
   ```powershell
   git clone https://github.com/Deshan2002-11/Wimalasooriya-Farm-Mobile-app.git
   Set-Location Wimalasooriya-Farm-Mobile-app
   flutter pub get
   ```

2. **Run in Development**
   ```powershell
   flutter run
   ```

3. **Static Analysis & Test Verification**
   ```powershell
   flutter analyze --no-pub
   flutter test --no-pub test/pending_shareholder_approval_test.dart test/quarterly_dividend_logic_test.dart test/finance_overflow_test.dart test/dashboard_scroll_and_logs_test.dart test/loyalty_badge_and_call_test.dart test/map_north_lock_test.dart test/flock_chart_logic_test.dart test/loyalty_and_egg_bag_test.dart test/egg_reduction_model_test.dart test/version_comparison_test.dart
   ```

4. **Build Signed Universal Release APK**
   - Ensure `android/key.properties` is configured (`keyAlias`, `keyPassword`, `storeFile`, `storePassword`) as read by [`android/app/build.gradle.kts`](android/app/build.gradle.kts).
   ```powershell
   flutter build apk --release
   ```
   Output APK location: `build\app\outputs\flutter-apk\app-release.apk`.

---

<div align="center">

<!-- Animated Wave Footer -->
<img src="https://capsule-render.vercel.app/api?type=waving&color=0:D4AF37,50:198754,100:0B3D2E&height=120&section=footer&text=Wimalasooriya%20Farms%20%E2%80%A2%20Kurunegala&fontSize=18&fontColor=FFFFFF&fontAlignY=72&animation=fadeIn" width="100%" alt="Wimalasooriya Farms Footer" />

</div>
