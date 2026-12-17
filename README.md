<p align="center">
  <img src="docs/icon.png" width="104" alt="BWeather icon" />
</p>

<h1 align="center">BWeather</h1>

<p align="center">
  Forecasts for your location and the places you care about.<br />
  Built with Flutter and powered by <a href="https://open-meteo.com">Open-Meteo</a>. Free, with no ads and no account.
</p>

<p align="center">
  <a href="https://bobby-techrepo.github.io/BWeather/"><b>Open the web app</b></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/Bobby-TechRepo/BWeather/releases/latest"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <a href="https://github.com/Bobby-TechRepo/BWeather/actions/workflows/ci.yml"><img src="https://github.com/Bobby-TechRepo/BWeather/actions/workflows/ci.yml/badge.svg" alt="CI status" /></a>
</p>

<p align="center">
  <img src="docs/screenshots/desktop.png" alt="Wide window: saved places and the forecast side by side over one sky" />
</p>

## Contents

[Features](#features) · [Screenshots](#screenshots) · [Platforms](#platforms) · [Getting started](#getting-started) ·
[Architecture](#architecture) · [Technology](#technology) · [Testing](#testing) · [Releases](#releases) ·
[Privacy](#privacy) · [Data sources](#data-sources)

## Features

**Forecasts**
- Current conditions, the next 24 hours and the next 7 days, as cards or a chart. Wide windows show
  the whole week, hour by hour, in one interactive chart.
- Wind, gusts, rain, pressure, cloud cover, dew point and humidity.
- Sunrise, sunset and the moon phase.
- Air quality, dust, UV index and pollen (pollen in Europe only).
- "3° warmer than usual": today compared with 20 years of weather at that place.
- Rain radar for the past 2 hours, and optional minute-by-minute rain.
- Practical tips for the day: what to wear, umbrella, sun protection, laundry.

**Places and trips**
- Your own location plus any number of cities. Reorder them by dragging, swipe to remove, undo.
- Trips with several stops: the forecast for each day, typical weather for days too far ahead to
  forecast, and a packing list.

**Comfort**
- Opens instantly with the last forecasts, also offline.
- Switch units (°C/°F, km/h, mph, m/s, knots, mm, inches) without downloading anything again.
- Light, dark or automatic theme that follows sunrise and sunset, with an animated sky that respects
  the system's reduced motion setting.
- Eight languages: English, French, Spanish, Simplified Chinese, Japanese, Hausa, Yorùbá and Igbo.
  The last three are drafts; corrections from native speakers are welcome.
- Layouts for phones, tablets and wide windows.

**Only on Android**
- Morning briefing, rain and severe weather alerts, and trip reminders.
- A home-screen widget.

## Screenshots

<p align="center">
  <img src="docs/screenshots/phone_forecast.png" width="200" alt="Forecast on a phone" />
  &nbsp;
  <img src="docs/screenshots/phone_dark.png" width="200" alt="Forecast at night, dark theme" />
  &nbsp;
  <img src="docs/screenshots/phone_locations.png" width="200" alt="Saved places" />
  &nbsp;
  <img src="docs/screenshots/phone_trip.png" width="200" alt="A trip with the forecast for each day" />
</p>

<p align="center">
  <img src="docs/screenshots/desktop_trip.png" alt="Wide window: a trip and its packing list in a floating panel over the forecast" />
  <br /><br />
  <img src="docs/screenshots/desktop_settings.png" alt="Wide window, dark theme: settings in a floating panel over the forecast" />
</p>

<p align="center"><sub>The weather in these pictures is sample data.</sub></p>

## Platforms

| Platform | How to get it | Notes |
|---|---|---|
| Android 8.0+ | `bweather.apk` | The main version, with alerts and the widget |
| Web | [Web app](https://bobby-techrepo.github.io/BWeather/) | Can be installed from the browser |
| Windows | `bweather-windows-setup.exe`, or the portable `bweather-windows.zip` | Unpack the ZIP and run `bweather.exe` |
| Linux x64 | `bweather-linux.tar.gz` | Unpack it and run `bweather` |

All files are on the [releases page](https://github.com/Bobby-TechRepo/BWeather/releases/latest).

## Getting started

### Requirements

- [Flutter](https://docs.flutter.dev/get-started/install) **3.47 or newer** (3.50 stable recommended),
  with Dart 3.13.4 or newer.
- For the platform you build:
  - **Android:** the Android SDK and JDK 17.
  - **Windows:** Visual Studio with *Desktop development with C++*, and Developer Mode switched on.
  - **Linux:** `clang cmake ninja-build pkg-config libgtk-3-dev libcurl4-openssl-dev`.
  - **Web:** Chrome or Edge.

You don't need any API keys.

### Run it

```bash
git clone https://github.com/Bobby-TechRepo/BWeather.git
cd BWeather
flutter pub get            # once, at the root: it also covers packages/ and plugins/

flutter run                # on a connected phone or emulator
flutter run -d chrome      # or: -d windows, -d linux
```

### Build it

```bash
flutter build apk --release        # or: appbundle, web, windows, linux
```

Android release builds use your own key if there is an `android/key.properties`, and the debug key
otherwise. The top of `android/app/build.gradle.kts` explains how to set it up.

## Architecture

The app has three layers. Each one only knows the layer below it.

```mermaid
flowchart TD
    UI["<b>User interface</b><br/>screens · pages · components"]
    C["<b>Cubits</b><br/>Weather · Trips · Cities · Settings · Main"]
    R["<b>bweather_repository</b><br/>app models, unit conversion"]
    A["<b>bweather_open_meteo_api</b><br/>HTTP client"]
    W["Open-Meteo · Nominatim · RainViewer · ipapi"]
    S[("Device storage<br/>hydrated_bloc")]
    P["<b>Services</b><br/>location · alerts · notifications · widget"]

    UI -->|calls| C
    C -->|new state| UI
    C --> R --> A --> W
    C <--> S
    C --> P
```

- **User interface:** widgets read state with `flutter_bloc` and call methods on the cubits. They
  never fetch forecasts themselves. Only the radar screen loads its own map.
- **Cubits:** hold the state and the rules, such as when a forecast is old enough to refresh. They
  emit reasons, not texts, and the interface translates them.
- **Repository package:** turns API answers into the app's own models (`City`, `Forecast`, ...) and
  converts units.
- **API package:** builds the requests and reads the answers. It knows nothing about the app.
- **Services:** wrap platform features behind small classes, so tests can replace them.

### Decisions worth knowing

- **Places have a stable key.** They are never found by their position in the list, so adding or
  removing cities while requests are running can't mix them up.
- **Saved first, then fresh.** The last forecasts are shown at once. Anything older than 15 minutes is
  refreshed at launch, when the app comes back, and when the connection returns.
- **Forecasts are stored once, in metric** units, and converted on the device.
- **Wide windows keep the forecast in view.** From 1024 px, saved places and the forecast share one
  sky, and Trips and Settings float over the right side, each with its own navigator.

[Development notes](docs/DEVELOPMENT.md) has the details: translations, units, alerts, the widget,
screen sizes, fonts and crash reports.

### Project layout

```
lib/
  main.dart              Start-up: storage and crash reporting
  app.dart               Root widget: repository, cubits, theme and routes
  screens/  pages/       Full screens, and the tabs of the main screen
  components/            Reusable widgets
  states/                Cubits and their states
  services/              Location, alerts, notifications, home-screen widget, crash reports
  utils/                 Theme, routes, formatting, weather codes, sun and moon
  l10n/                  Translations (.arb) and the generated code
packages/
  bweather_open_meteo_api/   HTTP client for all weather services
  bweather_repository/       App models and unit conversion
plugins/
  liquid_pull_refresh/   Pull-to-refresh widget
files/                   Weather icons and animations
test/                    Unit and layout tests
docs/                    Development notes, release checklist, privacy policy
```

## Technology

| Area | Used |
|---|---|
| App | [Flutter](https://flutter.dev) and Dart, with Material 3 from [`material_ui`](https://pub.dev/packages/material_ui) |
| State | [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) (cubits), [`equatable`](https://pub.dev/packages/equatable) |
| Storage | [`hydrated_bloc`](https://pub.dev/packages/hydrated_bloc) |
| Location and network | [`geolocator`](https://pub.dev/packages/geolocator), [`connectivity_plus`](https://pub.dev/packages/connectivity_plus) |
| Radar map | [`flutter_map`](https://pub.dev/packages/flutter_map) |
| Alerts and widget (Android) | [`workmanager`](https://pub.dev/packages/workmanager), [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications), [`home_widget`](https://pub.dev/packages/home_widget) |
| Layout | [`responsive_framework`](https://pub.dev/packages/responsive_framework) |
| Look | [`google_fonts`](https://pub.dev/packages/google_fonts) (Inter, Outfit), [`flutter_svg`](https://pub.dev/packages/flutter_svg), [`lottie`](https://pub.dev/packages/lottie), [`shimmer`](https://pub.dev/packages/shimmer) |
| Languages | `flutter_localizations` and `intl` |
| Crash reports (optional) | [`sentry_flutter`](https://pub.dev/packages/sentry_flutter) |
| Tests | `flutter_test`, [`bloc_test`](https://pub.dev/packages/bloc_test), [`mocktail`](https://pub.dev/packages/mocktail) |
| Build and release | GitHub Actions, GitHub Pages, [Inno Setup](https://jrsoftware.org/isinfo.php) |

## Testing

```bash
flutter analyze
flutter test
(cd packages/bweather_open_meteo_api && flutter test)
(cd packages/bweather_repository && flutter test)
```

GitHub Actions runs the same checks for every push to `main` and every pull request
(`.github/workflows/ci.yml`).

## Releases

1. Raise `version:` in `pubspec.yaml` and add an entry to `CHANGELOG.md`.
2. Push a tag:
   ```bash
   git tag v1.1.0
   git push origin v1.1.0
   ```

`.github/workflows/release.yml` then builds Android, Windows, Linux and web, and publishes them as a
GitHub release. Every push to `main` also updates the web app.

- [GITHUB_DEPLOY_SETUP.md](GITHUB_DEPLOY_SETUP.md): the signing secrets and GitHub Pages.
- [docs/RELEASE.md](docs/RELEASE.md): the checklist for Google Play.

## Privacy

There is no account, and BWeather has no server of its own. Places and settings are stored on the
device. To get a forecast, the app sends the place's coordinates to the services below. Crash reports
are only sent by builds made with a Sentry key, and can be turned off in Settings.

The full text is in [docs/privacy-policy.md](docs/privacy-policy.md).

## Data sources

- Weather and geocoding: Open-Meteo (CC BY 4.0). The free API is for
  non-commercial use; a commercial release needs an Open-Meteo API plan.
- Reverse geocoding (place names): OpenStreetMap Nominatim, subject to its
  usage policy (identifying User-Agent, max 1 request/second).
- Air quality, UV and pollen: Open-Meteo Air Quality API (CAMS data).
- Approximate location fallback: ipapi.co (free tier is rate limited).
- Climate averages for "warmer than usual": Open-Meteo Historical Weather API
  (ERA5). This is one request per place, and the result is cached.
- Minute-by-minute rain: Open-Meteo `minutely_15` precipitation. It's off by
  default.
- Rain radar: [RainViewer](https://www.rainviewer.com/api.html) public API.
  The free tier limits:
  - past 2 hours only;
  - zoom 7 at most;
  - 100 requests per minute per IP.

  The "Weather data by RainViewer" credit must stay visible. Before release,
  email support@rainviewer.com to confirm a free public app is fine.
- Trips: Open-Meteo daily forecast (up to 16 days ahead). Days further out use the same climate averages as "warmer than usual".
- Radar base map: OpenStreetMap tiles. Their
  [tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
  requires:
  - visible attribution;
  - an identifying User-Agent;
  - no bulk or offline downloads.

  For heavy use, switch to a commercial tile provider.
