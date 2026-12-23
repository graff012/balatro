# Balatro (Lua / LÖVE2D Edition)

A faithful, Balatro-inspired roguelike poker deckbuilder built in **Lua / LÖVE2D (11.5 / LuaJIT 2.1)** with a pure, decoupled simulation engine, custom GLSL shaders, spring-damped card choreography, and procedural synthesized audio.

## Features

- **61 Iconic Jokers** (Common, Uncommon, Rare, Legendary) including Blueprint, Brainstorm, Baron, Triboulet, Hanging Chad, Sock and Buskin, Mime, Cavendish, Gros Michel, DNA, Constellation, Hologram, Card Sharp, and more.
- **16 Boss Blinds** (14 regular + 2 Ante 8 finishers: *Violet Vessel* and *Crimson Heart*).
- **7 Starter Decks**: Red, Blue, Yellow, Green, Checkered, Abandoned, and Plasma.
- **21 Tarot Cards**, **12 Planet Cards** (including secret Planet X, Ceres, and Eris), and **7 Spectral Cards**.
- **10 Vouchers**, **9 Skip Tags**, and **8 Booster Pack templates** (Arcana, Celestial, Buffoon, Standard, Spectral).
- **Seeded Runs & Endless Mode**: Custom or random seeds, deterministic Mulberry32 PRNG, auto-save/resume (`save_run.lua`), and post-Ante-8 Endless Mode.
- **Mythic Trials Interactive Learning Path & Guide**: Click **LEARN** on the Main Menu to be guided through 5 interactive trials by 5 animated mythic creature mentors (*Jimbo the Trickster Imp*, *Sora the Kitsune*, *Bramble the Hoard Wyrm*, *Vesper the Astral Owl*, and *Kronos the Sphinx*), plus a visual **Mythic Guide** tab inside Run Info (`Tab`) with mini-card poker hand examples.
- **Juicy Visuals & Audio**:
  - Dynamic swirling GLSL background shader that shifts palettes by phase (Menu, Blind, Boss, Shop, Booster Pack, Victory, Game Over).
  - Foil, Holographic, and Polychrome edition sheen shaders.
  - Pixelated retro flame shader igniting behind Chips × Mult when beating the blind.
  - Toggleable CRT curvature, chromatic fringe, scanlines, and vignette post-processing pass.
  - Spring-damped card motion, drag-to-reorder for Hand and Jokers, escalating scoring pitch & popups, screen shake, and confetti/sparks.
  - Procedural Web-style Rhodes jazz/lo-fi ambient loop and crisp synthesized sound effects.

## Running the Game

1. Install **LÖVE 11.5+** (`love`):
   - Arch Linux: `sudo pacman -S love`
   - Ubuntu / Debian: `sudo apt install love`
   - macOS: `brew install --cask love`
   - Windows: Download from [love2d.org](https://love2d.org/)
2. Launch from the repository root:

```bash
love .
```

## Controls

| Input | Action |
| --- | --- |
| **Left Click** | Select cards, click buttons, open Sell/Use bar on Jokers & Consumables |
| **Drag** | Reorder cards in Hand or Jokers in the Joker tray |
| **Right Click** | Deselect all cards in hand / dismiss Sell/Use bar |
| **`Space` / `Enter`** | Play Hand / Cash Out / Next Round / Fast-forward scoring |
| **`D`** | Discard selected cards |
| **`R`** | Sort hand by Rank (or Reroll in Shop) |
| **`S`** | Sort hand by Suit |
| **`1`–`9`** | Toggle selection for card 1–9 in hand |
| **`Tab`** | Toggle Run Info modal |
| **`Escape`** | Close modal or open Options |
| **`F1`** | Cycle game speed (`1x` / `2x` / `4x`) |
| **`F2`** | Toggle CRT shader |

## Project Structure

- `main.lua` — LÖVE2D entry point, 1280×720 virtual scaling, CRT canvas pass, callbacks.
- `conf.lua` — Window & LÖVE configuration.
- `src/engine/` — Pure LuaJIT simulation engine (no LÖVE dependency):
  - `rng.lua`, `constants.lua`, `poker.lua`, `data.lua`, `jokers.lua`, `scoring.lua`, `state.lua`, `save.lua`
- `src/game/` — Integration layer:
  - `controller.lua` — Input, drag-to-reorder, scoring choreography queue, audio & saves
  - `renderer.lua` — Full 1280×720 UI layout, menus, trays, shop, packs, and modals
- `src/gfx/` — Shaders, procedural card/joker/voucher/pack renderer, tweens/juice, UI widgets.
- `src/audio/` — Procedural audio synthesizer (`synth.lua`).
- `tests/` — Pure LuaJIT engine test suite (`run_tests.lua`) and headless LÖVE2D UI/audio/graphics smoke suite (`test_love_smoke.lua`).

## Verification

Run the automated test suites with LuaJIT:

```bash
luajit tests/run_tests.lua
luajit tests/test_love_smoke.lua
```
