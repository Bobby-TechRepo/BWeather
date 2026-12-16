import 'package:bweather/l10n/l10n.dart';
import 'package:bweather/components/forecast_view.dart';
import 'package:bweather/components/location_banner.dart';
import 'package:bweather/screens/cities.dart';
import 'package:bweather/states/forecast/weather_state.dart';
import 'package:bweather/states/main_cubit.dart';
import 'package:bweather/states/weather_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Swipeable forecast pages: the user's location first, then saved cities.
class ForecastPage extends StatefulWidget {
    /// Opens the city search. Null: as a full screen.
    final VoidCallback? onAddCity;

    /// False when the page sits on a sky drawn by its parent.
    final bool showSky;

    /// Floats over the forecast, under the location banner.
    final Widget? overlay;

    const ForecastPage({ super.key, this.onAddCity, this.showSky = true, this.overlay });

    @override
    State<ForecastPage> createState() => _ForecastPageState();
}

class _ForecastPageState extends State<ForecastPage> {
    // One controller for the lifetime of the page. (It used to be re-created on
    // every rebuild, which reset the pager whenever any forecast updated.)
    final PageController _controller = PageController();
    String? _joinedKeys;

    @override
    void dispose() {
        _controller.dispose();
        super.dispose();
    }

    /// Pages to [key]. Runs after the next frame so a city that was *just*
    /// added is already part of the PageView.
    void _jumpTo(String? key) {
        if (key == null) return;

        WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_controller.hasClients) return;
            final index = context.read<WeatherCubit>().state.indexOfPlace(key);
            final current = _controller.page?.round();
            if (index == -1 || current == index) return;

            if (current != null && (current - index).abs() == 1) {
                _controller.animateToPage(index, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
            } else {
                _controller.jumpToPage(index);
            }
        });
    }

    /// Keeps showing the same place when the list around it changes. If that
    /// place was removed, the one now on screen becomes the selected one.
    void _followPlace(List<String> keys) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_controller.hasClients || keys.isEmpty) return;
            final cubit = context.read<MainCubit>();
            final selected = cubit.state.selectedPlace;
            final page = (_controller.page?.round() ?? 0).clamp(0, keys.length - 1);
            if (selected == null || keys[page] == selected) return;

            final index = keys.indexOf(selected);
            if (index == -1) {
                cubit.placeVisible(keys[page]);
            } else {
                _controller.jumpToPage(index);
            }
        });
    }

    @override
    Widget build(BuildContext context) {
        // Rebuild only when the *list of places* changes, not on every forecast update.
        return BlocSelector<WeatherCubit, WeatherState, String>(
            selector: (state) => state.places.map((place) => place.key).join("|"),
            builder: (context, joinedKeys) {
                final keys = joinedKeys.isEmpty ? const <String>[] : joinedKeys.split("|");
                if (joinedKeys != _joinedKeys) {
                    _joinedKeys = joinedKeys;
                    _followPlace(keys);
                }

                return BlocListener<MainCubit, MainState>(
                    listenWhen: (previous, current) => previous.selectionRequest != current.selectionRequest,
                    listener: (context, state) => _jumpTo(state.selectedPlace),
                    child: Column(children: [
                        const LocationBanner(),
                        Expanded(
                            child: Stack(fit: StackFit.expand, children: [
                                keys.isEmpty
                                    ? _NoPlaces(onAddCity: widget.onAddCity ?? () => Navigator.of(context).pushNamed(CitiesScreen.routeName))
                                    : PageView.builder(
                                        controller: _controller,
                                        itemCount: keys.length,
                                        onPageChanged: (index) => context.read<MainCubit>().placeVisible(keys[index]),
                                        itemBuilder: (context, index) => ForecastView(key: ValueKey(keys[index]), placeKey: keys[index], showSky: widget.showSky),
                                    ),
                                ?widget.overlay,
                            ]),
                        ),
                    ]),
                );
            },
        );
    }
}

class _NoPlaces extends StatelessWidget {
    final VoidCallback onAddCity;

    const _NoPlaces({ required this.onAddCity });

    @override
    Widget build(BuildContext context) {
        final theme = Theme.of(context);
        final l10n = context.l10n;
        return Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.travel_explore, size: 64, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(l10n.noPlacesTitle, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(l10n.noPlacesBody, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                        onPressed: () => context.read<WeatherCubit>().useMyLocation(),
                        icon: const Icon(Icons.my_location),
                        label: Text(l10n.useMyLocation),
                    ),
                    TextButton(onPressed: onAddCity, child: Text(l10n.addCity)),
                ]),
            ),
        );
    }
}
