import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:bweather/components/cities_tab.dart';
import 'package:bweather/components/details_section.dart';
import 'package:bweather/components/floating_panel.dart';
import 'package:bweather/components/forecast_timeline.dart';
import 'package:bweather/components/forecast_view.dart';
import 'package:bweather/components/location.dart';
import 'package:bweather/components/location_banner.dart';
import 'package:bweather/components/option_button.dart';
import 'package:bweather/components/others.dart';
import 'package:bweather/components/search.dart';
import 'package:bweather/components/weather_background.dart';
import 'package:bweather/l10n/fallback_localizations.dart';
import 'package:bweather/l10n/l10n.dart';
import 'package:bweather/pages/forecast.dart';
import 'package:bweather/pages/settings.dart';
import 'package:bweather/pages/trips.dart';
import 'package:bweather/screens/main.dart';
import 'package:bweather/screens/trips/trip_detail.dart';
import 'package:bweather/screens/trips/trip_editor.dart';
import 'package:bweather/states/cities_cubit.dart';
import 'package:bweather/states/forecast/city_state.dart';
import 'package:bweather/states/forecast/weather_state.dart';
import 'package:bweather/states/main_cubit.dart';
import 'package:bweather/states/settings_cubit.dart';
import 'package:bweather/states/trips/trip.dart';
import 'package:bweather/states/trips/trips_cubit.dart';
import 'package:bweather/states/weather_cubit.dart';
import 'package:bweather/utils/routes.dart';
import 'package:bweather/utils/theme.dart';
import 'package:bweather/utils/utils.dart';
import 'package:bweather_repository/bweather_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart' show HydratedBloc;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:responsive_framework/responsive_framework.dart';

import 'helpers.dart';

class MockForecastRepository extends Mock implements ForecastRepository {}

Value<double> _c(double value) => Value(value: value, unit: "°C");
Value<int> _percent(int value) => Value(value: value, unit: "%");

Forecast _forecast(double temperature, { int weatherCode = 2, int hours = 192 }) {
    final now = DateTime.now().toUtc();
    final hour = DateTime(now.year, now.month, now.day, now.hour);
    final today = DateTime(now.year, now.month, now.day);
    return Forecast(
        utcOffsetSeconds: 0,
        current: Current(
            time: hour, weatherCode: weatherCode, isDay: true, temperature: _c(temperature), apparentTemperature: _c(temperature + 3),
            windSpeed: const Value(value: 11, unit: "km/h"), windGusts: const Value(value: 31, unit: "km/h"),
            windDirection: const Value(value: 187, unit: "°"), relativeHumidity: _percent(51),
            surfacePressure: const Value(value: 1005, unit: "hPa"), rain: const Value(value: 0, unit: "mm"),
            precipitation: const Value(value: 0, unit: "mm"), cloudCover: _percent(36),
        ),
        hourly: [
            for (int i = 0; i < hours; i++)
                Hourly(
                    time: today.add(Duration(hours: i)), dewPoint: _c(20), precipitationProbability: _percent(i), weatherCode: 2,
                    temperature: _c(25 + i % 10), relativeHumidity: _percent(60), rain: const Value(value: 0, unit: "mm"), apparentTemperature: _c(28),
                ),
        ],
        daily: [
            for (int i = 0; i < 7; i++)
                Daily(
                    time: today.add(Duration(days: i)), weatherCode: i.isEven ? 2 : 61, temperatureMax: _c(34), temperatureMin: _c(25),
                    apparentTemperatureMax: _c(37), apparentTemperatureMin: _c(27),
                    sunrise: today.add(Duration(days: i, hours: 6)), sunset: today.add(Duration(days: i, hours: 18)),
                ),
        ],
    );
}

const _ikorodu = City(name: "Ikorodu", country: "Nigeria", latitude: 6.6, longitude: 3.5);
const _accra = City(name: "Accra", country: "Ghana", latitude: 5.6, longitude: -0.19);

void main() {
    initHydratedStorage();
    late MockForecastRepository repository;
    late MainCubit main;

    // The default test font is far wider than real text, so use a real one.
    setUpAll(() async {
        final fonts = "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts";
        Future<ByteData> font(String file) async => ByteData.sublistView(await File("$fonts/$file").readAsBytes());
        await (FontLoader("Roboto")..addFont(font("Roboto-Regular.ttf"))..addFont(font("Roboto-Medium.ttf"))).load();
    });

    setUp(() {
        repository = MockForecastRepository();
        PackageInfo.setMockInitialValues(appName: "BWeather", packageName: "b", version: "1.0.0", buildNumber: "1", buildSignature: "");
        final now = DateTime.now();
        CityState place(City city, double temperature) => CityState.saved(City(name: city.name, country: city.country, latitude: city.latitude, longitude: city.longitude, forecast: _forecast(temperature, weatherCode: city == _accra ? 61 : 2))).copy(updatedAt: now);
        when(() => hydratedStorage.read("WeatherCubit")).thenReturn(
            WeatherState(cities: [place(_ikorodu, 34), place(_accra, 33)], onboarded: true).toJson(),
        );
        when(() => hydratedStorage.read("TripsCubit")).thenReturn(TripsState(trips: [
            Trip(id: "t1", name: "Coast", stops: [TripStop(id: "s1", city: _accra, arrive: now.add(const Duration(days: 40)), depart: now.add(const Duration(days: 42)))]),
        ]).toJson());
        HydratedBloc.storage = hydratedStorage;
    });

    Future<void> resize(WidgetTester tester, Size size) async {
        tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> open(WidgetTester tester, Size size) async {
        addTearDown(tester.view.reset);
        tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
        final settings = SettingsCubit()..animatedBackground = false;
        main = MainCubit();
        final theme = MaterialTheme(ThemeData.light().textTheme);
        await tester.pumpWidget(MultiBlocProvider(
            providers: [
                BlocProvider.value(value: settings),
                BlocProvider.value(value: main),
                BlocProvider(create: (_) => CitiesCubit(repository: repository)),
                BlocProvider(create: (_) => WeatherCubit(settings, repository: repository, connectivityChanges: const Stream.empty(), autoStart: false)),
                BlocProvider(create: (_) => TripsCubit(settings, repository: repository)),
            ],
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme.light(),
                localizationsDelegates: [...fallbackLocalizationsDelegates, AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => ResponsiveBreakpoints.builder(
                    breakpoints: const [
                        Breakpoint(start: 0, end: 599, name: MOBILE),
                        Breakpoint(start: 600, end: 1023, name: TABLET),
                        Breakpoint(start: 1024, end: double.infinity, name: DESKTOP),
                    ],
                    child: child!,
                ),
                onGenerateRoute: (route) => MaterialPageRoute(
                    settings: route,
                    builder: (context) => route.name == Navigator.defaultRouteName ? const MainScreen() : screenFor(route),
                ),
            ),
        ));
        await tester.pump(const Duration(milliseconds: 100));
    }

    /// Lets page changes and animations finish (the sky itself never stops).
    Future<void> settle(WidgetTester tester) async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await settle(tester);
    }

    /// Opens or closes the floating panel (wide windows).
    Finder button(String label) => find.descendant(of: find.byType(ForecastPage), matching: find.byTooltip(label));
    Finder onForecast(String text) => find.descendant(of: find.byType(ForecastView), matching: find.text(text));
    bool panelOpen(WidgetTester tester) => tester.widget<FloatingPanel>(find.byType(FloatingPanel)).open;

    /// [screen] fills the floating panel: on the right, with space around it.
    void expectFloating(WidgetTester tester, Finder screen) {
        final panel = tester.getRect(screen), forecast = tester.getRect(find.byType(ForecastPage));
        expect(panelOpen(tester), isTrue);
        expect(forecast.right - panel.right, inInclusiveRange(16, 18));
        expect(forecast.bottom - panel.bottom, inInclusiveRange(16, 18));
        expect(panel.top, greaterThan(tester.getRect(button("Trips")).bottom));
        expect(panel.left, greaterThan(forecast.left));
    }

    for (final size in const [Size(1024, 768), Size(1440, 900), Size(1920, 1000)]) {
        testWidgets('wide window ${size.width.round()}: places and forecast share a sky, trips and settings float', (tester) async {
            await open(tester, size);
            expect(find.byType(NavigationRail), findsNothing);
            expect(panelOpen(tester), isFalse);
            expect(tester.getSize(find.byType(WeatherBackground)), size); // One sky, behind everything.
            expect(tester.getRect(find.byType(CitiesTab)).right, tester.getRect(find.byType(ForecastPage)).left);
            expect(tester.getRect(find.byType(ForecastPage)).right, size.width);

            // The places column has no title or add icons; its search field adds cities.
            final column = find.byType(CitiesTab);
            expect(find.descendant(of: column, matching: find.text("Locations")), findsNothing);
            expect(find.descendant(of: column, matching: find.byIcon(Icons.add_location_alt_outlined)), findsNothing);
            await tap(tester, find.text("Search for a city"));
            expect(find.descendant(of: column, matching: find.byType(Search)), findsOneWidget);
            await tap(tester, find.descendant(of: column, matching: find.byTooltip("Close")));
            expect(find.descendant(of: column, matching: find.byType(LocationItem)), findsWidgets);

            await tap(tester, button("Trips"));
            expectFloating(tester, find.byType(TripsPage));
            await tap(tester, find.text("Coast"));
            expectFloating(tester, find.byType(TripDetailScreen));

            await tap(tester, button("Settings"));
            expectFloating(tester, find.byType(Settings));
            await tap(tester, find.text("Language"));
            expect(find.text("Français"), findsOneWidget);
            // Escape closes the list first, then the panel.
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await settle(tester);
            expect(find.text("Français"), findsNothing);
            expect(panelOpen(tester), isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await settle(tester);
            expect(panelOpen(tester), isFalse);

            // Trips kept its place. The system back button closes the trip, then the panel.
            await tap(tester, button("Trips"));
            expect(find.byType(TripDetailScreen), findsOneWidget);
            await tester.binding.handlePopRoute();
            await settle(tester);
            expect(find.byType(TripDetailScreen), findsNothing);
            expect(panelOpen(tester), isTrue);
            await tester.binding.handlePopRoute();
            await settle(tester);
            expect(panelOpen(tester), isFalse);

            // The close button, and the same icon button again.
            await tap(tester, button("Settings"));
            await tap(tester, find.descendant(of: find.byType(Settings), matching: find.byTooltip("Close")));
            expect(panelOpen(tester), isFalse);
            await tap(tester, button("Settings"));
            await tap(tester, button("Settings"));
            expect(panelOpen(tester), isFalse);

            // Choosing a place closes the panel and shows its forecast.
            await tap(tester, button("Settings"));
            await tap(tester, find.descendant(of: find.byType(LocationItem), matching: find.text("Accra")));
            expect(panelOpen(tester), isFalse);
            expect(onForecast("Accra"), findsOneWidget);
            expect(tester.takeException(), isNull);
        });
    }

    testWidgets('the sky and the pager follow the place when the list changes', (tester) async {
        await open(tester, const Size(1440, 900));
        SkyScene sky() => tester.widgetList<WeatherBackground>(find.byType(WeatherBackground)).last.scene;
        final weather = tester.element(find.byType(MainScreen)).read<WeatherCubit>();
        expect(sky().kind, SkyKind.partlyCloudy);
        await tap(tester, find.descendant(of: find.byType(LocationItem), matching: find.text("Accra")));
        expect(sky().kind, SkyKind.rain);

        weather.reorderCity(1, 0);
        await settle(tester);
        expect(onForecast("Accra"), findsOneWidget);
        expect(sky().kind, SkyKind.rain);

        weather.removeCity(weather.state.cities.first.key);
        await settle(tester);
        expect(onForecast("Ikorodu"), findsOneWidget);
        expect(sky().kind, SkyKind.partlyCloudy);
    });

    testWidgets('the location banner moves the buttons and the floating panel down together', (tester) async {
        await open(tester, const Size(1280, 800));
        final weather = tester.element(find.byType(MainScreen)).read<WeatherCubit>();
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        weather.emit(weather.state.copy(locationIssue: LocationIssue.permissionDenied));
        await settle(tester);
        expect(tester.getSize(find.byType(LocationBanner)).height, greaterThan(0));
        await tap(tester, button("Trips"));
        expectFloating(tester, find.byType(TripsPage));
        expect(tester.getRect(button("Trips")).top, greaterThan(tester.getRect(find.byType(LocationBanner)).bottom));
    });

    testWidgets('two forecast columns: details first, then the reading with the charts under it', (tester) async {
        await open(tester, const Size(1440, 900));
        final details = tester.getRect(find.byType(DetailsSection)), others = tester.getRect(find.byType(Others));
        final name = tester.getRect(find.descendant(of: find.byType(ForecastPage), matching: find.text("Ikorodu")));
        final humidity = tester.getRect(find.descendant(of: find.byType(ForecastPage), matching: find.text("Humidity")));
        expect(details.right, lessThan(name.left));
        expect(details.right, lessThanOrEqualTo(others.left));
        expect(others.top, greaterThan(humidity.bottom));
        expect(others.top - humidity.bottom, lessThan(60)); // Directly under the headline card.
    });

    group('the week and its hours in one card', () {
        Finder timeline(Finder matching) => find.descendant(of: find.byType(ForecastTimeline), matching: matching);
        final today = DateTime.now().toUtc();
        // The day tabs show the day of the month.
        Finder tab(int day) => timeline(find.text("${DateTime(today.year, today.month, today.day + day).day}"));
        bool selected(WidgetTester tester, int day) =>
            tester.widget<Semantics>(find.ancestor(of: tab(day), matching: find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.selected != null)).first).properties.selected!;

        testWidgets('choosing a day moves the chart, and moving the chart selects the day', (tester) async {
            await open(tester, const Size(1440, 1000));
            expect(find.byType(RangeToggle), findsNothing);
            expect(selected(tester, 0), isTrue);
            expect(timeline(find.text("Now")), findsOneWidget);
            expect(timeline(find.byTooltip("Previous page")).hitTestable(), findsNothing); // Already at the start.

            await tap(tester, tab(3));
            expect(selected(tester, 3), isTrue);
            expect(timeline(find.text("Now")), findsNothing);
            expect(timeline(find.text(formatHour(DateTime(2026, 1, 1, 0), "en"))), findsOneWidget); // Starts at midnight.

            await tap(tester, timeline(find.byTooltip("Previous page")));
            expect(selected(tester, 2), isTrue);

            await tap(tester, tab(6));
            expect(selected(tester, 6), isTrue);
            for (int i = 0; i < 4 && timeline(find.byTooltip("Next page")).evaluate().isNotEmpty; i++) {
                await tap(tester, timeline(find.byTooltip("Next page")));
            }
            expect(timeline(find.text(formatHour(DateTime(2026, 1, 1, 23), "en"))), findsOneWidget); // Ends with the last day.
            expect(timeline(find.byTooltip("Next page")), findsNothing);

            await tap(tester, tab(0));
            expect(timeline(find.text("Now")), findsOneWidget);
            expect(tester.takeException(), isNull);
        });

        testWidgets('the chart fills the window down to the bottom, when there is room', (tester) async {
            Rect card() => tester.getRect(find.byType(ForecastTimeline));
            await open(tester, const Size(1920, 945));
            expect(card().bottom, 945 - 12);
            final fullHd = card().height;
            await resize(tester, const Size(1920, 1000));
            expect(card().bottom, 1000 - 12);

            // A portrait monitor: not stretched all the way.
            await resize(tester, const Size(1440, 2400));
            expect(card().bottom, 1300 - 12);

            // Too low: the chart keeps its smallest size, and the page scrolls.
            await resize(tester, const Size(1920, 600));
            final smallest = card().height;
            expect(card().bottom, greaterThan(600));
            expect(smallest, lessThan(fullHd));
            await resize(tester, const Size(1920, 500));
            expect(card().height, smallest);
            expect(tester.takeException(), isNull);
        });

        testWidgets('shows the details of the hour under the mouse', (tester) async {
            await open(tester, const Size(1440, 1000));
            final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
            await mouse.addPointer(location: Offset.zero);
            addTearDown(mouse.removePointer);
            expect(timeline(find.text("Feels like")), findsOneWidget); // The legend.
            await mouse.moveTo(tester.getCenter(find.byType(ForecastTimeline)));
            await tester.pump();
            expect(timeline(find.text("Feels like")), findsNWidgets(2));
            await mouse.moveTo(const Offset(5, 5));
            await tester.pump();
            expect(timeline(find.text("Feels like")), findsOneWidget);
        });

        testWidgets('days without hours (an old forecast, offline) are shown but cannot be chosen', (tester) async {
            Widget app(int hours) => MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: Scaffold(body: SingleChildScrollView(child: ForecastTimeline(forecast: _forecast(30, hours: hours), latitude: 6))),
            );
            await tester.pumpWidget(app(48));
            await tap(tester, tab(1));
            expect(selected(tester, 1), isTrue);
            await tap(tester, tab(5));
            expect(selected(tester, 5), isFalse);

            await tester.pumpWidget(app(0)); // Only the tabs are left.
            expect(tab(6), findsOneWidget);
            expect(timeline(find.byType(ListView)), findsNothing);
            expect(tester.takeException(), isNull);
        });
    });

    testWidgets('resizing keeps the place and an open screen', (tester) async {
        await open(tester, const Size(1280, 800));
        await tap(tester, find.descendant(of: find.byType(LocationItem), matching: find.text("Accra")));
        await tap(tester, button("Trips"));
        await tap(tester, find.byTooltip("New trip"));
        await tester.enterText(find.byType(TextField).first, "Half typed");

        await resize(tester, const Size(800, 900));
        expect(find.text("Half typed"), findsOneWidget);
        await resize(tester, const Size(1280, 800));
        expect(find.text("Half typed"), findsOneWidget);
        expect(find.descendant(of: find.byType(ForecastPage), matching: find.text("Accra")), findsOneWidget);
        expect(tester.takeException(), isNull);
    });

    testWidgets('phones keep their tabs, and open screens over the whole window', (tester) async {
        await open(tester, const Size(400, 850));
        tester.takeException(); // The first frame, before the window size is known, is a tablet layout.
        expect(find.byType(NavigationBar), findsOneWidget);
        await tap(tester, find.text("Trips"));
        expect(find.byType(ForecastPage), findsNothing);
        await tap(tester, find.byTooltip("New trip"));
        expect(tester.getSize(find.byType(TripEditorScreen)), const Size(400, 850));
        expect(tester.takeException(), isNull);
    });
}
