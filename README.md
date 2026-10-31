# DHA'N (ظعن)

**A social travel discovery and planning app built with Flutter.**

DHA'N helps travelers find places, share their experiences, build travel lists and plan trips, all in one place.

**Course project:** Application Programming  
**Author:** Mohammed Al Ahmari

---

## Features

- **Accounts:** sign up and log in with email or username, or explore with the demo profile. Passwords are salted and hashed (SHA-256) and accounts are stored on the device.
- **Home feed:** posts and experiences from travelers you follow, with filters (Following, For you, Hidden gems, Top rated).
- **Explore:** search countries, cities and places, and browse by category, by region and by city.
- **Explore lists:** ten ready-made lists at the top of Explore, each with its own results page: Attractions, Historical Places, Hidden Gems, Restaurants, Places to Stay, UNESCO (World Heritage), Beaches (best beaches), Hiking (hiking and trails), Family (family days out) and Free (free to visit).
- **Islamic heritage:** a dedicated section for mosques and Islamic heritage sites.
- **Recommendations from two sources:** DHA'N picks (the best-rated places on the platform), suggested by travelers, and places from friends who have been there.
- **Historical places, hidden gems, where to eat and best places to stay:** dedicated sections with "See all" pages.
- **Traveler photos and popular travel lists:** photos shared with reviews and public lists from the community, plus travelers to follow.
- **196 countries:** browse and search every country, filter by continent, and open a country page with its cities and places.
- **Large places database:** over 1,000 places in more than 250 cities. Categories are attractions, historical places, hidden gems, restaurants and places to stay.
- **Filters and sorting:** narrow places by country and city, and sort by popular, top rated, most reviewed or A to Z.
- **Halal restaurants:** a "Halal only" filter and a green HALAL badge on restaurants. Halal status is community-reported, so travelers should confirm with the restaurant.
- **Reviews and experiences:** write reviews with a star rating and attach photos from the camera or gallery.
- **Profile:** follow and unfollow travelers, visited places, saved places, favorite destinations (up to four) and favorite countries.
- **Travel Lists:** create and share lists of places for cities or countries.
- **Trip Planner:** pick a country, filter by city, category, budget, minimum rating, halal and who recommends the place (DHA'N picks or other travelers), choose places, set dates and create the trip.
- **Open in Maps:** open any place in Google Maps.
- **English and Arabic:** switch the app language at any time (with right-to-left layout).
- **Two themes:** Festive (light) and Midnight (dark), switchable by the user.

Travel Lists and Trip Plans are separate concepts. Places to stay and restaurants are shown as recommendations and tips only. The current version has no flights, hotel booking or payments (booking is planned for a future version, see below).

## Tech stack

| Part | Technology |
| --- | --- |
| Framework | Flutter 3 (Dart 3) |
| UI | Material 3 with a custom theme (`ThemeExtension`) |
| Fonts | `google_fonts` |
| State | `ChangeNotifier` and `ValueNotifier` |
| Local storage | `shared_preferences` (accounts and session) |
| Passwords | `crypto` (salted SHA-256) |
| Photos | `image_picker` |
| Links and maps | `url_launcher` |
| Localization | `flutter_localizations` (English and Arabic) |
| Place images | Wikipedia REST API, loaded at runtime |
| Target platforms | Android and iOS (one Flutter codebase) |

## Project structure

```
dhaan_app/
├── lib/
│   └── main.dart            # Application code (theme, models, data, state, auth, screens)
├── assets/
│   └── branding/            # App logo and icons (logo.png, icon.png, icon_rounded.png, play_store_512.png)
├── test/
│   └── widget_test.dart     # Flutter test file
├── android/                 # Android platform project and Gradle configuration
├── build/                   # Generated build output (not committed)
├── .dart_tool/              # Generated Dart tooling files (not committed)
├── .idea/                   # IDE settings (not committed)
├── pubspec.yaml             # Project metadata, dependencies and assets
├── pubspec.lock             # Locked dependency versions
├── analysis_options.yaml    # Dart lint rules
├── .metadata                # Flutter project metadata
├── .gitignore               # Files excluded from Git
└── README.md                # This file
```

`lib/main.dart` is organized in sections: theme and colors, models (`Place`, `City`, `Country`, `Review`, `Post`, `Trip`, `TravelList`, `Account`), data (places, cities, countries), `AppState`, `Auth`, shared widgets, and the screens (Welcome, Login, Sign up, Home, Explore, Category, City, Country, Place, Trips, Trip Builder, Lists, Profile).

## How to run

Requirements: [Flutter SDK](https://docs.flutter.dev/get-started/install), Android Studio (for the emulator) or a physical Android phone, and VS Code (optional).

```bash
# 1. Clone the repository
git clone https://github.com/Mohammed-Al-Ahmari/dhan-app.git
cd dhan-app

# 2. Install dependencies
flutter pub get

# 3. Start an Android emulator (or connect a phone with USB debugging), then run
flutter run
```

## Deployment method

DHA'N is built with Flutter, so the same code targets both Android and iOS. The current version is built and tested on Android.

**1. Build a release APK**

```bash
flutter build apk --release
```

The file is created at `build/app/outputs/flutter-apk/app-release.apk`.

**2. Install on a device**

Copy the APK to an Android phone, open it and allow installation from this source. It can also be installed on the emulator with `flutter install`.

**3. Publish on Google Play (future step)**

1. Create a Google Play Developer account.
2. Create a signing key and configure it in `android/app/build.gradle`.
3. Build an app bundle with `flutter build appbundle --release`.
4. Upload the `.aab` file in the Play Console and complete the store listing (the 512 px icon is in `assets/branding/play_store_512.png`).

**4. Publish on iOS (future step)**

Building for iOS requires a Mac with Xcode and an Apple Developer account.

1. Open the project on a Mac and run `flutter build ios --release`.
2. Archive and upload the app with Xcode, then distribute it through TestFlight and the App Store.

## Future improvements

- **Hotel and restaurant booking:** today places to stay and restaurants appear as recommendations only. A later version may let travelers book directly from the app, through partner booking services.
- **Backend and cloud sync:** a database and cloud authentication so posts, trips, lists and followers are saved and shared between users and devices.
- **iOS release:** test and publish the iPhone version alongside Android.
- **More data:** more places, reviews and verified halal information for every country.
- **Social features:** comments, likes, notifications and direct sharing of lists and trips.
- **Smarter planning:** automatic day-by-day itineraries and map routes for trips.

## Current limitations

- Accounts are stored on the device only. Posts, trips and lists reset when the app closes. Planned: a backend with a database and cloud authentication.
- Place photos are loaded from Wikipedia, so some places may show a placeholder.
- Halal information is community-reported and should be confirmed with the restaurant.
