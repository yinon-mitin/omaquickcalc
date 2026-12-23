# Changelog

## Unreleased

- Israeli shekel and Russian ruble support, an Israel VAT profile, and daily
  currency rates from ExchangeRate-API with attribution. Israel (`IL`, `ILS`)
  is the default tax location and target currency.
- Card opacity now moves in 5% steps.
- Fixed: after changing a preference, the selection jumped to the row under a
  resting mouse pointer. Rows now follow the pointer only when it moves.
- Fixed: the launch choice and persistent history were never read after a shell
  start, so setup reappeared and history was not saved.
- Fixed: session history was cleared by any other preference change.
- Fixed: BTC and ETH conversions failed once daily rates were cached, and `$`
  input lost its target currency code.
- Preferences show every row without scrolling, keep a hand-set currency in the
  cycle, offer RUB, and say when the custom tax rate applies.

## 0.6.3 — 2026-10-14

- Guard both editable inputs against Qt's automatic clipboard payload reads,
  preserving responsive typing when clipboard owners are slow or oversized.
- Read explicit keyboard and middle-click paste in a separate bounded helper;
  reject oversized, timed-out, invalid, or stale transfers before insertion.
- Keep selection replacement paste in one undo/redo transaction, with up to
  32 input-history snapshots and native typing, selection, and IME support.
- Add native clipboard/IME checks and an isolated Wayland integration harness.

## 0.6.2 — 2026-10-14

- Restore the active Omarchy palette on Qt 6.12 by qualifying the shell Color
  singleton as `Commons.Color`, fixing black overlays and invisible text.
- Isolate exchange-rate fixture tests from newer system caches.

## 0.6.1 — 2026-09-22

- Harden Transform in Place by rendering captured selections as plain text,
  bounding clipboard-owner output, and targeting replacement paste events to
  the verified originating window.
- Bound calculator input, qalc memory and captured output, derived numeric
  formats, and the final JSON response so oversized calculations fail safely.
- Bound user-writable configuration, history, launch-state, and launcher reads
  before they reach QML, and render every overlay label as literal plain text.
- Render the selectable detail pane as plain text, and bound Qalculate rate
  metadata plus shortcut setup files, child output, errors, and JSON responses.
- Restore Python helper discovery on current Omarchy development builds without
  relying on private manifest source-directory metadata.

## 0.6.0 — 2026-08-22

- Show compact example calculations in the reserved result row after three
  idle seconds, then hand the same space to the first successful calculation.
- Add local, province-aware Canadian tax reports with add-tax, reverse-all-tax,
  and GST-only reverse calculations.
- Treat trailing `tax` as a modifier over the complete preceding expression, so
  `900 + 100 tax` produces the same report as `1000 tax`.
- Infer a default tax jurisdiction from the system locale and timezone, allow a
  saved Tax location preference, and support inline overrides such as
  `1000 tax in Ontario`.
- Add sourced standard VAT/GST profiles for major national schemes, structured
  report copy actions, and explicit standard-taxable-purchase assumptions.
- Support saved and inline custom combined rates for address-dependent schemes.

## 0.5.0 — 2026-08-21

- Add a discoverable Super + Space launcher entry that does not depend on
  lifecycle hooks.
- Add consent-based first-run shortcut setup with Omacalc replacement,
  conflict-aware alternatives, and a skip option.
- Validate Hyprland changes and roll back rejected bindings.
- Preserve symlinked dotfile-managed Hyprland bindings and reject dangling
  binding symlinks.
- Add safe launcher upgrades and managed integration removal.
- Prevent the managed launcher from being recreated while the plugin unloads
  during removal.
- Replace the competing inline first-run dependency prompt with a dedicated,
  consent-based calculator-engine step that continues automatically.
- Rewrite shortcut onboarding in plain language without exposing binding-file
  implementation details.
- Return to onboarding automatically after the visible dependency terminal
  closes instead of losing the setup flow when focus moves to the terminal.
- Hide onboarding and focus Omarchy's standard centered floating terminal
  during dependency installation instead of tiling it behind the calculator.
- Adopt the permanent marketplace ID
  `io.github.camerontucker.omaquickcalc`.
- Expand natural-language calculations, history, actions, formats, transparency,
  dependency recovery, and copy-result behavior.
- Promote valid answers to an expanding, left-aligned result row with stronger
  typography, full-width conversion space, metadata, and a visible copy hint.
- Reserve that result row from the first keystroke and debounce live evaluation
  for 200ms so the palette stays still while someone types.
- Show the shortcut palette immediately, then complete numeric selection capture
  silently and asynchronously instead of delaying or labelling a normal
  no-selection launch.
- Treat bare `rem`, `px`, `cm`, and `in` as practical design and length shorthands,
  while silently waiting on partial unit fragments that Qalculate maps to constants.
- Keep arbitrary word-only input in that same quiet pending state so partial
  names such as `quatt` cannot leak Qalculate's unrelated scientific symbols.
- Round displayed and normally copied currency answers to two decimal places
  while retaining full precision for swap and unformatted actions.
- Preserve `$` in symbol-led transforms between dollar currencies and prefix
  the target code, for example `$100 in CAD` → `CAD $142.20`.
- Evaluate complete arithmetic before a trailing currency format, so
  `500 * 0.5 in USD` produces `$250.00` instead of converting only `500`.
- Convert shorthand times such as `1pm pacific`, `1pm vancouver`, and `1pm pdt`
  to the current local timezone, using compact `4:00 PM CDT` output and showing
  a separated date only when the day changes.
- Add Transform in Place: explicitly capture a selected numeric value from the
  approved shortcut, transform it in the palette, and use Enter to replace it
  only in the originating window without persisting the selection.
- Keep incomplete and out-of-range live expressions from crashing the bundled
  evaluator while the user types.
- Add automated release-contract, lifecycle, evaluator, shell, Python, and QML
  checks for every push and pull request.
- Add instant `Ctrl+?` shortcut help and `Ctrl+,` preferences for opacity,
  history mode, 12/24-hour time, and default currencies without leaving the palette.
- Open calculation history from the input with either Up or Down, then use the
  same arrows to navigate its entries.
- Adapt text contrast to the active theme, wallpaper, card position, and chosen
  opacity so transparent cards stay readable as the desktop changes.
- Add QML model tests, a representative-input latency budget, and stricter
  storefront asset contracts to the release gate.
- Replace the marketplace preview with the normal calculator experience and
  remove the obsolete demo video.
- Add a tiny set of name-based Easter eggs with copyable results, a subtle
  keyboard-help clue, distinct theme-aware micro-interactions, and static
  reduced-motion variants.
