# RetroRPN

RetroRPN is a reverse Polish notation calculator, made by Ashley Feniello. It is a four-level stack, scientific and financial functions, and macros A–Z, in the spirit of the classic Hewlett-Packard machines.

The Apple Watch and iPhone apps are in [apple](apple). The **RetroRPN** scheme builds the iPhone companion with the Watch app embedded. The companion bundles the simulator, practice problems, and manual from [docs](docs), so updates to those files carry through to the next iPhone build. The original Android Wear app is in [wear](wear). The same calculator runs in the browser from [docs/index.html](docs/index.html). GitHub Pages, set to the docs folder on this branch, serves that file as the site. See the [manual](docs/manual.html) and [what’s new in 2.0](docs/whats-new.html).

Questions and bugs go to [GitHub issues](https://github.com/ashleyf/retrocalc-wear/issues) or retrorpn@briefrobotics.com. The [support page](apple/support.md) and the [privacy policy](apple/privacy-policy.md) are there too.

### Fixed decimal places

In Advanced mode, press **F**, then **H (FIX)**, then a digit to set the number of decimal places. On Apple Watch and the web simulator, **0–7** set the precision and **8**, **9**, or **.** restore automatic formatting. FIX changes the readout while retaining full precision in the stack. When the requested decimal places do not fit, FIX rounds to the most places the display can show. Values too large for fixed notation use scientific notation.

### Numbered storage

Press **G**, hold **ST (+)**, then press **0–9** to store X. Press **F**, hold **RC (+)**, then press **0–9** to recall that register. The gray dot marks the hold shortcut. These operations can be recorded in macros. The expanded display’s **ST\*** tab, and the web simulator’s side panel, show the ten registers.

### Keypad pages

The calculator opens on Classic, with Conversions to its left and Advanced and Financial to its right. Swipe across the entire keypad to move between them. The page dots are red in LED mode and white in LCD mode. You can also tap a dot to switch pages.

Normal keys register on release so a swipe can start on any key without entering it. Enter and numbered storage retain their hold shortcuts. An earlier prototype moved only the 4×4 grid while keeping the shift and Enter column stationary.


### Editable keypad layouts

The Watch app and browser use the factory assignments and categorized function catalog in [docs/keypad-layouts.js](docs/keypad-layouts.js). Each platform persists an ordered page list and independent G/F/H visibility, plus operation overrides keyed by stable page ID and physical key. Blank pages start with the same arithmetic grid, G and F, and no shift assignments. Restore operates on the current key or page. Keep operation codes stable. Old recordings use the original key codes, and editable functions and macro calls use explicit engine operation codes.

- An unshifted hold edits a key. F and G are fixed controls. On H, edit the G → H assignment. ENTER starts EEX on release after about half a second, or opens the editor if held for about a second and a half.
- G is left, F is right, and Advanced adds H, FH, and GH above the key. Use H → G for GH, since G → H is the H key’s shifted assignment. Clear any slot with **None**. H and its chord slots can exchange functions.
- A macro letter A–Z claims G and F together and can coexist with Advanced upper functions. Programs are global by letter, so their keys can move between pages. Primary keystrokes remain fixed.
- The Conversions keypad’s existing pair editor opens from **Edit conversion pair**. Individual conversion operations and references to saved conversion pairs are available in the catalog. A reference follows edits to its pair. A macro records the resolved conversion recipe.
- **Restore…** is the last item in the editor. It can restore the current key, the current keypad, or every keypad. Restoring every keypad returns the four factory pages and removes custom keypads. The stack, registers, macros, and settings stay. A completed choice saves immediately. Back moves up one menu, and Close leaves the editor.

### Sync regression tests

See the [Watch Sync architecture](apple/sync-architecture.md) for the protocol, conflict and wake behavior, and device debugging checks.

Run these commands from the repository root.

```sh
swift test --package-path apple/Engine
node --test tests/*.test.cjs
node --test tests/live-sync.browser.cjs
```

The browser suite uses Chrome or Chromium and injects a simulated Watch bridge before the companion calculator starts. Set `CHROME_BIN` to use a different Chrome or Chromium executable. The Swift tests cover setup reconciliation, message ordering, and remote input with the native register view open. The browser tests control when Watch frames and acknowledgements arrive, including delayed replies, rejected input, session resets, local register views, modifiers, history, and macro recording.

On a paired iPhone and Watch, also check opening registers on either device while typing on the other, waking and relaunching either app, losing the connection with input in flight, disabling and re-enabling sync, and changing the same setting or different settings on the two devices while disconnected. These checks exercise WatchConnectivity and device lifecycle behavior that the simulated bridge cannot reproduce.
