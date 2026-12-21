# Rogue for macOS (rogue-mac)

The **CUI edition of Rogue for macOS** is a terminal launcher for different Rogue versions and derivatives: 5.4, Clone III, DOS Tribute, 5.2, 3.6, and 3.4. It shares player information, game settings, and save/score files with the [Rogue for macOS GUI edition](https://leopard-gecko.github.io/jrogue/).

## Starting the launcher

```sh
rogue-mac           # Open the menu
rogue-mac 54        # Rogue 5.4
rogue-mac clone     # Rogue Clone III
rogue-mac dos       # Rogue DOS Tribute
rogue-mac 52        # Rogue 5.2
rogue-mac 36        # Rogue 3.6
rogue-mac 34        # Rogue 3.4
rogue-mac --help    # Show usage
```

In the main menu, game settings, player settings, guidebook, replay and save-choice screens, enter **the displayed number or letter** and press Return. Hidden-menu version 10 accepts two digits; extra characters are otherwise ignored; Backspace/Delete remove the entry and Ctrl-U clears it. Empty Return on the main menu launches the previously selected version. Version-selection screens accept **displayed numbers 1–10 only**, not names or aliases. The advanced options list retains multi-digit numbers (10 and above); free-text editing for names, fruit and file paths is unchanged.

Cursor keys do not move the menu selection. They are ignored and do not appear as escape sequences in the input.


| Key | Action |
| --- | --- |
| `1`–`6` | Choose among the six standard editions |
| Return alone | Choose the last selected version |
| `P` | Edit player information |
| `G` | Open a guidebook |
| `S` | Change game settings |
| `Q` | Quit |

Hidden option: enter `+` in the main menu to unlock versions 7–10 after password confirmation.

The normal menu uses a dark CRT-style background even with a light Terminal profile. Rogue itself follows each game's display settings, and the launcher restores the Terminal's normal appearance when it exits. To use your Terminal's default text and background colors for the menu, launch with `rogue-mac --mono`.

## Guidebooks

Select `G` on the main menu, then choose `1`–`6` (or `1`–`10` in hidden mode) to open the corresponding guidebook in your browser. Press Return for the last selected version or `B` to return to the main menu. An internet connection is required.

## Saved games and replay

When a saved game exists, you can choose how to start:

| Key | Action |
| --- | --- |
| `R` or Return | Resume a saved game |
| `N` | Start a new adventure |
| `F` | Choose another saved game |
| `B` | Return to version selection |

If no save exists, a new adventure starts.

For Rogue 5.4, press **`r`** at the game’s own final scoreboard to replay. After the game exits, choose **`M` or Return** for the version menu, or `N` to quit the launcher. For other editions, press **`Y` or Return** to play again, `M` for the main menu, or `N` to quit.

## Player information (shared with the [GUI](https://leopard-gecko.github.io/jrogue/))

Select `P` on the main menu.

| Key | Action |
| --- | --- |
| `1` | Change player name |
| `2` | Change favorite fruit |
| `3` | Reset the name to your macOS account name |
| `4` | Reset the fruit to its default |
| `B` | Return to the main menu |

Japanese text and common emoji are supported. Press Return on an empty input to cancel. Commas and newlines cannot be used in names or fruit values.

## Game settings (shared with the [GUI](https://leopard-gecko.github.io/jrogue/))

Select `S` on the main menu. **Modern** and **Classic** apply ready-made settings, while **Custom** lets you change individual options. Available settings vary by Rogue version.

| Version | Main settings |
| --- | --- |
| 5.4 | Color, jump, message length, corner movement |
| Clone III | Color, corner movement, jump |
| DOS Tribute | Color, map characters, key bindings, macro, message length |
| 5.2 | Color, corner movement, message length, unidentified-item confirmation |
| 3.6 | Message length, jump, unidentified-item confirmation |
| 3.4 | Message length, jump, unidentified-item confirmation, terminal color |
| Clone II (wizard mode) | Jump, display language (Japanese/English) |
| Japanese Rogue Clone II 1.3 (wizard mode) | Color, corner movement, jump (Japanese only) |
| Hybrid Edition (wizard mode) | Game modes (5.4/5.2/DOS 1.48), monster rules, color, map characters, macro |
| Rogue 5.3 (hidden mode) | Corner movement, jump, message length, terminal colors |

Use the following keys in Game settings:

| Key | Action |
| --- | --- |
| Number | Change the listed setting |
| `M` | Change mode |
| `L` | Change display language |
| `A` | Open advanced options |
| `V` | Choose which version to configure |
| `B` | Return to the main menu |

Editing an individual setting switches the mode to **Custom**. Changes made in the [GUI](https://leopard-gecko.github.io/jrogue/) are reflected here too.

## Advanced game options

From Game settings, select `A` to access additional options. Select an **option number** to edit it, or `B` to return.

| Version | Main additional options |
| --- | --- |
| 5.4 | Cursor, lit-floor display, combat input, tombstone and score (`score`), inventory style |
| 5.3 | Combat input, lit-floor display, tombstone, inventory style |
| Clone III | Cursor, quit confirmation, skull on death |
| DOS Tribute | Cursor, movement display, inventory menu |
| 5.2 | Cursor, combat input, movement display, step-by-step inventory |
| 3.6 | Combat input, step-by-step inventory |
| 3.4 | Combat input, step-by-step inventory |
| Clone II (wizard mode) | Quit confirmation, skull on death |
| Japanese Rogue Clone II 1.3 (wizard mode) | Tombstone, map colors |
| Hybrid Edition (wizard mode) | Cursor, jump, corner movement |

Most options are switched **On / Off**. You can also change the default save filename here.

Press `R` to **reset all separately saved additional options for that version**. Your player information and regular game settings are not changed.

## Importing the ROGUEOPTS environment variable

`ROGUEOPTS` is an environment variable for choosing Rogue's display and gameplay settings before starting a game. For example, `language=ja` selects Japanese and `color` enables color. Separate multiple options with commas (supported options vary by version).

The CUI launcher **reads `ROGUEOPTS` from your Mac login shell** and applies it when launching a game. Settings explicitly changed in the launcher take priority. When resuming a saved game, the saved game's settings take priority.

If you use macOS's default zsh shell, add this line to `~/.zshrc` to apply the settings when starting Rogue. You can also use `~/.zprofile`.

```sh
export ROGUEOPTS="language=ja,color"
```

Open a new Terminal window, then check the value imported by the launcher:

```sh
rogue-mac --show-rogueopts
```

You can normally change settings with `S` in the launcher menu, so setting `ROGUEOPTS` yourself is optional.

## Shared save directories

Save files are kept under `~/Library/Application Support/Rogue/`.

| Version | Folder | Default save filename |
| --- | --- | --- |
| 5.4 | `5.4/` | `rogue.save` |
| Clone III | `Clone III/` | `rogue-c3.save` |
| DOS Tribute | `DOS 1.48/` | `rogue-dos.save` |
| 5.2 | `5.2/` | `rogue52.save` |
| Rogue 5.3 (hidden mode) | `5.3/` | `rogue53.save` |
| 3.6 | `3.6/` | `rogue36.save` |
| 3.4 | `3.4/` | `rogue34.save` |
| Clone II (wizard mode) | `Clone II/` | `rogue-c2.save` |
| Japanese Rogue Clone II 1.3 (wizard mode) | `クローン２/` | `roguec2j.save` |
| Hybrid Edition (wizard mode) | `Hybrid/` | `roguehe.save` |

New Rogue 5.4 JEC save and score files are incompatible with 5.4.5 JEC. On the first 5.4 launch the updated launcher preserves the old `5.4/` folder as `5.4.5/`, then creates a fresh `5.4/`. If both already exist it stops rather than overwrite data. The GUI wizard build uses `rogue-wizard.save` while both builds share `rogue.scr` scores.

Use `F` when resuming to choose a different saved game. To change the default save filename, use **Advanced game options**.

The [GUI version](https://leopard-gecko.github.io/jrogue/) and CUI version share save files, so you can save a game in one and resume it in the other.

### Terminal colors for Rogue 3.4, 3.6 and 5.3

In **Game settings (S)** for Rogue 3.4, 3.6 or 5.3, **Terminal color** offers Terminal setting, White monochrome, Green monochrome, and Amber monochrome. These colors recreate the look of vintage monochrome terminals, inspired by **white P4 phosphor**, **green P31 phosphor**, and **P134 phosphor**, respectively.

The setting is shared between the GUI and CUI launchers and saved separately for 3.4 and 3.6. On macOS Terminal.app, the colors are applied temporarily and restored after the post-game Return prompt. No new Terminal profile is created.

### Clone III legacy data

The standard files are `rogue-c3.save` and `rogue-c3.scores`. On first launch, legacy `rogue-clone.save` / `rogue-clone.scores` files are copied without deleting the originals. Existing conflicting files are never overwritten.

CRT-like green and amber settings apply to the **game screen**, not the launcher menu. When running the standalone script from the ZIP, keep `rogue-crt-tab.applescript` next to `rogue-mac`. Terminal.app automation permission may be required; failures are displayed before launching the game.

The post-game replay heading starts on row 1, with one blank row between the title and choices and another before the selection prompt.

Terminal tab CRT colors are restored using a verified snapshot. If restoration fails after retry, the launcher attempts recovery to the current Terminal profile colors; custom per-tab overrides may not survive emergency recovery.
