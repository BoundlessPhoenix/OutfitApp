# outfit_engine

A pure Dart, rules-based engine that turns a wardrobe and an occasion into
ranked outfit suggestions.

- **Pure:** no Flutter, no I/O, no network, no clock, and no randomness.
  Anything time-dependent (such as the season) is passed in by the caller.
- **Deterministic:** the same items, occasion, and rules always give the same
  outfits in the same order. Every sort uses an explicit comparator with a
  full tie-break chain ending in a unique id, and strings are compared by
  code unit (`compareTo`), never by locale.
- **Rules are data:** style rules live in `lib/src/rules/`, versioned by
  `rulesVersion`. Any rule change bumps the version and updates the snapshot
  tests on purpose.

Run the tests with `dart test` from this directory.
