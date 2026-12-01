# Product Catalog

Flutter take-home technical test for the **Flutter Developer** position.

A catalog app that lists products from a public API, with search, pagination,
pull to refresh, and full CRUD backed by form validation.

---

## Requirements

- Flutter **3.50** or newer (built and tested on 3.50.0, Dart 3.14)
- Dart SDK `^3.14.0`
- Android SDK for building an APK, or Xcode for iOS

Check your setup:

```bash
flutter doctor
```

## Installation

```bash
git clone <repository-url>
cd product_catalog
flutter pub get
```

## Running

```bash
# On a connected device or emulator
flutter run

# Specific device
flutter devices
flutter run -d <device-id>
```

### Verifying UI states

The loading, empty, and error views are hard to observe against a live API,
since it is almost always reachable and the first load finishes in well under a
second. To inspect them, type one of these exact words into the search field:

| Type this | You get |
|---|---|
| `loading` | Skeleton loaders |
| `empty` | Empty state |
| `error` | Error state with a retry button |

Typing anything else searches normally. The shortcut lives in
`ProductListProvider._fetchFirstPage()` and is a small, clearly-commented block,
so it is easy to remove if you would rather not ship it.

A real error state can also be reproduced by enabling airplane mode and pulling
to refresh.

## Building the APK

```bash
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

For a smaller, per-architecture build:

```bash
flutter build apk --release --split-per-abi
```

## Tests

```bash
flutter test
```

46 tests covering the data layer, the state holder, and the UI.

```bash
flutter analyze     # static analysis
```

---

## Architecture

Clean Architecture, split into three layers with a strict dependency rule:
`presentation → domain ← data`. The domain layer has no knowledge of Flutter,
HTTP, or JSON.

```
lib/
├── core/
│   ├── di/dependency_injection.dart      # manual wiring
│   ├── error/app_exception.dart          # typed failures
│   └── theme/app_theme.dart
├── domain/                               # pure Dart, no dependencies
│   ├── entities/                         # Product, PaginatedProducts
│   ├── repositories/                     # ProductRepository (contract)
│   └── usecases/                         # one class per operation
├── data/
│   ├── datasources/                      # remote (http), local (prefs)
│   ├── models/                           # ProductModel (JSON DTO)
│   └── repositories/                     # ProductRepositoryImpl
└── presentation/
    ├── providers/                        # ProductListProvider
    ├── screens/                          # list, form, detail
    └── widgets/                          # card, skeleton, state views
```

**Data flow for the list screen:**

```
ProductListScreen
  → ProductListProvider (ChangeNotifier)
    → GetProducts / SearchProducts / CreateProduct / …
      → ProductRepository (contract)
        → ProductRepositoryImpl
          → ProductRemoteDataSource (http) + ProductLocalDataSource (prefs)
```

### Data model

`Product`: `id`, `title`, `description`, `category`, `price`, `stock`,
`rating`, `thumbnail`, `brand?`

`ProductModel` mirrors the API's JSON shape and converts to `Product`. Keeping
them separate means a change to the API contract stays inside one file.

### Package choices

| Package | Why |
|---|---|
| `http` | Required by the brief |
| `provider` | Required by the brief |
| `shared_preferences` | Persists local CRUD changes (see Assumptions) |
| `share_plus` | Native share sheet for the detail screen |
| `intl` | Currency and number formatting |
| `material_ui` | Material widgets, the successor to `flutter/material.dart` in Flutter 3.50 |

---

## Features

### Required

| Feature | Implementation |
|---|---|
| List screen | `ProductListScreen`, 20 items per page |
| Clean Architecture | `domain` / `data` / `presentation`, dependencies point inward |
| `http` for requests | `ProductRemoteDataSource` is the only class that knows HTTP |
| `Provider` for state | `ProductListProvider extends ChangeNotifier` |
| Pull to refresh | `RefreshIndicator` → `refresh()` |
| Infinite scroll | `loadMore()` fires 400px from the bottom |
| Search | Debounced 400ms, delegated to the API |
| CRUD + validation | `ProductFormScreen`, 5 validated fields |
| Loading / empty / error | `ListStatus` enum, six states |

### Bonus

| Feature | Implementation |
|---|---|
| Detail screen + share | `ProductDetailScreen`, native share sheet |
| Skeleton loaders | `ShimmerBox` with an animated gradient |

### Extras

- Optimistic delete with rollback on failure
- Last-request-wins guard against out-of-order search responses
- Case-insensitive search with an inline explanation of non-obvious matches

---

## Assumptions and limitations

These are deliberate decisions, not oversights.

### 1. The API does not persist writes

`dummyjson.com` is a demo API. Its `POST` / `PUT` / `DELETE` endpoints return
plausible responses but **store nothing**. Without a workaround, a newly added
product would vanish on the next refresh.

`ProductLocalDataSource` keeps created, edited, and deleted products in
`SharedPreferences`, and `ProductRepositoryImpl` merges those changes over the
API response. CRUD therefore behaves consistently across restarts.

**To connect a real API:** delete the local data source, remove the merge step
in `ProductRepositoryImpl`, and the rest of the app is unchanged. This is
precisely what the repository abstraction is for.

### 2. Search matches the whole record, including the description

The API's search is a literal substring match across every field. A query like
`red` returns **Beef Steak** (via "p**red**erred") and **Eggs** (via
"ing**red**ient").

Rather than hide those results, each card states why it matched:

```
Red Lipstick
Beef Steak            ⓘ Matches product description
Red Tongs
```

See `ProductListProvider.matchReason()`. Search stays server-side so it covers
the full catalog rather than only the pages already loaded.

### 3. Search results are paginated by the API

The API reports a true `total` for a query, so infinite scroll works *within*
search results. The footer reads `Showing 20 of 194 matches` while searching.

### 4. A failed refresh keeps the existing list

If a refresh fails while products are on screen, the list is preserved and the
error appears as a snackbar. Showing a full error screen would discard data the
user is already reading. A failed *first* load still shows the error screen,
since there is nothing to preserve.

### 5. Not implemented

- **Authentication**: not requested by the brief
- **Offline cache of the catalog**: only CRUD changes are persisted
- **Image caching**: thumbnails are fetched by `Image.network` on each build

---

## Technical notes

### Concurrency

Two independent guards prevent stale data:

- `_requestId`: a response arriving after a newer request has started is
  discarded, so a slow search for `ph` cannot overwrite results for `phone`
- `loadMore()` ignores failures of a later page rather than clearing the list

### State management

`ProductListProvider` holds one `ListStatus` value:

| Status | UI |
|---|---|
| `initial` / `loading` | Skeleton loaders |
| `loadingMore` | List + spinner in the footer |
| `loaded` | List |
| `empty` | Empty view, with a "clear search" action when searching |
| `error` | Error view with a retry button |

Business logic lives in the provider; widgets only render state and forward
events.

---

## Project stats

| | |
|---|---|
| Dart source | ~2,740 lines across 23 files |
| Tests | ~1,080 lines, 46 tests |
| Layers | 3 (`domain`, `data`, `presentation`) |
