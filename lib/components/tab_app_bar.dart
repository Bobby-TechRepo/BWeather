import 'package:bweather/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// The title of a tab: large on its own page; compact, with a close button, in
/// a floating panel (when [onClose] is set).
class TabAppBar extends StatelessWidget {
    final String title;
    final List<Widget> actions;
    final VoidCallback? onClose;

    const TabAppBar({ super.key, required this.title, this.actions = const [], this.onClose });

    @override
    Widget build(BuildContext context) {
        if (onClose == null) {
            return SliverAppBar.large(automaticallyImplyLeading: false, title: Text(title), actions: [...actions, const SizedBox(width: 8)]);
        }
        return SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            title: Text(title),
            actions: [
                ...actions,
                IconButton(tooltip: context.l10n.close, icon: const Icon(Icons.close), onPressed: onClose),
                const SizedBox(width: 8),
            ],
        );
    }
}
