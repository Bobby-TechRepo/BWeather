import 'dart:io';

import 'package:bweather/components/cities_tab.dart';
import 'package:bweather/components/details_section.dart';
import 'package:bweather/components/location.dart';
import 'package:bweather/components/others.dart';
import 'package:bweather/l10n/fallback_localizations.dart';
import 'package:bweather/l10n/l10n.dart';
import 'package:bweather/pages/forecast.dart';
import 'package:bweather/pages/settings.dart';
import 'package:bweather/pages/trips.dart';
import 'package:bweather/screens/info.dart';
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

Forecast _forecast(double temperature) {
    final now = DateTime.now().toUtc();
    final hour = DateTime(now.year, now.month, now.day, now.hour);
    final today = DateTime(now.year, now.month, now.day);
    return Forecast(
        utcOffsetSeconds: 0,
        current: Current(
            time: hour, weatherCode: 2, isDay: true, temperature: _c(temperature), apparentTemperature: _c(temperature + 3),
            windSpeed: const Value(value: 11, unit: "km/h"), windGusts: const Value(value: 31, unit: "km/h"),
            windDirection: const Value(value: 187, unit: "°"), relativeHumidity: _percent(51),
            surfacePressure: const Value(value: 1005, unit: "hPa"), rain: const Value(value: 0, unit: "mm"),
            precipitation: const Value(value: 0, unit: "mm"), cloudCover: _percent(36),
        ),
        hourly: [
            for (int i = 0; i < 48; i++)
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
        CityState place(City city, double temperature) => CityState.saved(City(name: city.name, country: city.country, latitude: city.latitude, longitude: city.longitude, forecast: _forecast(temperature))).copy(updatedAt: now);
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

    Future<void> tap(WidgetTester tester, Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 600));
    }

    Finder rail(String label) => find.descendant(of: find.byType(NavigationRail), matching: find.text(label));

    /// The forecast fills the window to the right of [left].
    void expectBesideForecast(WidgetTester tester, Finder left) {
        final panel = tester.getRect(left), forecast = tester.getRect(find.byType(ForecastPage));
        expect(panel.right, lessThanOrEqualTo(forecast.left));
        expect(panel.width, greaterThanOrEqualTo(340));
        expect(forecast.right, tester.view.physicalSize.width);
        expect(forecast.width, greaterThan(panel.width));
    }

    for (final size in const [Size(1024, 768), Size(1280, 800), Size(1920, 1000)]) {
        testWidgets('wide window ${size.width.round()}: the forecast stays beside every tab', (tester) async {
            await open(tester, size);
            expect(rail("Forecast"), findsNothing);
            expectBesideForecast(tester, find.byType(CitiesTab));

            await tap(tester, rail("Trips"));
            expectBesideForecast(tester, find.byType(TripsPage));
            await tap(tester, find.text("Coast"));
            expectBesideForecast(tester, find.byType(TripDetailScreen));

            await tap(tester, rail("Settings"));
            expectBesideForecast(tester, find.byType(Settings));
            await tap(tester, find.text("About BWeather"));
            expectBesideForecast(tester, find.byType(Info));
            // The open tab again: back to its first screen.
            await tap(tester, rail("Settings"));
            expect(find.byType(Info), findsNothing);

            // Trips kept its place; the system back button closes the trip, not the app.
            await tap(tester, rail("Trips"));
            expect(find.byType(TripDetailScreen), findsOneWidget);
            await tester.binding.handlePopRoute();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 600));
            expect(find.byType(TripDetailScreen), findsNothing);
            expect(find.byType(TripsPage), findsOneWidget);

            await tap(tester, rail("Locations"));
            await tap(tester, find.descendant(of: find.byType(LocationItem), matching: find.text("Accra")));
            expect(find.descendant(of: find.byType(ForecastPage), matching: find.text("Accra")), findsOneWidget);
            expect(tester.takeException(), isNull);
        });
    }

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

    testWidgets('resizing keeps the place and an open screen', (tester) async {
        await open(tester, const Size(1280, 800));
        await tap(tester, find.descendant(of: find.byType(LocationItem), matching: find.text("Accra")));
        await tap(tester, rail("Trips"));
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
