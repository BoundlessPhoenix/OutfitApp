import 'package:flutter/widgets.dart';

/// For scroll views under a collapsing large title; see [HoldSafeScrollPosition].
class HoldSafeScrollController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return HoldSafeScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

/// Framework bug workaround: the large-title snap can replace a hold before Scrollable stores it.
class HoldSafeScrollPosition extends ScrollPositionWithSingleContext {
  HoldSafeScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  @override
  ScrollHoldController hold(VoidCallback holdCancelCallback) {
    var released = false;
    final hold = super.hold(() {
      released = true;
      holdCancelCallback();
    });
    return released ? _ReleasedHold(holdCancelCallback) : hold;
  }
}

class _ReleasedHold implements ScrollHoldController {
  const _ReleasedHold(this._onCancel);

  final VoidCallback _onCancel;

  // Another activity already owns the position, so only tell the Scrollable.
  @override
  void cancel() => _onCancel();
}
