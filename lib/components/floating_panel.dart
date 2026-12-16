import 'package:material_ui/material_ui.dart';

/// A rounded panel that floats over the right side of the page, for wide windows.
///
/// The page beside it stays usable. Closing only hides [child], so whatever was
/// open in it (even a half-filled form) is still there next time.
class FloatingPanel extends StatelessWidget {
    final bool open;
    final Widget child;

    /// Space to the edges of the page. The top leaves room for the buttons that
    /// open and close the panel.
    static const margin = EdgeInsets.fromLTRB(16, 64, 16, 16);
    static const maxWidth = 440.0;

    const FloatingPanel({ super.key, required this.open, required this.child });

    @override
    Widget build(BuildContext context) {
        final colors = Theme.of(context).colorScheme;
        final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220);

        return IgnorePointer(
            ignoring: !open,
            child: ExcludeFocus(
                excluding: !open,
                child: ExcludeSemantics(
                    excluding: !open,
                    child: AnimatedSlide(
                        offset: open ? Offset.zero : const Offset(0.08, 0),
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        child: AnimatedOpacity(
                            opacity: open ? 1 : 0,
                            duration: duration,
                            child: Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                    padding: margin,
                                    child: ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: maxWidth),
                                        child: Material(
                                            elevation: 12,
                                            color: colors.surfaceContainerLowest,
                                            surfaceTintColor: Colors.transparent,
                                            clipBehavior: Clip.antiAlias,
                                            shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(24),
                                                side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                                            ),
                                            child: child,
                                        ),
                                    ),
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        );
    }
}
