import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/theme.dart';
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
              _Section(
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
              _Section(
                header: 'Your Data',
                footer: Text(
                  'Your wardrobe stays on this phone.',
                  style: AppText.footnote(context),
                ),
                children: const [
                  CupertinoListTile(
                    title: Text('Back Up Wardrobe'),
                    additionalInfo: _Value('Coming Soon'),
                  ),
                ],
              ),
              const _Section(
                header: 'About',
                children: [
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

/// Inset-grouped section on the app's own surfaces.
class _Section extends StatelessWidget {
  const _Section({required this.header, required this.children, this.footer});

  final String header;
  final Widget? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: Text(header),
      footer: footer,
      backgroundColor: AppColors.pageBackground.resolveFrom(context),
      separatorColor: AppColors.separator.resolveFrom(context),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      children: children,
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
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppColors.secondaryText.resolveFrom(context)),
      ),
    );
  }
}
