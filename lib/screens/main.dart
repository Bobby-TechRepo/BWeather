import 'package:bweather/l10n/l10n.dart';
import 'package:bweather/components/cities_tab.dart';
import 'package:bweather/components/floating_panel.dart';
import 'package:bweather/components/weather_background.dart';
import 'package:bweather/pages/forecast.dart';
import 'package:bweather/pages/locations.dart';
import 'package:bweather/pages/settings.dart';
import 'package:bweather/pages/trips.dart';
import 'package:bweather/states/main_cubit.dart';
import 'package:bweather/states/settings_cubit.dart';
import 'package:bweather/states/weather_cubit.dart';
import 'package:bweather/utils/routes.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:responsive_framework/responsive_framework.dart';

class _Destination {
    final AppTab tab;
    final IconData? icon, selectedIcon;

    /// Glyphs icons (files/icons/glyphs--nav_*.svg). They carry more detail and
    /// padding than Material icons, so they're drawn a little larger.
    final String? asset, selectedAsset;

    const _Destination(this.tab, IconData this.icon, IconData this.selectedIcon) : asset = null, selectedAsset = null;

    const _Destination.svg(this.tab, String this.asset, String this.selectedAsset) : icon = null, selectedIcon = null;

    static const double svgSize = 28;

    Widget iconWidget({ bool selected = false }) {
        final svg = selected ? selectedAsset : asset;
        if (svg != null) return _NavSvg(asset: svg, size: svgSize);
        return Icon(selected ? selectedIcon : icon);
    }

    String label(AppLocalizations l10n) => switch (tab) {
        AppTab.forecast => l10n.navForecast,
        AppTab.locations => l10n.navLocations,
        AppTab.trips => l10n.navTrips,
        AppTab.settings => l10n.navSettings,
    };
}

/// A single-colour SVG tinted like an Icon (NavigationBar and NavigationRail
/// set the selected/unselected colour through IconTheme).
class _NavSvg extends StatelessWidget {
    final String asset;
    final double size;

    const _NavSvg({ required this.asset, required this.size });

    @override
    Widget build(BuildContext context) {
        final color = IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurfaceVariant;
        return SvgPicture.asset(
            asset,
            width: size,
            height: size,
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            excludeFromSemantics: true, // the destination's label is announced instead
        );
    }
}

const _forecast = _Destination(AppTab.forecast, Icons.cloud_outlined, Icons.cloud);
const _locations = _Destination.svg(AppTab.locations, "files/icons/glyphs--nav_locations.svg", "files/icons/glyphs--nav_locations_filled.svg");
const _trips = _Destination.svg(AppTab.trips, "files/icons/glyphs--nav_trips.svg", "files/icons/glyphs--nav_trips_filled.svg");
const _settings = _Destination.svg(AppTab.settings, "files/icons/glyphs--nav_settings.svg", "files/icons/glyphs--nav_settings_filled.svg");

class MainScreen extends StatefulWidget {
    static const String routeName = "main";

    const MainScreen({ super.key });

    @override
    State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
    /// Desktop only: whether the Locations column shows the city search.
    bool _showSearch = false;

    /// Desktop only: the tab in the floating panel. Kept while it's closed, so it
    /// doesn't change during the closing animation.
    AppTab _panelTab = AppTab.trips;
    late final AppLifecycleListener _lifecycle;

    // Keys keep these alive (current place, open screens) when resizing the
    // window moves them between the floating panel and the full page.
    final _forecastKey = GlobalKey();
    final _navigators = { for (final tab in _panelTabs) tab: GlobalKey<NavigatorState>() };

    static const _panelTabs = [AppTab.trips, AppTab.settings];

    @override
    void initState() {
        super.initState();
        // Refresh stale forecasts when the user comes back to the app.
        _lifecycle = AppLifecycleListener(onResume: () => context.read<WeatherCubit>().onResume());
    }

    @override
    void dispose() {
        _lifecycle.dispose();
        super.dispose();
    }

    /// A tab with a navigator of its own, so on desktop the screens it opens
    /// stay in the floating panel.
    Widget _withNavigator(AppTab tab) => Navigator(
        key: _navigators[tab],
        onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (context) => settings.name == Navigator.defaultRouteName ? _PanelTab(tab: tab) : screenFor(settings),
        ),
    );

    /// Escape and the system back button: first whatever is on top in [tab].
    /// Returns false when there was nothing to close.
    bool _closeTopOf(AppTab tab, { bool popupsOnly = false }) {
        final navigator = _navigators[tab]?.currentState;
        if (navigator == null || !navigator.canPop()) return false;
        if (popupsOnly) {
            Route<dynamic>? top;
            navigator.popUntil((route) { top = route; return true; });
            if (top is! PopupRoute) return false;
        }
        navigator.maybePop();
        return true;
    }

    @override
    Widget build(BuildContext context) {
        final breakpoints = ResponsiveBreakpoints.of(context);
        return BlocBuilder<MainCubit, MainState>(
            builder: (context, state) => breakpoints.isDesktop ? _desktop(context, state) : _tabs(context, state, isMobile: breakpoints.isMobile),
        );
    }

    /// Phones and tablets: one tab at a time.
    Widget _tabs(BuildContext context, MainState state, { required bool isMobile }) {
        const destinations = [_forecast, _locations, _trips, _settings];
        final mainCubit = context.read<MainCubit>();
        final l10n = context.l10n;
        final selected = destinations.indexWhere((destination) => destination.tab == state.tab);

        void select(int index) {
            final tab = destinations[index].tab;
            // Choosing the open tab again goes back to its first screen.
            if (index == selected) _navigators[tab]?.currentState?.popUntil((route) => route.isFirst);
            mainCubit.tab = tab;
        }

        return NavigatorPopHandler(
            enabled: _panelTabs.contains(state.tab),
            onPopWithResult: (_) => _closeTopOf(state.tab),
            child: Scaffold(
                body: SafeArea(
                    child: Row(children: [
                        if (!isMobile) ...[
                            NavigationRail(
                                selectedIndex: selected,
                                onDestinationSelected: select,
                                labelType: NavigationRailLabelType.all,
                                destinations: [
                                    for (final destination in destinations)
                                        NavigationRailDestination(icon: destination.iconWidget(), selectedIcon: destination.iconWidget(selected: true), label: Text(destination.label(l10n))),
                                ],
                            ),
                            const VerticalDivider(width: 1),
                        ],
                        Expanded(
                            child: IndexedStack(index: selected, children: [
                                ForecastPage(key: _forecastKey),
                                const Locations(),
                                for (final tab in _panelTabs) _withNavigator(tab),
                            ]),
                        ),
                    ]),
                ),
                bottomNavigationBar: isMobile
                    ? NavigationBar(
                        selectedIndex: selected,
                        onDestinationSelected: select,
                        destinations: [
                            for (final destination in destinations)
                                NavigationDestination(icon: destination.iconWidget(), selectedIcon: destination.iconWidget(selected: true), label: destination.label(l10n)),
                        ],
                    )
                    : null,
            ),
        );
    }

    /// Wide windows: the locations and the forecast on one sky, with trips and
    /// settings in a panel that floats over the right side.
    Widget _desktop(BuildContext context, MainState state) {
        final mainCubit = context.read<MainCubit>();
        final panelOpen = _panelTabs.contains(state.tab);
        if (panelOpen) _panelTab = state.tab;
        void closePanel() => mainCubit.tab = AppTab.forecast;

        // Wide enough for the place cards, without crowding the forecast.
        final locationsWidth = (MediaQuery.sizeOf(context).width * 0.3).clamp(340.0, 420.0).toDouble();

        return PopScope(
            canPop: !panelOpen,
            onPopInvokedWithResult: (didPop, _) {
                if (!didPop && !_closeTopOf(_panelTab)) closePanel();
            },
            child: CallbackShortcuts(
                bindings: {
                    // A pop-up in the panel (the language list) closes first. Screens stay
                    // open in the hidden panel, so Escape never loses a half-filled form.
                    if (panelOpen) const SingleActivator(LogicalKeyboardKey.escape): () {
                        if (!_closeTopOf(_panelTab, popupsOnly: true)) closePanel();
                    },
                },
                child: Focus(
                    autofocus: true,
                    child: Scaffold(
                        body: Stack(fit: StackFit.expand, children: [
                            _PlaceSky(placeKey: state.selectedPlace),
                            SafeArea(
                                child: Row(children: [
                                    SizedBox(
                                        width: locationsWidth,
                                        child: CitiesTab(
                                            showSearch: _showSearch,
                                            onOpenSearch: () => setState(() => _showSearch = true),
                                            onClose: () => setState(() => _showSearch = false),
                                        ),
                                    ),
                                    Expanded(
                                        child: ForecastPage(
                                            key: _forecastKey,
                                            showSky: false,
                                            onAddCity: () => setState(() => _showSearch = true),
                                            overlay: Stack(fit: StackFit.expand, children: [
                                                Positioned(
                                                    top: 10,
                                                    right: 16,
                                                    child: _PanelButtons(
                                                        open: panelOpen ? state.tab : null,
                                                        onPressed: (tab) => tab == state.tab ? closePanel() : mainCubit.tab = tab,
                                                    ),
                                                ),
                                                FloatingPanel(
                                                    open: panelOpen,
                                                    child: IndexedStack(index: _panelTabs.indexOf(_panelTab), children: [for (final tab in _panelTabs) _withNavigator(tab)]),
                                                ),
                                            ]),
                                        ),
                                    ),
                                ]),
                            ),
                        ]),
                    ),
                ),
            ),
        );
    }
}

/// The first screen of a tab that has its own navigator. Looks up the layout
/// itself, because its route isn't rebuilt when the window is resized.
class _PanelTab extends StatelessWidget {
    final AppTab tab;

    const _PanelTab({ required this.tab });

    @override
    Widget build(BuildContext context) {
        final onClose = ResponsiveBreakpoints.of(context).isDesktop ? () => context.read<MainCubit>().tab = AppTab.forecast : null;
        return tab == AppTab.trips ? TripsPage(onClose: onClose) : Settings(onClose: onClose);
    }
}

/// Buttons on the forecast that open and close the floating panel.
class _PanelButtons extends StatelessWidget {
    final AppTab? open;
    final ValueChanged<AppTab> onPressed;

    const _PanelButtons({ required this.open, required this.onPressed });

    @override
    Widget build(BuildContext context) {
        final colors = Theme.of(context).colorScheme;
        return Row(mainAxisSize: MainAxisSize.min, children: [
            for (final destination in const [_trips, _settings])
                Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: IconButton(
                        tooltip: destination.label(context.l10n),
                        isSelected: open == destination.tab,
                        onPressed: () => onPressed(destination.tab),
                        icon: destination.iconWidget(),
                        selectedIcon: destination.iconWidget(selected: true),
                        style: IconButton.styleFrom(
                            fixedSize: const Size.square(44),
                            padding: EdgeInsets.zero,
                            foregroundColor: open == destination.tab ? colors.onPrimary : colors.onSurface,
                            backgroundColor: open == destination.tab ? colors.primary : colors.surfaceContainerLow.withValues(alpha: 0.85),
                        ),
                    ),
                ),
        ]);
    }
}

/// The sky of the place on screen, behind the whole window. Fades when the
/// weather differs between places.
class _PlaceSky extends StatelessWidget {
    final String? placeKey;

    const _PlaceSky({ required this.placeKey });

    @override
    Widget build(BuildContext context) {
        final scene = context.select<WeatherCubit, SkyScene?>((cubit) {
            final places = cubit.state.places;
            final place = (placeKey == null ? null : cubit.state.place(placeKey!)) ?? places.firstOrNull;
            final current = place?.city.forecast?.current;
            return current == null ? null : SkyScene.from(weatherCode: current.weatherCode, isDay: current.isDay);
        });
        final animate = context.select<SettingsCubit, bool>((settings) => settings.state.animatedBackground);

        return AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: scene == null
                ? const SizedBox.expand()
                : WeatherBackground(key: ValueKey(scene), scene: scene, animate: animate),
        );
    }
}
