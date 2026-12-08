/// What kind of piece an item is; declaration order is body (display) order.
enum ClothingCategory {
  outerwear,
  top,

  /// Any one-piece; stands in for a top plus a bottom.
  dress,
  bottom,
  shoes,
  accessory,
}
