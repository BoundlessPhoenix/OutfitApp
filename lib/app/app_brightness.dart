import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Light or dark, chosen in Settings. Starts light; in memory only for now.
final appBrightnessProvider = NotifierProvider<AppBrightness, Brightness>(
  AppBrightness.new,
);

class AppBrightness extends Notifier<Brightness> {
  @override
  Brightness build() => Brightness.light;

  void setDark(bool dark) => state = dark ? Brightness.dark : Brightness.light;
}
