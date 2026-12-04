# RF Catacombs TileMap & Room-Building Guide

Reference guide for building rooms, corridors, and procedural dungeons in **Specimen Zero** using `RF_Catacombs_v1.0` (`res://resources/catacombs_tileset.tres`).

---

## 1. Architecture & Layer Stack

All catacomb scenes (`res://scenes/test_catacombs_scene.tscn` and `res://scenes/main.tscn`) use a **16×16 pixel grid** (`40×30` tiles = `640×480` native viewport) split across **4 stacked `TileMapLayer` nodes** plus **1 animated prop node**:

| Order | Node Name | `z_index` | Purpose |
| :--- | :--- | :---: | :--- |
| 1 | `FloorLayer` | `0` | Opaque stone floors (slate-blue, purple stone, transition pavers) |
| 2 | `DecalLayer` | `1` | Floor grime patches, floor grates, rubble, procedural stairs |
| 3 | `WallLayer` | `2` | Room rims/borders, 3–4 tile tall crypt facades, archways, pillars, stairs |
| 4 | `DecorLayer` | `3` | Coffins/sarcophagi, crates, wooden posts, hanging sconces, chains, pots, unlit candles |
| 5 | `AnimatedProps` / `Props` | `4` | `AnimatedSprite2D` nodes (`centered = false`) for lit torches, lit candles, and traps |

**Why 4 `TileMapLayer`s?** Placing grates on `DecalLayer` and coffins/pots/sconces on `DecorLayer` keeps `FloorLayer` intact underneath transparent pixels so tiles never leave black holes.

---

## 2. TileSet Setup (`res://resources/catacombs_tileset.tres`)

Built by [build_catacombs_assets.gd](file:///D:/Specimen%20Zero/tools/build_catacombs_assets.gd):

- **Tile Size:** `16×16` (`default_texture_filter = Nearest` in `project.godot`)
- **Atlas Sources:**
  - **Source `0`:** `res://assets/tilesets/catacombs/mainlevbuild.png` (`64×40` tiles)
  - **Source `1`:** `res://assets/tilesets/catacombs/decorative.png` (`16×16` tiles)
- **Physics Layer `0`:** Collision Layer `1`, Mask `1` — full `16×16` polygon on solid walls and blocking props.
- **Occlusion Layer `0`:** Light Mask `1` — full `16×16` light occluder on sight-blocking walls.
- **Custom Data Layers (used by roguelike movement & FOV in `roguelike_game.gd`):**
  - `blocks_movement` (`bool`): `true` for walls, pillars, coffins, crates, and wooden post bases (`ay == 3`). `false` for floors, grates, stairs, archway passages (including overhead lintel tiles), sconces, pots, and candles.
  - `blocks_sight` (`bool`): `true` for full-height walls and pillars; `false` for floors, grates, low coffins, crates, and archways.
  - `tile_kind` (`String`): `"floor"`, `"wall"`, `"arch"`, `"grate"`, `"stairs_down"`, or `"prop"`.
- **Terrain Set `0` (`Match Corners and Sides`):**
  - `0`: `Slate Floor`
  - `1`: `Purple Floor`
  - `2`: `Crypt Wall`

---

## 3. Verified Tile Stamp Catalog (Atlas Coordinates)

Coordinates below are `(ax, ay)` tile indices (`x0..x1, y0..y1` inclusive ranges).

### A. Floors & Floor Overlays (`Source 0`)

| Piece | Layer | Size | Atlas Coords `(ax, ay)` | Notes |
| :--- | :--- | :---: | :--- | :--- |
| Slate floor (standard) | `FloorLayer` | `2×2` | `(52..53, 20..21)` | Tile with `x % 2, y % 2` |
| Slate floor (variation) | `FloorLayer` | `2×3` | `(52..53, 13..15)` | Mix sparingly (`~1 in 11` cells) to break repetition |
| Slate grime / dark puddle | `DecalLayer` | `4×4` | `(52..55, 26..29)` | Transparent organic floor darkening |
| Purple bumpy stone floor | `FloorLayer` | `4×4` | `(46..49, 26..29)` | Main right-wing / deep-crypt floor (`x % 4, y % 4`) |
| Purple square pavers | `FloorLayer` | `2×3` | `(46..47, 13..15)` | Use in staggered clusters where Slate meets Purple |
| Greenish moss floor | `FloorLayer` | `2×3` / `4×4` | `(58..59, 13..15)` / `(58..61, 26..29)` | Optional mossy wing variant |

### B. Grates (`Source 0` -> `DecalLayer`)

| Piece | Size | Atlas Coords `(ax, ay)` | Notes |
| :--- | :---: | :--- | :--- |
| Large grate (full) | `6×6` | `(30..35, 12..17)` | Use bottom 4 rows `(30..35, 14..17)` when clipped against top edge |
| Small grate (dry) | `2×2` | `(31..32, 18..19)` | Great in pairs or `2×2` clusters around a pillar |
| Small grate (mossy) | `2×2` | `(31..32, 21..22)` | Mossy variant |
| Narrow vertical grate | `1×2` | `(34, 18..19)` | Repeat 2–3 horizontally for trench drains (`(34, 21..22)` mossy) |

### C. Walls, Borders, Arches & Stairs (`Source 0` -> `WallLayer`)

> **Critical Layout Rule:** South-facing crypt walls are **3–4 tiles tall** (top rim -> wall face / bone shelves -> floor base shadow on `ay = 11`). Always leave **at least 4 empty tiles vertically** between rooms if you want a full crypt north facade without overlapping the room above.

| Piece | Size | Atlas Coords `(ax, ay)` | Notes |
| :--- | :---: | :--- | :--- |
| Horizontal rim (top/bottom edge) | `1×1` | `(41, 1)` and `(43, 1)` | Alternate `x % 2` along horizontal room edges |
| Left/inner vertical border | `1×1` | `(15, 3..6)` / `(19, 3..5)` | Runs along left sides of rooms/voids |
| Right vertical border | `1×1` | `(2, 4..6)` / `(23, 3..5)` | Runs along right sides of rooms/voids |
| Wall corners & caps | `1×1` | `(4, 3)`, `(5, 1)`, `(11, 1)`, `(14, 1)`, `(15, 3)`, `(15, 6)` | Joins horizontal rims with vertical borders |
| Red-brick bone-niche crypt | `6×4` | `(4..9, 13..16)` or `(10..15, 13..16)` | Use in **Slate** rooms; inner 4-tile shelf is `(5..8, 13..16)` |
| Dark-stone bone-niche crypt | `6×4` | `(4..9, 26..29)` | Use in **Purple** rooms; includes cobwebs on corners |
| Narrow dark-window pillar | `1×5` | `(25, 7..11)` | Alternating colonnade pillar; `ay = 11` is floor shadow |
| Brick wall spacer (between pillars) | `1×5` | `y=15:(8,7)` `y=16..18:(17,13..15)` `y=19:(8,11)` | Pairs cleanly beside `(25, 7..11)` |
| Divider column | `1×5` | `(9, 8..11)` or `(10, 8..11)` | Frames recessed alcoves and sconces |
| Barred/chained wall center | `1×5` | `(27, 7..11)` | Center column inside a recessed brick bay |
| Corridor archway | `5×3` | `(19..23, 1..3)` | Outer cols `19, 23` are solid; inner `20..22` is walkable (`"arch"`) |
| Narrow stairwell down | `3×3` | `(46..48, 3..5)` or `(50..52, 3..5)` | Walkable (`tile_kind = "stairs_down"`) |
| Front arched staircase | `4×6` | `(55..58, 1..6)` | Grand front-facing stairs |

### D. Decorative Props (`Source 1` -> `DecorLayer`)

| Piece | Size | Atlas Coords `(ax, ay)` | Blocks Move? | Notes |
| :--- | :---: | :--- | :---: | :--- |
| Horizontal coffin (intact) | `3×2` | `(0..2, 6..7)` | Yes | Use top row `(0..2, 6)` alone for a 1-tile lid tucked against a niche |
| Horizontal coffin (broken) | `3×2` | `(0..2, 4..5)` | Yes | Stack directly below intact lids for tiered tombs |
| Vertical coffin (intact) | `2×3` | `(5..6, 4..6)` | Yes | Place in pairs or along purple crypt corridors |
| Vertical coffin (broken) | `2×3` | `(3..4, 4..6)` | Yes | Shattered skull sarcophagus |
| Wooden post (ring) | `1×3` | `(0, 1..3)` | Base (`ay=3`) | Place in room centers or grate clusters |
| Wooden post (chained) | `1×3` | `(3, 1..3)` | Base (`ay=3`) | Classic dungeon centerpiece |
| Hanging blue sconce | `1×2` | `(6, 1..2)` | No | Place on `(9, 8..11)` / `(10, 8..11)` pillars flanking arches |
| Wall chains | `1×2` | `(7, 1..2)` | No | Hang inside brick bays (`y = 18..19` on wall face) |
| Small wooden crate | `1×2` | `(8, 4..5)` | Yes | Place against side walls or room corners |
| Broken purple pot | `1×1` | `(10, 9)` | No | Scatter near walls, corners, and archways |
| Unlit white candles | `1×1` | `(10, 1)` | No | Place near stairs, wall bases, and pillar corners |

### E. Animated Props (`AnimatedProps` -> `AnimatedSprite2D`, `centered = false`)

| Resource | Sprite Size | Placement Rule |
| :--- | :---: | :--- |
| `res://resources/anim_torch.tres` | `16×16` | Place directly on wall faces or alcove ledges at `(tx * 16, ty * 16)` (or `ty * 16 - 4` on shelves) |
| `res://resources/anim_candle_a.tres` | `7×14..16` | Single lit candle; offset `+4` px horizontally (`cx * 16 + 4, cy * 16`) to center on a tile |
| `res://resources/anim_candle_b.tres` | `13×14..16` | Double lit candles |
| `res://resources/anim_spike.tres` | `13×12..14` | Non-looping floor spike trap (`frame = 0` armed, `.play("default")` when triggered) |

---

## 4. Recipe: Designing Rooms Like the Reference Scene

When creating new rooms (either by hand in Godot or in procedural generators):

1. **Pick a wing theme & blend transitions:**
   - Use **Slate Floor** `(52..53, 20..21)` + red-brick niches `(4..9, 13..16)` in upper/west wings, and **Purple Floor** `(46..49, 26..29)` + dark-stone niches `(4..9, 26..29)` in east/deep wings.
   - Where two floor types meet, paint a staggered irregular patch of **Purple Pavers** `(46..47, 13..15)` instead of a straight seam.
2. **Build rhythm into North Walls (never flat 1-tile walls):**
   - Alternate `(25, 7..11)` narrow arch pillars with brick spacers, bone niches, or recessed bays framed by `(5, 1)` / `(14, 1)` and `(41/43, 1)` overhead rims.
   - Place `(41, 1)` / `(43, 1)` rims on **every** outer void boundary so rooms never fade abruptly into black.
3. **Frame every corridor entrance:**
   - Stamp the `5×3` archway `(19..23, 1..3)` over `3`-tile-wide vertical corridors, flanked on both sides by `(6, 1..2)` hanging blue sconces.
4. **Anchor floors with focal clusters:**
   - Surrounded wooden posts: put a `(3, 1..3)` chained post in the middle of four `2×2` grates `(31..32, 18..19)`.
   - Scatter grime decals `(52..55, 26..29)` under archways and large grates.
   - Add 1–2 broken pots `(10, 9)`, unlit candles `(10, 1)`, and 1–2 lit torches/candles per room for warmth and visual landmarks.
5. **Single Source of Truth for Test Mode:**
   - `CatacombsGenerator.build_from_test_map()` in [dungeon_generator.gd](file:///D:/Specimen%20Zero/scripts/dungeon_generator.gd) loads directly from [test_catacombs_scene.tscn](file:///D:/Specimen%20Zero/scenes/test_catacombs_scene.tscn). Any manual edits saved to that scene in Godot immediately appear when pressing **`Tab`** inside [main.tscn](file:///D:/Specimen%20Zero/scenes/main.tscn).
