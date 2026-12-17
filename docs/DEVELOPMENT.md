# Development notes

How BWeather's parts work, for anyone changing the code. Start with the [README](../README.md).

## Translations

UI strings live in `lib/l10n/app_<language>.arb` (English is the template).
`flutter pub get` / `flutter run` regenerate `lib/l10n/app_localizations*.dart`;
you can also run `flutter gen-l10n`. In code, use `context.l10n.someKey`
(`import 'package:bweather/l10n/l10n.dart'`). Cubits never hold display text:
they emit enums (e.g. `LocationIssue`, `ForecastIssue`) that the UI localizes
in `lib/l10n/messages.dart`.

Languages: English, French, Spanish, Chinese (Simplified), Japanese, Hausa,
Yorùbá and Igbo. The Hausa, Yorùbá and Igbo files are drafts that need a
review by native speakers before release.

Flutter has no built-in Material/Cupertino strings for Hausa, Yorùbá or Igbo,
and intl has no date names for them. `lib/l10n/fallback_localizations.dart`
uses English for those framework strings only, and `dateLocale()` in
`lib/utils/utils.dart` formats their dates in English.

To add a language:
1. Copy `app_en.arb` to `app_<code>.arb` and translate it.
2. Add the code to `SettingsState.supportedLanguages` and to the language
   picker in `lib/pages/settings.dart`.
3. Add `android/app/src/main/res/values-<code>/widget.xml`.
4. If intl has no date symbols for it, add it to `languagesWithoutDateSymbols`.

## Units

The app always requests forecasts in metric (°C, km/h, mm). It converts them
on the device to the units chosen in Settings, using `UnitConverter` and
`convertedTo(Units)` in `packages/bweather_repository/lib/conversion.dart`.
Changing units therefore takes effect instantly, works offline and sends no
new requests. The background task is the exception: it still asks Open-Meteo
for the user's units directly.

## Notifications

Opt-in alerts (morning briefing, rain, severe weather) run in the background
about once an hour via `workmanager`. The app writes what the background task
needs to `alert_target.json` in the app-support directory (`AlertScheduler`);
the task (`lib/services/background.dart`) fetches a forecast and asks
`AlertEvaluator` (pure, unit tested) which notifications to post.

## Home-screen widget

`android/app/src/main/kotlin/com/bsoft/bweather/WeatherWidgetProvider.kt`
draws strings that the app (and the hourly background refresh) save with
`home_widget` (`lib/services/home_widget_service.dart`).

## Screen sizes

The layout follows Material window classes:

| Width | Layout |
| --- | --- |
| under 600 px (phones, narrow windows) | bottom navigation bar |
| 600 to 1023 px (tablets, half-screen windows) | navigation rail |
| 1024 px and up (large tablets in landscape, desktop) | Locations on the left and the forecast on the right, over one sky; Trips and Settings float over the right side |

On the widest layout there is no navigation bar or rail. Two buttons at the top
right of the forecast open Trips and Settings in a floating panel
(`lib/components/floating_panel.dart`). The same button, the panel's close
button, Escape, or choosing a place closes it. Screens opened from the panel (a
trip, About, ...) stay inside it, and are still open next time, because Trips and
Settings each have their own navigator (`lib/screens/main.dart`,
`lib/utils/routes.dart`). Only the rain radar covers the whole window.

The sky belongs to the window there, not to each forecast page, so it also
shows behind Locations. It follows the selected place.

Also only there, the daily, hourly and chart views are one card
(`lib/components/forecast_timeline.dart`). The hours are a horizontal list, and
the chart behind them paints only the part in view. The chart takes the height
that is left in the window (`lib/components/fill_column.dart`).

Above about 1920 × 1000 the layout stops growing and the whole app is enlarged
instead (`lib/utils/window_scaling.dart`), up to three times. This is done in the
widgets binding, because dragging and text menus go wrong inside a `Transform`.

Once a forecast page itself is at least 760 px wide, it splits in two columns:
the details cards on the left, and the main reading with the daily, hourly and
chart views under it on the right. On Windows the window opens at
1280 × 800 and can't be made smaller than 420 × 640
(`windows/runner/win32_window.cpp`). It can still be resized and maximised.

## Widgets and fonts

Material and Cupertino widgets come from the `material_ui` and `cupertino_ui` packages, not from the SDK. Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`; mixing the two in one file causes ambiguous-name errors. To style text with google_fonts, use its `TextStyle` functions (`GoogleFonts.inter(...)`), not its `...TextTheme()` helpers: those still return the SDK's `TextTheme` type.

## Crash reporting (optional)

Crash reports go to [Sentry](https://sentry.io), but only if the build is
given a DSN:

```bash
flutter build appbundle --dart-define=SENTRY_DSN=https://<key>@<org>.ingest.sentry.io/<project>
```

Without it, Sentry isn't started and the setting is hidden. Users can turn
reports off in Settings → Privacy. Events carry no user, IP address or
request data (`lib/services/crash_reporting.dart`). In the Sentry project, also
turn on **Prevent storing of IP addresses** (Settings → Security & Privacy).
