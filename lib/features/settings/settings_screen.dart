import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';

/// Dark Mode works; the other rows are placeholders.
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
              AppListSection(
                header: 'Look',
                children: [
                  CupertinoListTile(
                    // VoiceOver hears one steady "Dark Mode" switch from the pill instead.
                    title: ExcludeSemantics(child: _ModeLabel(dark: dark)),
                    trailing: ThemeToggle(
                      dark: dark,
                      semanticLabel: 'Dark Mode',
                      onChanged: ref
                          .read(appBrightnessProvider.notifier)
                          .setDark,
                    ),
                  ),
                ],
              ),
              AppListSection(
                header: 'Your Data',
                footer: Text(
                  'Your wardrobe stays on this phone.',
                  style: AppText.footnote(context),
                ),
                children: const [
                  CupertinoListTile(
                    title: Text('Back Up Wardrobe'),
                    additionalInfo: AppListValue('Coming Soon'),
                  ),
                ],
              ),
              const AppListSection(
                header: 'About',
                children: [
                  CupertinoListTile(
                    title: Text('Version'),
                    additionalInfo: AppListValue('0.1.0'),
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

/// Names the current look; crossfades when it changes.
class _ModeLabel extends StatelessWidget {
  const _ModeLabel({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : AppMotion.labelFade,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [...previous, ?current],
      ),
      child: Text(dark ? 'Dark Mode' : 'Light Mode', key: ValueKey(dark)),
    );
  }
}
