import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';

/// Dark mode works; the other rows are placeholders.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(appBrightnessProvider) == Brightness.dark;
    return TabPage(
      title: 'Settings',
      slivers: [
        SliverSafeArea(
          top: false,
          sliver: SliverList.list(
            children: [
              CupertinoListSection.insetGrouped(
                header: const Text('Look'),
                children: [
                  MergeSemantics(
                    child: CupertinoListTile(
                      title: const Text('Dark mode'),
                      trailing: ThemeToggle(
                        dark: dark,
                        onChanged: ref
                            .read(appBrightnessProvider.notifier)
                            .setDark,
                      ),
                    ),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const Text('Your data'),
                footer: Text(
                  'Your wardrobe stays on this phone.',
                  style: AppText.footnote(context),
                ),
                children: const [
                  CupertinoListTile(
                    title: Text('Back up wardrobe'),
                    additionalInfo: _Value('Coming soon'),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const Text('About'),
                children: const [
                  CupertinoListTile(
                    title: Text('Version'),
                    additionalInfo: _Value('0.1.0'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ],
    );
  }
}

/// Right-hand value; capped so large text truncates instead of overflowing.
class _Value extends StatelessWidget {
  const _Value(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.4,
      ),
      child: Text(text, overflow: TextOverflow.ellipsis),
    );
  }
}
