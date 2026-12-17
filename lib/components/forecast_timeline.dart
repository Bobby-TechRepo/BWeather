import 'dart:math' as math;

import 'package:bweather/components/fill_column.dart';
import 'package:bweather/components/sun_moon_card.dart';
import 'package:bweather/l10n/l10n.dart';
import 'package:bweather/utils/astronomy.dart';
import 'package:bweather/utils/utils.dart';
import 'package:bweather/utils/weather_codes.dart';
import 'package:bweather_repository/bweather_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// The week and its hours in one card, for wide windows: a tab for each day on
/// top, joined to a chart of the hours. The chart takes any height it is given. Choosing a day moves the chart to it;
/// moving through the chart selects the day.
class ForecastTimeline extends StatefulWidget {
    final Forecast forecast;

    /// The moon looks mirrored south of the equator.
    final double latitude;

    const ForecastTimeline({ super.key, required this.forecast, required this.latitude });

    @override
    State<ForecastTimeline> createState() => _ForecastTimelineState();
}

class _ForecastTimelineState extends State<ForecastTimeline> {
    static const _tabGap = 8.0, _panelPadding = 14.0, _axisWidth = 40.0;

    /// Hours are at least this wide; a whole number of them fills the chart.
    static const _minHourWidth = 60.0;

    final _scroll = ScrollController();
    final _hoveredHour = ValueNotifier<int?>(null);

    int _day = 0;
    double _hourWidth = 0;

    /// While the chart moves to a chosen day, the days it passes stay unselected.
    bool _movingToDay = false;

    late List<Hourly> _hours;

    @override
    void initState() {
        super.initState();
        _readHours();
        _scroll.addListener(_onScroll);
    }

    @override
    void didUpdateWidget(ForecastTimeline old) {
        super.didUpdateWidget(old);
        if (old.forecast == widget.forecast) return;
        final selected = _day < old.forecast.daily.length ? old.forecast.daily[_day].time : null;
        _readHours();
        _hoveredHour.value = null;
        // The list of days may start later after midnight; stay on the same date.
        final index = widget.forecast.daily.indexWhere((day) => selected != null && DateUtils.isSameDay(day.time, selected));
        _day = index == -1 ? _today : index;
    }

    @override
    void dispose() {
        _scroll.dispose();
        _hoveredHour.dispose();
        super.dispose();
    }

    int get _today {
        final today = widget.forecast.today();
        return math.max(0, widget.forecast.daily.indexWhere((day) => identical(day, today)));
    }

    /// The hours from now on that belong to one of the days.
    void _readHours() {
        final days = widget.forecast.daily;
        _hours = [
            for (final hour in widget.forecast.upcomingHours(widget.forecast.hourly.length))
                if (days.any((day) => DateUtils.isSameDay(day.time, hour.time))) hour,
        ];
        if (_day == 0) _day = _today;
    }

    /// Index of the first hour of [day], or null when its hours aren't known.
    int? _firstHourOf(int day) {
        final index = _hours.indexWhere((hour) => DateUtils.isSameDay(hour.time, widget.forecast.daily[day].time));
        return index == -1 ? null : index;
    }

    void _onScroll() {
        if (_movingToDay || _hourWidth == 0 || _hours.isEmpty) return;
        final first = (_scroll.offset / _hourWidth).round().clamp(0, _hours.length - 1);
        final day = widget.forecast.daily.indexWhere((day) => DateUtils.isSameDay(day.time, _hours[first].time));
        if (day != -1 && day != _day) setState(() => _day = day);
    }

    Future<void> _moveTo(double offset) async {
        final target = offset.clamp(0.0, _scroll.position.maxScrollExtent);
        if (MediaQuery.disableAnimationsOf(context)) {
            _scroll.jumpTo(target);
        } else {
            await _scroll.animateTo(target, duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
        }
    }

    Future<void> _selectDay(int day) async {
        final first = _firstHourOf(day);
        if (first == null) return;
        setState(() => _day = day);
        _movingToDay = true;
        await _moveTo(first * _hourWidth);
        _movingToDay = false;
    }

    void _page(int direction) {
        final page = (_scroll.position.viewportDimension / _hourWidth).round();
        _moveTo(((_scroll.offset / _hourWidth).round() + direction * math.max(1, page - 1)) * _hourWidth);
    }

    /// Keeps the same hour on the left when the window is resized.
    void _setHourWidth(double width) {
        final old = _hourWidth;
        if (old == width) return;
        _hourWidth = width;
        if (old == 0) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scroll.hasClients) _scroll.jumpTo(math.min((_scroll.offset / old).round() * width, _scroll.position.maxScrollExtent));
        });
    }

    @override
    Widget build(BuildContext context) {
        final days = widget.forecast.daily;
        if (days.isEmpty) return const SizedBox.shrink();

        final colors = Theme.of(context).colorScheme;
        final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260);
        final today = widget.forecast.today();

        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: LayoutBuilder(builder: (context, constraints) {
                final tabWidth = (constraints.maxWidth - _tabGap * (days.length - 1)) / days.length;
                final roomy = tabWidth >= 116;
                final tabHeight = roomy ? 88.0 : 112.0;

                return TweenAnimationBuilder<double>(
                    tween: Tween(end: _day.toDouble()),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    builder: (context, position, child) => CustomPaint(
                        painter: _CardPainter(
                            position: position, count: days.length, tabWidth: tabWidth, tabGap: _tabGap, tabHeight: tabHeight,
                            joined: _hours.isNotEmpty,
                            color: colors.surfaceContainer.withValues(alpha: 0.92),
                            tabColor: colors.surfaceContainerLow.withValues(alpha: 0.55),
                        ),
                        child: child,
                    ),
                    child: FillColumn(fill: 1, children: [
                        SizedBox(
                            height: tabHeight,
                            child: Row(spacing: _tabGap, children: [
                                for (int i = 0; i < days.length; i++)
                                    Expanded(
                                        child: _DayTab(
                                            day: days[i], isToday: identical(days[i], today), selected: i == _day, roomy: roomy,
                                            onTap: _firstHourOf(i) == null ? null : () => _selectDay(i),
                                        ),
                                    ),
                            ]),
                        ),
                        if (_hours.isEmpty) const SizedBox.shrink() else ...[
                            Padding(
                                padding: const EdgeInsets.fromLTRB(_panelPadding, _CardPainter.gap + _panelPadding, _panelPadding, 0),
                                child: LayoutBuilder(builder: (context, constraints) => _chart(context, constraints)),
                            ),
                            Padding(
                                padding: const EdgeInsets.fromLTRB(_panelPadding + 4, 10, _panelPadding + 4, 14),
                                child: _Legend(day: days[_day], latitude: widget.latitude),
                            ),
                        ],
                    ]),
                );
            }),
        );
    }

    Widget _chart(BuildContext context, BoxConstraints constraints) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final view = constraints.maxWidth - _axisWidth;
        // Fills a taller card.
        final height = math.max(constraints.minHeight, _ChartPainter.minHeight);
        final plotMiddle = (_ChartPainter.plotTop + _ChartPainter.plotBottomOf(height)) / 2;
        _setHourWidth(view / math.max(1, (view / _minHourWidth).floor()));

        final scale = _TemperatureScale.of(_hours, plotBottom: _ChartPainter.plotBottomOf(height));
        final labels = theme.textTheme.labelSmall!.copyWith(color: colors.onSurfaceVariant);
        final isCurrent = DateUtils.isSameDay(_hours.first.time, widget.forecast.localNow());

        return SizedBox(
            height: height,
            child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                    child: ExcludeSemantics(
                        child: CustomPaint(painter: _AxisPainter(scale: scale, style: labels, line: colors.outlineVariant.withValues(alpha: 0.5), axisWidth: _axisWidth)),
                    ),
                ),
                Positioned.fill(
                    left: _axisWidth,
                    child: ClipRect(
                        child: CustomPaint(
                            painter: _ChartPainter(
                                hours: _hours, days: widget.forecast.daily, scale: scale, hourWidth: _hourWidth, scroll: _scroll,
                                locale: context.localeName, style: labels.copyWith(color: colors.onSurface),
                                feelsLikeColor: colors.onSurfaceVariant, rainColor: colors.primary, gridColor: colors.outlineVariant.withValues(alpha: 0.5),
                            ),
                        ),
                    ),
                ),
                // Labels and icons of the hours. This is also what scrolls, with the
                // chart painted behind it.
                Positioned.fill(
                    left: _axisWidth,
                    child: MouseRegion(
                        onExit: (_) => _hoveredHour.value = null,
                        onHover: (event) => _hoveredHour.value = _hourAt(event.localPosition.dx),
                        child: NotificationListener<ScrollUpdateNotification>(
                            onNotification: (_) { _hoveredHour.value = null; return false; },
                            child: ListView.builder(
                                controller: _scroll,
                                scrollDirection: Axis.horizontal,
                                itemExtent: _hourWidth,
                                itemCount: _hours.length,
                                itemBuilder: (context, index) => GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _hoveredHour.value = index,
                                    child: _HourColumn(hour: _hours[index], isNight: widget.forecast.isNight(_hours[index]), isNow: index == 0 && isCurrent),
                                ),
                            ),
                        ),
                    ),
                ),
                Positioned.fill(
                    left: _axisWidth,
                    child: IgnorePointer(
                        child: ValueListenableBuilder(
                            valueListenable: _hoveredHour,
                            builder: (context, index, _) => index == null || index >= _hours.length || !_scroll.hasClients
                                ? const SizedBox.shrink()
                                : _HourDetails(hour: _hours[index], x: (index + 0.5) * _hourWidth - _scroll.offset, width: view, scale: scale),
                        ),
                    ),
                ),
                Positioned(
                    left: _axisWidth - 18,
                    top: plotMiddle - _PageButton.size / 2,
                    child: _PageButton(scroll: _scroll, forward: false, onPressed: () => _page(-1)),
                ),
                Positioned(
                    right: -8,
                    top: plotMiddle - _PageButton.size / 2,
                    child: _PageButton(scroll: _scroll, forward: true, onPressed: () => _page(1)),
                ),
            ]),
        );
    }

    int? _hourAt(double x) {
        final index = ((x + _scroll.offset) / _hourWidth).floor();
        return index < 0 || index >= _hours.length ? null : index;
    }
}

class _DayTab extends StatelessWidget {
    final Daily day;
    final bool isToday, selected, roomy;

    /// Null when the hours of this day aren't known (an old forecast, offline).
    final VoidCallback? onTap;

    const _DayTab({ required this.day, required this.isToday, required this.selected, required this.roomy, required this.onTap });

    @override
    Widget build(BuildContext context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final weatherCode = WeatherCode.decode(code: day.weatherCode, isNight: false);
        final min = roundTemp(day.temperatureMin.value), max = roundTemp(day.temperatureMax.value), unit = day.temperatureMax.unit;
        final rainChance = day.precipitationProbabilityMax;
        final title = isToday ? l10n.today : shortDay(day.time, context.localeName);

        final heading = Text(
            title, maxLines: 1, softWrap: false,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: colors.onSurface),
        );
        final high = Text("$max°", style: theme.textTheme.titleMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w600, height: 1.2, color: colors.onSurface));
        final low = Text("$min°", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w400, height: 1.2, color: colors.onSurfaceVariant));
        final date = Text("${day.time.day}", style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant));

        return Semantics(
            button: onTap != null,
            selected: selected,
            label: "${l10n.semanticsDay(title, weatherCode.describe(l10n), "$min$unit", "$max$unit")}${rainChance == null ? "" : ", ${l10n.semanticsRainChance(rainChance.value)}"}",
            excludeSemantics: true,
            onTap: onTap,
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    borderRadius: BorderRadius.circular(_CardPainter.radius),
                    onTap: onTap,
                    child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: roomy ? 14 : 4, vertical: 10),
                        child: roomy
                            ? Column(children: [
                                Row(children: [date, const SizedBox(width: 6), Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: heading))]),
                                Expanded(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(children: [
                                            SvgPicture.asset(weatherCode.image, width: 52, height: 52),
                                            const SizedBox(width: 8),
                                            Column(children: [high, low]),
                                        ]),
                                    ),
                                ),
                            ])
                            : Column(children: [
                                FittedBox(fit: BoxFit.scaleDown, child: Row(children: [date, const SizedBox(width: 5), heading])),
                                Expanded(child: SvgPicture.asset(weatherCode.image, width: 48)),
                                FittedBox(fit: BoxFit.scaleDown, child: Row(children: [high, const SizedBox(width: 6), low])),
                            ]),
                    ),
                ),
            ),
        );
    }
}

/// One hour above the chart: the time, the weather and the temperature.
class _HourColumn extends StatelessWidget {
    final Hourly hour;
    final bool isNight, isNow;

    const _HourColumn({ required this.hour, required this.isNight, required this.isNow });

    @override
    Widget build(BuildContext context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final weatherCode = WeatherCode.decode(code: hour.weatherCode, isNight: isNight);
        final temperature = roundTemp(hour.temperature.value);
        final title = isNow ? l10n.now : formatHour(hour.time, context.localeName);

        return Semantics(
            label: "$title: ${weatherCode.describe(l10n)}, $temperature${hour.temperature.unit}, ${l10n.semanticsRainChance(hour.precipitationProbability.value)}",
            excludeSemantics: true,
            child: Column(children: [
                SizedBox(
                    height: 18,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: theme.textTheme.bodySmall?.copyWith(fontWeight: isNow ? FontWeight.w700 : FontWeight.w400, color: isNow ? colors.onSurface : colors.onSurfaceVariant))),
                ),
                SvgPicture.asset(weatherCode.image, width: 34, height: 34),
                SizedBox(height: 20, child: FittedBox(fit: BoxFit.scaleDown, child: Text("$temperature°", style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: colors.onSurface)))),
            ]),
        );
    }
}

/// The dots and the small card of the hour under the mouse.
class _HourDetails extends StatelessWidget {
    final Hourly hour;
    final double x, width;
    final _TemperatureScale scale;

    const _HourDetails({ required this.hour, required this.x, required this.width, required this.scale });

    static const _cardWidth = 168.0;

    @override
    Widget build(BuildContext context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final style = theme.textTheme.bodySmall!.copyWith(color: colors.onInverseSurface);

        Widget line(String label, String value) => Row(children: [
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
            const SizedBox(width: 8),
            Text(value, style: style.copyWith(fontWeight: FontWeight.w700)),
        ]);
        Widget dot(double value) => Positioned(
            left: x - 5, top: scale.y(value) - 5,
            child: Container(width: 10, height: 10, decoration: BoxDecoration(color: colors.onSurface, shape: BoxShape.circle, border: Border.all(color: colors.surface, width: 2))),
        );

        final toRight = x + 12 + _cardWidth <= width;
        return Stack(clipBehavior: Clip.none, children: [
            dot(hour.apparentTemperature.value),
            dot(hour.temperature.value),
            Positioned(
                left: (toRight ? x + 12 : x - 12 - _cardWidth).clamp(0.0, math.max(0.0, width - _cardWidth)),
                top: _ChartPainter.plotTop + 8,
                width: _cardWidth,
                child: Material(
                    elevation: 4,
                    color: colors.inverseSurface,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text("${shortDay(hour.time, context.localeName)} · ${formatHour(hour.time, context.localeName)}", style: style),
                            const SizedBox(height: 2),
                            line(l10n.chartLegendTemperature, "${roundTemp(hour.temperature.value)}°"),
                            line(l10n.chartLegendFeelsLike, "${roundTemp(hour.apparentTemperature.value)}°"),
                            line(l10n.chartLegendRain, "${hour.precipitationProbability.value}%"),
                        ]),
                    ),
                ),
            ),
        ]);
    }
}

/// Moves the chart by a screenful. Hidden at the end it points to.
class _PageButton extends StatelessWidget {
    final ScrollController scroll;
    final bool forward;
    final VoidCallback onPressed;

    static const size = 36.0;

    const _PageButton({ required this.scroll, required this.forward, required this.onPressed });

    @override
    Widget build(BuildContext context) {
        final colors = Theme.of(context).colorScheme;
        final material = MaterialLocalizations.of(context);
        return ListenableBuilder(
            listenable: scroll,
            builder: (context, child) {
                // Before the first layout the chart is at its start.
                final ready = scroll.hasClients && scroll.position.hasContentDimensions;
                final visible = ready ? (forward ? scroll.position.extentAfter > 1 : scroll.position.extentBefore > 1) : forward;
                return Visibility(visible: visible, child: child!);
            },
            child: IconButton(
                tooltip: forward ? material.nextPageTooltip : material.previousPageTooltip,
                onPressed: onPressed,
                icon: Icon(forward ? Icons.chevron_right : Icons.chevron_left),
                style: IconButton.styleFrom(
                    fixedSize: const Size.square(size), minimumSize: const Size.square(size), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: colors.surfaceBright, foregroundColor: colors.onSurface, elevation: 3, shadowColor: colors.shadow,
                ),
            ),
        );
    }
}

class _Legend extends StatelessWidget {
    final Daily day;
    final double latitude;

    const _Legend({ required this.day, required this.latitude });

    @override
    Widget build(BuildContext context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final style = theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
        // The evening of the selected day.
        final moon = MoonInfo.at(day.time.add(const Duration(hours: 21)));

        Widget item(Widget mark, String label) => Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [mark, Flexible(child: Text(label, style: style))]);

        return Wrap(alignment: WrapAlignment.spaceBetween, spacing: 16, runSpacing: 6, children: [
            Wrap(spacing: 16, runSpacing: 6, children: [
                item(
                    Container(
                        width: 18, height: 10,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), gradient: LinearGradient(colors: [for (final celsius in const [5.0, 18.0, 27.0, 36.0]) temperatureColor(celsius)])),
                    ),
                    l10n.chartLegendTemperature,
                ),
                item(Container(width: 18, height: 2.5, decoration: BoxDecoration(color: colors.onSurfaceVariant, borderRadius: BorderRadius.circular(2))), l10n.chartLegendFeelsLike),
                item(Container(width: 18, height: 10, decoration: BoxDecoration(color: colors.primary.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(5))), l10n.chartLegendRain),
            ]),
            item(
                SizedBox.square(
                    dimension: 16,
                    child: CustomPaint(painter: MoonPainter(fraction: moon.fraction, southern: latitude < 0, lit: const Color(0xFFF0C64A), shadow: colors.onSurface.withValues(alpha: 0.18))),
                ),
                moonPhaseName(l10n, moon.phase),
            ),
        ]);
    }
}

/// Colour of a temperature in °C, from cold blue to hot red.
Color temperatureColor(double celsius) {
    const stops = [
        (-10.0, Color(0xFF6C7BE0)), (2.0, Color(0xFF4FA3E8)), (12.0, Color(0xFF45BFB4)), (20.0, Color(0xFF7CC86A)),
        (26.0, Color(0xFFF0C64A)), (31.0, Color(0xFFF59A45)), (37.0, Color(0xFFEC6150)), (44.0, Color(0xFFC93B63)),
    ];
    if (celsius <= stops.first.$1) return stops.first.$2;
    for (int i = 1; i < stops.length; i++) {
        final (from, fromColor) = stops[i - 1];
        final (to, toColor) = stops[i];
        if (celsius <= to) return Color.lerp(fromColor, toColor, (celsius - from) / (to - from))!;
    }
    return stops.last.$2;
}

/// Maps temperatures to heights in the chart. One scale for the whole week, so
/// days can be compared while moving through it.
@immutable
class _TemperatureScale {
    final double low, high, step;

    /// Where [low] is.
    final double plotBottom;

    const _TemperatureScale(this.low, this.high, this.step, { required this.plotBottom });

    factory _TemperatureScale.of(List<Hourly> hours, { required double plotBottom }) {
        double min = double.infinity, max = -double.infinity;
        for (final hour in hours) {
            min = math.min(min, math.min(hour.temperature.value, hour.apparentTemperature.value));
            max = math.max(max, math.max(hour.temperature.value, hour.apparentTemperature.value));
        }
        for (final step in const [2.0, 5.0, 10.0, 20.0]) {
            // One step of room below, so the coldest hour still has some colour.
            final low = ((min - step / 2) / step).floor() * step, high = math.max((max / step).ceil() * step, low + step);
            if ((high - low) / step <= 4 || step == 20) return _TemperatureScale(low, high, step, plotBottom: plotBottom);
        }
        throw StateError("unreachable");
    }

    double y(double value) => plotBottom - (value - low) / (high - low) * (plotBottom - _ChartPainter.plotTop);

    @override
    bool operator ==(Object other) => other is _TemperatureScale && other.low == low && other.high == high && other.step == step && other.plotBottom == plotBottom;

    @override
    int get hashCode => Object.hash(low, high, step, plotBottom);
}

/// The card: a panel joined to the selected tab, and the other tabs.
class _CardPainter extends CustomPainter {
    /// Index of the selected tab; in between two while it moves.
    final double position;
    final int count;
    final double tabWidth, tabGap, tabHeight;

    /// Without hours there is no panel, only tabs.
    final bool joined;
    final Color color, tabColor;

    static const radius = 20.0;

    /// Space between the other tabs and the panel.
    static const gap = 8.0;

    _CardPainter({
        required this.position, required this.count, required this.tabWidth, required this.tabGap, required this.tabHeight,
        required this.joined, required this.color, required this.tabColor,
    });

    @override
    void paint(Canvas canvas, Size size) {
        final left = position * (tabWidth + tabGap), right = left + tabWidth;
        final panelTop = tabHeight + gap;
        const r = Radius.circular(radius);

        final card = Path();
        if (joined) {
            // At the edges the panel's corner and the curve into the tab shrink
            // together, until the tab and the panel share one straight side.
            void corner(double room, { required bool atLeft }) {
                final fit = (room / (radius * 2)).clamp(0.0, 1.0), q = Radius.circular(radius * fit);
                if (atLeft) {
                    card
                        ..moveTo(0, panelTop + radius * fit)
                        ..arcToPoint(Offset(radius * fit, panelTop), radius: q)
                        ..lineTo(left - radius * fit, panelTop)
                        ..arcToPoint(Offset(left, panelTop - radius * fit), radius: q, clockwise: false);
                } else {
                    card
                        ..lineTo(right, panelTop - radius * fit)
                        ..arcToPoint(Offset(right + radius * fit, panelTop), radius: q, clockwise: false)
                        ..lineTo(size.width - radius * fit, panelTop)
                        ..arcToPoint(Offset(size.width, panelTop + radius * fit), radius: q);
                }
            }
            corner(math.max(0, left), atLeft: true);
            card
                ..lineTo(left, radius)
                ..arcToPoint(Offset(left + radius, 0), radius: r)
                ..lineTo(right - radius, 0)
                ..arcToPoint(Offset(right, radius), radius: r);
            corner(math.max(0, size.width - right), atLeft: false);
            card
                ..lineTo(size.width, size.height - radius)
                ..arcToPoint(Offset(size.width - radius, size.height), radius: r)
                ..lineTo(radius, size.height)
                ..arcToPoint(Offset(0, size.height - radius), radius: r)
                ..close();
        }

        // The other tabs, without the part that the moving tab covers.
        final tabs = Path();
        for (int i = 0; i < count; i++) {
            if (joined && (i - position).abs() < 0.001) continue;
            tabs.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * (tabWidth + tabGap), 0, tabWidth, tabHeight), r));
        }
        canvas.drawPath(joined ? Path.combine(PathOperation.difference, tabs, card) : tabs, Paint()..color = tabColor);
        if (joined) canvas.drawPath(card, Paint()..color = color);
    }

    @override
    bool shouldRepaint(_CardPainter old) =>
        old.position != position || old.count != count || old.tabWidth != tabWidth || old.tabHeight != tabHeight
        || old.joined != joined || old.color != color || old.tabColor != tabColor;
}

/// Temperature lines and their labels, which stay in place while scrolling.
class _AxisPainter extends CustomPainter {
    final _TemperatureScale scale;
    final TextStyle style;
    final Color line;
    final double axisWidth;

    _AxisPainter({ required this.scale, required this.style, required this.line, required this.axisWidth });

    @override
    void paint(Canvas canvas, Size size) {
        final paint = Paint()..color = line;
        for (double value = scale.low; value <= scale.high + 0.01; value += scale.step) {
            final y = scale.y(value);
            canvas.drawLine(Offset(axisWidth, y), Offset(size.width, y), paint);
            _drawText(canvas, "${value.round()}°", style, (text) => Offset(axisWidth - 8 - text.width, y - text.height / 2));
        }
    }

    @override
    bool shouldRepaint(_AxisPainter old) => old.scale != scale || old.style != style || old.line != line;
}

void _drawText(Canvas canvas, String text, TextStyle style, Offset Function(Size size) place) {
    final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    painter.paint(canvas, place(painter.size));
    painter.dispose();
}

/// Draws the hours in view: temperature, feels like, sunrise and sunset, and the
/// chance of rain. Follows [scroll] without rebuilding anything.
class _ChartPainter extends CustomPainter {
    final List<Hourly> hours;
    final List<Daily> days;
    final _TemperatureScale scale;
    final double hourWidth;
    final ScrollController scroll;
    final String locale;
    final TextStyle style;
    final Color feelsLikeColor, rainColor, gridColor;

    static const plotTop = 84.0, rainHeight = 18.0, minHeight = 208.0;

    /// The rain band is at the bottom of the chart; the rest is for the temperatures.
    static double plotBottomOf(double height) => height - rainHeight - 6;

    double get plotBottom => scale.plotBottom;
    double get rainTop => plotBottom + 6;

    _ChartPainter({
        required this.hours, required this.days, required this.scale, required this.hourWidth, required this.scroll,
        required this.locale, required this.style, required this.feelsLikeColor, required this.rainColor, required this.gridColor,
    }): super(repaint: scroll);

    @override
    void paint(Canvas canvas, Size size) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        final first = math.max(0, (offset / hourWidth).floor() - 1);
        final last = math.min(hours.length - 1, ((offset + size.width) / hourWidth).ceil() + 1);
        if (last < first) return;
        double x(num index) => (index + 0.5) * hourWidth - offset;

        // A line at each midnight.
        for (int i = math.max(1, first); i <= last; i++) {
            if (hours[i].time.hour == 0) canvas.drawLine(Offset(x(i - 0.5), 0), Offset(x(i - 0.5), size.height), Paint()..color = gridColor);
        }

        final start = first == 0 ? x(-0.5) : x(first), end = last == hours.length - 1 ? x(last + 0.5) : x(last);
        Path curve(double Function(Hourly) value) {
            final path = Path()..moveTo(start, scale.y(value(hours[first])))..lineTo(x(first), scale.y(value(hours[first])));
            for (int i = first + 1; i <= last; i++) {
                final middle = x(i - 0.5), from = scale.y(value(hours[i - 1])), to = scale.y(value(hours[i]));
                path.cubicTo(middle, from, middle, to, x(i), to);
            }
            return path..lineTo(end, scale.y(value(hours[last])));
        }

        // Temperature: an area coloured by how warm it is, fading downwards.
        final temperature = curve((hour) => hour.temperature.value);
        final area = Path.from(temperature)..lineTo(end, plotBottom)..lineTo(start, plotBottom)..close();
        final bounds = Rect.fromLTRB(start, plotTop, end, plotBottom);
        final span = math.max(1.0, end - start);
        final warmth = last == first ? null : LinearGradient(
            colors: [for (int i = first; i <= last; i++) temperatureColor(_celsius(hours[i].temperature))],
            stops: [for (int i = first; i <= last; i++) ((x(i) - start) / span).clamp(0.0, 1.0)],
        ).createShader(bounds);
        final fill = Paint();
        if (warmth == null) { fill.color = temperatureColor(_celsius(hours[first].temperature)); } else { fill.shader = warmth; }

        canvas.saveLayer(bounds, Paint());
        canvas.drawPath(area, fill);
        canvas.drawRect(bounds, Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xB3000000), Color(0x14000000)]).createShader(bounds));
        canvas.restore();
        canvas.drawPath(temperature, fill..style = PaintingStyle.stroke..strokeWidth = 2.5);

        canvas.drawPath(curve((hour) => hour.apparentTemperature.value), Paint()
            ..color = feelsLikeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.75);

        _paintRain(canvas, first, last, x);
        for (final day in days) {
            if (day.sunrise != null) _paintSun(canvas, size, day.sunrise!, Icons.wb_twilight, x);
            if (day.sunset != null) _paintSun(canvas, size, day.sunset!, Icons.nightlight_outlined, x);
        }
    }

    /// A band along the bottom, stronger when rain is more likely.
    void _paintRain(Canvas canvas, int first, int last, double Function(num) x) {
        canvas.save();
        // Rounded ends where the chart itself starts and ends.
        canvas.clipRRect(RRect.fromLTRBR(x(-0.5), rainTop, x(hours.length - 0.5), rainTop + rainHeight, const Radius.circular(rainHeight / 2)));
        for (int i = first; i <= last; i++) {
            final chance = hours[i].precipitationProbability.value.clamp(0, 100);
            canvas.drawRect(Rect.fromLTRB(x(i - 0.5), rainTop, x(i + 0.5), rainTop + rainHeight), Paint()..isAntiAlias = false..color = rainColor.withValues(alpha: 0.07 + 0.43 * chance / 100));
            if (chance > 0) {
                _drawText(canvas, "$chance%", style, (text) => Offset(x(i) - text.width / 2, rainTop + (rainHeight - text.height) / 2));
            }
        }
        canvas.restore();
    }

    void _paintSun(Canvas canvas, Size size, DateTime time, IconData icon, double Function(num) x) {
        final position = x(time.difference(hours.first.time).inMinutes / 60);
        if (time.isBefore(hours.first.time) || position < -90 || position > size.width + 10) return;
        const iconSize = 14.0;
        final y = plotBottom - 16;
        final iconStyle = TextStyle(inherit: false, fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: iconSize, color: style.color);
        _drawText(canvas, String.fromCharCode(icon.codePoint), iconStyle, (_) => Offset(position - iconSize / 2, y - 1));
        _drawText(canvas, formatClock(time, locale), style, (text) => Offset(position + iconSize / 2 + 4, y + (iconSize - text.height) / 2));
    }

    double _celsius(Value<double> temperature) => temperature.unit.contains("F") ? (temperature.value - 32) / 1.8 : temperature.value;

    @override
    bool shouldRepaint(_ChartPainter old) =>
        !listEquals(old.hours, hours) || !listEquals(old.days, days) || old.scale != scale || old.hourWidth != hourWidth || old.scroll != scroll || old.locale != locale
        || old.style != style || old.feelsLikeColor != feelsLikeColor || old.rainColor != rainColor || old.gridColor != gridColor;
}
