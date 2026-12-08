/// Outcome of a cutout run. Every value except [ok] means "retake".
enum CutoutStatus {
  ok,
  unreadable,
  tooSmall,
  clutteredBackground,
  lowContrast,
  noItem,
  fillsFrame,
  cutOff,
}
