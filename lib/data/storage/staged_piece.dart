import 'package:flutter/foundation.dart';

/// A piece whose files sit in `staging/<id>/`, waiting for Save or Cancel.
@immutable
class StagedPiece {
  const StagedPiece({required this.id});

  final String id;

  @override
  bool operator ==(Object other) => other is StagedPiece && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
