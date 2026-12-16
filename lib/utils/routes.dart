import 'package:bweather/screens/cities.dart';
import 'package:bweather/screens/city_picker.dart';
import 'package:bweather/screens/info.dart';
import 'package:bweather/screens/legal.dart';
import 'package:bweather/screens/not_found.dart';
import 'package:bweather/screens/radar.dart';
import 'package:bweather/screens/trips/trip_detail.dart';
import 'package:bweather/screens/trips/trip_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:responsive_framework/responsive_framework.dart';

/// Every screen that opens from another one. Used by the app's navigator and by
/// the ones in the floating panel on desktop (see MainScreen).
Widget screenFor(RouteSettings settings) => switch (settings.name) {
    CitiesScreen.routeName => const CitiesScreen(),
    Info.routeName => const Info(),
    LegalScreen.privacyRoute => const LegalScreen(document: LegalDocument.privacy),
    LegalScreen.termsRoute => const LegalScreen(document: LegalDocument.terms),
    RadarScreen.routeName when settings.arguments is RadarTarget => RadarScreen(target: settings.arguments! as RadarTarget),
    CityPickerScreen.routeName => const CityPickerScreen(),
    TripEditorScreen.routeName => TripEditorScreen(tripId: settings.arguments as String?),
    TripDetailScreen.routeName when settings.arguments is String => TripDetailScreen(tripId: settings.arguments! as String),
    _ => const NotFound(),
};

/// The navigator a tab (Trips, Settings) opens its screens in: the floating
/// panel's own on desktop, so the forecast stays visible, and the whole window
/// elsewhere.
NavigatorState tabNavigator(BuildContext context) =>
    Navigator.of(context, rootNavigator: !ResponsiveBreakpoints.of(context).isDesktop);
