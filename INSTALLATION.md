# Installation

- Firefox: follow [`firefox/README.md`](firefox/README.md).
- Codex CLI: copy `amber-black.tmTheme` to `$CODEX_HOME/themes/`, then set
  `theme = "amber-black"` under `[tui]` in `$CODEX_HOME/config.toml`.
- Stylus themes: create a new Stylus userstyle and import the corresponding
  `.styl` source.
- MiniMax Code 0.5.2 or later: copy `mcode/amber-black.json` to `tui/themes/`
  under `$MINIMAX_DATA_DIR` (default `~/.minimax/tui/themes/`). In MCode, run
  `/theme`, select Amber Black, choose Dark (pinned), and press Enter. Pinning
  Dark prevents the missing light variant from using the default light palette.
  The selection is saved in `tui/tui-settings.json`, and later theme-file edits
  hot-reload. MCode inherits the main background from the terminal; set it to
  `#000000` for Amber Black. Exact hex colors need truecolor; ANSI16 uses the
  terminal's semantic palette mappings. Selection remains foreground-based
  because MCode has no selected-row background/ink pair. `/context` also reuses
  theme roles, so some categories have the same color with this theme.
- micro: copy `amber-black.micro` into the micro colorschemes directory and
  select `amber-black` as the colorscheme.
- Glow: run `glow -s glow/amber-black.json`, or copy the file to
  `~/.config/glow/styles/` (`%LOCALAPPDATA%\glow\styles\` on Windows) and set
  `style: "<path to amber-black.json>"` in `glow.yml`.
- Pi: copy `pi/amber-black.json` to `~/.pi/agent/themes/amber-black.json`
  (or `$PI_CODING_AGENT_DIR/themes/amber-black.json` when that variable is set).
  If Pi is running, run `/reload`, then select `amber-black` under `/settings` →
  Theme. To preview without changing settings, run
  `pi --theme ./pi/amber-black.json --use-theme amber-black`.
- Typora: copy `typora/amber-black.css` into the themes directory
  (`%APPDATA%\Typora\themes\` on Windows, `~/.config/Typora/themes/` on Linux,
  `~/Library/Application Support/abnerworks.Typora/themes/` on macOS), restart
  Typora, then select `Amber Black` under Themes. The block caret needs Typora
  1.14 or later, which ships a Chromium with `caret-shape` support.
- Other JSON themes: import or copy the file using the target application's
  custom-theme mechanism.
