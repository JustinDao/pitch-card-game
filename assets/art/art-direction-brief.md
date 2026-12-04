# Art direction brief

## Game frame

- Player fantasy: Street-pit martial fighters, magitech engineers, shadow assassins, and chem-alchemists clashing in high-stakes underground 1v1 duels.
- Core verbs: Play (Strike / Technique), Guard, Channel, Overclock, Chamber.
- Engine and renderer: Godot 4.3 (`Forward Plus`), 2D `Control` / `CanvasItem` pipeline.
- Target platforms: Desktop first (macOS / Windows).
- Camera/view/facing: Front-facing 1v1 tabletop HUD; Hero portraits use dynamic three-quarter bust framing facing inward toward the arena.
- Native viewport and common display scale: `1920x1080` baseline (`canvas_items` / `expand`).
- Typical asset size on screen: Hero portraits at `96x96`–`128x128` on HUD bars and `136x136` on Hero Select cards; vector card emblems at `168x68` inside `CardWidget`.

## Visual system

- Shape language: Faceted angular brushwork, bold graphic planes, industrial brass fittings paired with glowing magitech conduits.
- Silhouette priorities: Unmistakable head/shoulder silhouette + signature weapon/gear read at `96x96` thumbnail scale.
- Value structure: Deep low-key charcoal-navy backdrop (`#0b0f19`–`#151c2c`, 15–25% value) pushing a high-contrast lit face and glowing Syndicate accent rim (`75–95%` value).
- Palette roles and exact swatches:
  - Backdrop darks: `#0b0f19`, `#131926`, `#1b2438`
  - Industrial brass neutral: `#b68f40`, `#f5b700`
  - Hex (Art-Deco Celestial Magitech): `#38bdf8` sky-blue, ivory porcelain, polished gold filigree, sapphire crystals, radiant observatory light shafts (no dark workshop smog or brass gauntlets).
  - Brawl (Gritty Comic-Ink Pit-Fighter): `#f97316` furnace-orange arena spotlight, stark black comic-ink brushwork, kinetic speed-lines, cloth-taped knuckles, chains, and concrete dust.
  - Shadow (Graphic Noir Ink-Wash): `#a855f7` neon-violet rim-light, stark sumi-e ink silhouettes, moonlit rain-slicked rooftops, razor-thin silver monowire, heavy negative space.
  - Chem (Bioluminescent Alchemy Grunge): `#22c55e` toxic emerald & chartreuse splatters, bioluminescent magenta-green vapor, shattering glass ampoules, damp mossy stone caustics.
  - Common (Mercenary Field-Scrap): Warm sepia, sunlit dusty bazaar ochre, weathered wood, stitched canvas leather, matte galvanized steel.
- Materials and surface cues: Hand-painted gouache/oil planes on matte metal, worn leather wraps, etched brass, and luminous glass/plasma cores.
- Edge/line treatment: Subtle dark ink contour lines (`1.5–2px` visual weight) separating character planes from the atmospheric dark background.
- Lighting direction and contrast: Dramatic dual-source lighting — warm industrial key light from upper-left + saturated Syndicate rim/under-glow from lower-right.
- Detail density and focal hierarchy: 70% detail concentrated on eyes, expression, and glowing signature gear; background kept atmospheric and uncluttered.
- Motion character: Snappy, weighty martial impacts (`TRANS_BACK` pops, decaying trauma shake, holographic Overclock foil sweep).
- Explicit exclusions: No text, watermarks, UI borders, card frames, modern firearms, photorealism, anime chibi proportions, or flat white backgrounds.

## Technical contract

- Asset dimensions/aspect: `512x512` (`1:1` square) normalized PNGs for Hero portraits; `512x288` (`16:9` widescreen) normalized PNGs for unique Card & Signature illustrations (`assets/art/cards/<card_id>.png`, `assets/art/signatures/<sig_id>.png`, with `CardEmblem` vector fallback while batch generation is staged); crisp vector Syndicate Style & Card Type glyphs (`src/ui/duel_icon.gd`).
- Alpha/background: Full-bleed square portrait (`alpha: false`, dark atmospheric `#0e1320` vignette backdrop framed cleanly inside rounded Godot `PanelContainer` clip boxes).
- Grid/tile/frame size: Single static portrait per Hero (`frames: 1`), animated via shader flash and `Control` tweens.
- Anchor/pivot/baseline: Centered (`0.5, 0.5`), eyes positioned in upper-middle third (`38%–45%` from top).
- Filtering/mipmaps/compression: Linear filtering with mipmaps enabled (`Lossless` / `VRAM Uncompressed` at `512x512` = ~1 MB per Hero).
- Color space: sRGB.
- Texture/poly/material budgets: 4 × `512x512` PNGs (< 4 MB total VRAM) + 2 lightweight `canvas_item` shaders.
- Naming and folders: `assets/art/heroes/<hero_id>.png`, `assets/shaders/<effect>.gdshader`, `src/ui/card_emblem.gd`.

## Visual target

- Approved seed/reference paths: `assets/art/heroes/sera.png` (style anchor for `kade.png`, `lyra.png`, `vane.png`).
- Required do/don't examples: Keep consistent three-quarter bust crop, painted planar brushwork, and `#0e1320` dark atmospheric backdrop across all 4 portraits; avoid baked borders or text.
- Native-scale gameplay capture: Verified via Godot `--write-movie` on Hero Select and Duel Board.
- Approval owner/date: Prototype hybrid pass · 2026-12-03.
