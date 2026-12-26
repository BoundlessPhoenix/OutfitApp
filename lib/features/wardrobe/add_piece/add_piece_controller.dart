import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/storage/cutout_runner.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/platform/photo_source.dart';
import 'package:outfit_engine/outfit_engine.dart';

enum AddPiecePhase {
  /// No photo yet.
  empty,
  processing,
  ready,

  /// The photo opened but no clean cutout came out of it.
  failed,
  unreadable,
  saving,

  /// Save failed but the files are still staged, so Save can be tried again.
  saveFailed,

  /// Save failed and took the staged files with it: only a new photo helps.
  saveLost,
  saved,

  /// The cutout worked, but a saved piece already has this exact photo.
  duplicate,
}

@immutable
class AddPieceState {
  const AddPieceState({
    required this.phase,
    this.staged,
    this.category,
    this.type,
  });

  final AddPiecePhase phase;

  /// The staged files; null before a photo, while processing, or when it couldn't be read.
  final StagedPiece? staged;
  final ClothingCategory? category;

  /// One of [category]'s types.
  final GarmentType? type;

  bool get canSave =>
      (phase == AddPiecePhase.ready || phase == AddPiecePhase.saveFailed) &&
      type != null;

  /// Saving or saved: nothing on the screen changes any more.
  bool get isFinishing =>
      phase == AddPiecePhase.saving || phase == AddPiecePhase.saved;

  @override
  bool operator ==(Object other) =>
      other is AddPieceState &&
      other.phase == phase &&
      other.staged == staged &&
      other.category == category &&
      other.type == type;

  @override
  int get hashCode => Object.hash(phase, staged, category, type);

  @override
  String toString() =>
      'AddPieceState(${phase.name}, $staged, $category, $type)';
}

/// One New Piece screen, keyed by an object the screen owns.
final addPieceProvider = NotifierProvider.autoDispose
    .family<AddPieceController, AddPieceState, Object>(
      (_) => AddPieceController(),
    );

/// Cuts the photo out, holds the category and type, saves; staged files it doesn't save are discarded.
class AddPieceController extends Notifier<AddPieceState> {
  late CutoutRunner _runner;
  late WardrobeRepository _repository;

  // Staged files this screen still owns.
  StagedPiece? _staged;

  // Bumped per photo, so a slow earlier run can't overwrite a retake.
  int _run = 0;
  bool _disposed = false;

  @override
  AddPieceState build() {
    _runner = ref.watch(cutoutRunnerProvider);
    _repository = ref.watch(wardrobeRepositoryProvider);
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _run++;
      _discardStaged();
    });
    return const AddPieceState(phase: AddPiecePhase.empty);
  }

  /// Cuts out [photo], replacing any earlier one; the chosen category and type stay.
  void usePhoto(PickedPhoto photo) {
    if (state.isFinishing) return;
    _discardStaged();
    state = AddPieceState(
      phase: AddPiecePhase.processing,
      category: state.category,
      type: state.type,
    );
    unawaited(_stage(photo));
  }

  /// A different category clears the type, which belonged to the old one.
  void selectCategory(ClothingCategory category) {
    if (state.isFinishing || category == state.category) return;
    state = AddPieceState(
      phase: state.phase,
      staged: state.staged,
      category: category,
    );
  }

  void selectType(GarmentType type) {
    if (state.isFinishing) return;
    state = AddPieceState(
      phase: state.phase,
      staged: state.staged,
      category: type.category,
      type: type,
    );
  }

  /// Moves the piece into the wardrobe; false if it couldn't be saved.
  Future<bool> save() async {
    final staged = _staged;
    final type = state.type;
    if (!state.canSave || staged == null || type == null) return false;
    // Not ours while it moves, so leaving mid-save can't discard it.
    _staged = null;
    state = _withPhase(AddPiecePhase.saving);
    try {
      await _repository.addFromStaged(staged, type: type);
    } catch (error) {
      final duplicate = error is DuplicatePieceException;
      final intact = await _runner.hasFiles(staged);
      if (_disposed) {
        if (intact) await _runner.discard(staged);
        return false;
      }
      if (intact) {
        _staged = staged;
        state = _withPhase(
          duplicate ? AddPiecePhase.duplicate : AddPiecePhase.saveFailed,
        );
      } else {
        await _runner.discard(staged);
        if (_disposed) return false;
        state = AddPieceState(
          phase: duplicate ? AddPiecePhase.duplicate : AddPiecePhase.saveLost,
          category: state.category,
          type: state.type,
        );
      }
      return false;
    }
    if (!_disposed) state = _withPhase(AddPiecePhase.saved);
    return true;
  }

  Future<void> _stage(PickedPhoto photo) async {
    final run = ++_run;
    final StagedPiece staged;
    try {
      staged = await _runner.stage(photo.path);
    } catch (_) {
      if (run == _run) {
        state = AddPieceState(
          phase: AddPiecePhase.unreadable,
          category: state.category,
          type: state.type,
        );
      }
      return;
    }
    if (run != _run) {
      await _runner.discard(staged);
      return;
    }
    _staged = staged;
    var duplicate = false;
    if (staged.status == CutoutStatus.ok) {
      try {
        duplicate = await _repository.isDuplicate(staged);
      } catch (_) {
        // Fails open: the save transaction still refuses a duplicate.
      }
      if (run != _run) return;
    }
    state = AddPieceState(
      phase: switch (staged.status) {
        CutoutStatus.ok when duplicate => AddPiecePhase.duplicate,
        CutoutStatus.ok => AddPiecePhase.ready,
        CutoutStatus.unreadable => AddPiecePhase.unreadable,
        _ => AddPiecePhase.failed,
      },
      staged: staged,
      category: state.category,
      type: state.type,
    );
  }

  AddPieceState _withPhase(AddPiecePhase phase) => AddPieceState(
    phase: phase,
    staged: state.staged,
    category: state.category,
    type: state.type,
  );

  void _discardStaged() {
    final staged = _staged;
    _staged = null;
    if (staged != null) unawaited(_runner.discard(staged));
  }
}
