import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';

/// Look (Dark Mode) and About.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(appBrightnessProvider) == Brightness.dark;
    final debug = ref.watch(debugDetailsProvider);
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
                header: 'About',
                footer: debug
                    ? Text(
                        'Debug details are on. Tap Version 7 times to turn them off.',
                        style: AppText.footnote(context),
                      )
                    : null,
                children: const [_VersionRow()],
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ],
    );
  }
}

/// Seven quick taps toggle the debug details; the row never lights up, so it stays hidden.
class _VersionRow extends ConsumerStatefulWidget {
  const _VersionRow();

  @override
  ConsumerState<_VersionRow> createState() => _VersionRowState();
}

class _VersionRowState extends ConsumerState<_VersionRow> {
  var _taps = 0;
  Timer? _reset;

  void _tap() {
    _reset?.cancel();
    if (++_taps < AppDebug.unlockTaps) {
      _reset = Timer(AppDebug.unlockGap, () => _taps = 0);
      return;
    }
    _taps = 0;
    unawaited(HapticFeedback.mediumImpact());
    ref.read(debugDetailsProvider.notifier).toggle();
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _tap,
      child: const CupertinoListTile(
        title: Text('Version'),
        additionalInfo: AppListValue('0.1.0'),
      ),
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
