/// Outcome of a cutout run. Every value except [ok] means "retake".
enum CutoutStatus {
  ok,
  unreadable,
  tooSmall,
  clutteredBackground,

  /// Several separate pieces on a plain floor.
  tooManyPieces,
  lowContrast,
  noItem,
  fillsFrame,
  cutOff,
}
