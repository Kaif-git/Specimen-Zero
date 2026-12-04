# SPECIMEN ZERO
## Prototype Implementation Specification

**Version:** 0.1  
**Engine target:** Godot 4.6 (or the project's chosen compatible Godot 4.x release)  
**Document type:** Detailed prototype specification / implementation companion to the Prototype GDD  
**Status:** Initial implementation baseline; numeric values are tunable prototype defaults

---

## Document purpose

This document converts the high-level *Specimen Zero — Prototype GDD v0.1* into concrete rules, content definitions, interaction contracts, UI behaviour, data structures, and acceptance tests for the first playable build.

The companion GDD explains the game's vision and boundaries. This specification is the practical reference while implementing the prototype in Godot. When a value is marked **TUNABLE**, implement it as data or an exported property rather than scattering it through scripts.

### Decision labels

- **LOCKED:** A project direction already established in the GDD or conversation. Do not change casually.
- **PROTOTYPE DEFAULT:** A concrete starting value selected here so implementation can proceed. It can be balanced later.
- **DEFERRED:** Intentionally not implemented in this prototype.

### Important project decisions

| Decision | Status | Rule |
|---|---|---|
| Game title | LOCKED | Specimen Zero |
| Camera and map | LOCKED | Top-down 2D, square logical grid, rooms and corridors; no side-scrolling or isometric map workflow |
| Time model | LOCKED | Turn-based; the world advances only after a valid world action |
| Basic melee | LOCKED | Bump-to-attack: moving into an adjacent hostile performs a melee attack |
| Ranged action | LOCKED | Separate target-and-confirm action |
| Abilities | LOCKED | Explicit actions; passive modifications may change ordinary attacks |
| Main progression identity | LOCKED | Scientist, specimens, laboratory, gym, library, technology, mutations and rare magic |
| Emergent world | LOCKED | World entities have properties and interact through shared rules, not isolated one-off scripts |
| First dungeon | LOCKED | The Mycelium Annex |
| First boss | LOCKED | The Rooted Custodian |
| Prototype map generation | LOCKED | Fixed/semi-fixed room graph using reusable templates; no general procgen system yet |
| Numeric balance | PROTOTYPE DEFAULT | Values below are starting values for playtesting |

---

# 1. Product definition

## 1.1 One-sentence pitch

A turn-based science-fantasy dungeon roguelite in which a scientist explores a hostile underground research complex, secures anomalous specimens, and uses discoveries to expand their capabilities through research, equipment, physical development and recovered magic.

## 1.2 Player fantasy

The player is an investigator, not a chosen hero. Their strength comes from observation, preparation, experimentation and self-directed modification. The world is a place to study as well as a place to survive.

The player should regularly think:

- What is this creature or object?
- What properties does it have?
- Can I use the environment against it?
- What should I take back to the laboratory?
- What new capability could this discovery unlock?

## 1.3 Core design pillars

1. **Readable tactics:** one valid world action equals one world turn. Movement, bump attacks, ranged actions and abilities share one turn system.
2. **A systemic world:** visible entities have properties. Entities and environmental features interact through shared rules, allowing outcomes that were not individually scripted.
3. **Discovery-driven progression:** specimens, texts and blueprints unlock possibilities, not merely larger numbers.
4. **Low control complexity:** depth comes from decisions and interactions, not a large number of buttons.
5. **Science-fantasy coherence:** biological, mechanical and magical phenomena belong to one world and can eventually interact.
6. **Atmospheric readability:** dark, textured pixel art must not hide tactical information.

## 1.4 Prototype success condition

A new player can:

1. Start at headquarters and understand the three progression stations.
2. Enter the Mycelium Annex.
3. Navigate using a square grid and understand turn consumption.
4. Fight using bump melee and a separate ranged action.
5. Inspect world entities and use their available interactions.
6. Collect biological, mechanical and hybrid research samples.
7. Defeat the Rooted Custodian or die and return to headquarters.
8. Preserve secured research while losing unbanked credits on death.
9. Conduct a deterministic experiment, unlock a passive mutation, craft one item, and unlock one spell after deciphering a boss text.
10. Begin a different-feeling second expedition.

---

# 2. Prototype scope

## 2.1 Included

- One main menu.
- One headquarters scene with Laboratory, Gym, Library, a small purchasing interface and an expedition entrance.
- One dungeon: The Mycelium Annex.
- Eight room templates arranged as a fixed or semi-fixed connected graph.
- Grid movement, waiting, inspection, interaction, bump melee, ranged attack, one active spell after unlock, and inventory.
- Three regular enemy archetypes and one boss.
- Three specimen families: biological, mechanical and hybrid.
- A small set of world object types with meaningful properties and interactions.
- One environmental electrical hazard and one control panel that disables it.
- Two deterministic research discoveries.
- One passive mutation.
- One craftable close-range implement.
- One boss-gated magical text and one active spell.
- One Gym upgrade and one purchasable resource bundle.
- Death, persistent research, temporary-run reset and campaign save.

## 2.2 Explicitly deferred

- Multiple dungeons, open-world travel, factions and campaign endings.
- General-purpose procedural dungeon generation.
- Large spell, mutation, equipment or recipe catalogues.
- Complex fluids, fire propagation, destruction physics or full material simulation.
- Hunger, thirst, sleep, infection simulation and large survival-stat systems.
- Full language-deciphering minigames.
- Detailed human-subject experimentation mechanics. Mutations remain abstract fictional character-progression decisions in this prototype.
- Multiplayer, online services, mod support and a full economy simulation.
- Large companion, faction or NPC schedules.
- Full crafting chains with many intermediate components.

## 2.3 Scope rule

Build the smallest implementation that proves the loop. If a proposed feature does not improve grid tactics, entity interaction, specimen discovery, or the expedition-to-headquarters loop, defer it.

---

# 3. Core gameplay loop and persistence

## 3.1 Expedition loop

1. **Prepare:** At headquarters, equip unlocked options, review research and choose to descend.
2. **Explore:** Move room to room, inspect entities, search containers and identify hazards.
3. **Engage:** Use positioning, bump attacks, ranged actions and abilities.
4. **Collect:** Recover sealed specimens, salvage, credits and information.
5. **Confront:** Reach and defeat the Rooted Custodian to recover its archive tablet.
6. **Return or die:** Exit after the boss, or have the expedition terminate on player defeat.
7. **Research:** At headquarters, conduct experiments, accept a mutation, craft an item, train or decipher the archive tablet.
8. **Descend again:** The next run has new options because the player has learned or unlocked something.

## 3.2 Run state versus campaign state

| Data | During expedition | Successful return | Death |
|---|---|---|---|
| Current HP | Changes during play | Restored to maximum at headquarters | Restored to maximum at headquarters |
| Credits | Collected in the run wallet | Retained | Unbanked amount is lost |
| Sealed research samples | Added to secured sample inventory when collected | Retained | Retained |
| Knowledge notes | Recorded when discovered | Retained | Retained |
| Archive tablet | Secured when collected | Retained | Retained |
| Temporary consumables | Used during the expedition | Removed unless marked persistent | Removed |
| Temporary enemy and room state | Active in dungeon | Reset for next expedition | Reset for next expedition |
| Permanent recipes and unlocks | May be discovered | Retained | Retained once unlocked |
| Equipped loadout | Used in current expedition | Restored from headquarters loadout | Restored from headquarters loadout |

**Design rule:** death should sting, not erase curiosity. The principal death penalty in this prototype is losing unbanked credits and temporary run resources. The core research samples are protected so players are encouraged to investigate unfamiliar things.

## 3.3 Exact death flow

1. Player HP reaches zero.
2. TurnManager enters `RUN_ENDED`; no more enemy or hazard actions occur.
3. Show the Death / Expedition Summary screen.
4. Display: secured samples, credits lost, discoveries recorded, enemies defeated and boss result.
5. On confirmation, clear transient run state.
6. Load Headquarters.
7. Restore player HP and headquarters loadout.
8. Keep campaign samples, recipes, spells, mutations and permanent upgrades.

## 3.4 Successful extraction flow

1. Player reaches the exit after the boss gate is cleared.
2. Show Expedition Summary.
3. Convert the run wallet into retained campaign credits.
4. Keep secured samples and knowledge.
5. Clear temporary run state and return to Headquarters.

---

# 4. World grid and spatial rules

## 4.1 Grid model

- The logical world is a square grid.
- Each cell is addressed with integer `Vector2i(x, y)` coordinates.
- Cardinal movement only: north, south, east and west.
- Diagonal movement is not available in the prototype.
- Recommended source tile size: 16×16 pixels. This is an art guideline, not a gameplay requirement.
- Room templates are generally 12×8 to 18×12 logical cells.
- Corridors are generally two cells wide; a three-cell width is allowed for larger connectors.
- The logical grid is authoritative for occupancy, movement, line of sight, attack range, interaction adjacency and hazards.
- Visual sprite dimensions do not determine logical footprint.

## 4.2 Cell properties

Every floor cell resolves to a `CellState` with these fields:

| Field | Type | Meaning |
|---|---|---|
| `walkable` | bool | Whether an actor may enter the cell |
| `blocks_sight` | bool | Whether the cell blocks visual line of sight |
| `blocks_projectiles` | bool | Whether the cell blocks ranged attacks |
| `hazard_id` | StringName / empty | Hazard applied to an actor occupying the cell |
| `cover_level` | int | Prototype: 0 none, 1 blocks projectile line; no cover bonus calculation |
| `material` | enum/tag | Stone, metal, wood, organic, glass, etc. |
| `room_id` | StringName | Room owning the cell |

## 4.3 Occupancy and movement

- One blocking actor may occupy a cell.
- A multi-cell prop marks every cell in its footprint as occupied.
- Walls and blocking objects prevent movement.
- Closed doors block movement; open doors do not.
- A non-blocking decal does not affect occupancy.
- Enemies use the same walkability and occupancy rules as the player.
- Enemies never move into the player cell; an adjacent hostile uses an attack action instead.
- Pushing an object is an explicit interaction, not automatic movement.

## 4.4 Distance and line of sight

- Movement adjacency: Manhattan distance exactly 1.
- Ranged range: Manhattan distance up to the action's configured range.
- Line of sight: grid ray from attacker cell to target cell. Any intervening entity or cell with `blocks_sight` or `blocks_projectiles` blocks the shot.
- A target on the final cell is hittable; the target itself does not block its own shot.
- Glass tank: blocks movement but does not block sight or projectiles in the prototype.
- Stone wall, closed metal door, storage crate and solid cabinet: block movement and projectiles; opaque variants also block sight.

---

# 5. Systemic world: properties, interactions and emergent gameplay

> **This is a core pillar, not a future stretch feature.** Specimen Zero should not be a set of rooms containing decorative props that only exist for appearance. World entities have properties, and shared interaction rules determine what happens when actors, objects, attacks and environmental effects meet.

## 5.1 Meaning of “everything is interactable”

For this project, the rule means:

1. Every gameplay-relevant entity has a data definition and a runtime state.
2. Every visible entity can be inspected if it is within the player's perception range / visible area.
3. Every entity exposes the interactions that make sense for its properties and current state.
4. Every entity participates in relevant world rules: occupancy, line of sight, material response, status effects, hazards or container state.
5. Decorative details that have no gameplay purpose may remain decals, but they must not visually imply an affordance that the game does not support.

It does **not** mean every stain, floor scratch or tiny pixel decoration needs a separate interaction button. A blood decal can be a visual floor decal; a specimen tank, crate, terminal, door, creature or generator must be a real entity with properties.

## 5.2 Shared entity contract

All dynamic actors and interactive objects use a common conceptual contract:

- `entity_id`: unique runtime identifier.
- `definition_id`: stable content identifier.
- `display_name` and `description`.
- `entity_type`: actor, prop, container, door, terminal, hazard controller, pickup, boss.
- `material_tags`: one or more material classifications.
- `property_tags`: biological, mechanical, hybrid, conductive, transparent, pushable, sealed, etc.
- `footprint`: occupied grid cells.
- `blocks_movement`, `blocks_sight`, `blocks_projectiles`.
- `is_inspectable` (true for all gameplay entities).
- `available_interactions`: calculated from properties, state and context.
- `runtime_state`: open/closed, active/disabled, searched/unsearched, HP, status effects, etc.

The implementation should avoid writing a unique interaction script for every prop. Prefer shared interaction verbs and property-driven rules.

## 5.3 Property catalogue

### Spatial properties

| Property | Values / example | MVP use |
|---|---|---|
| `walkable` | true / false | All movement and pathfinding |
| `blocks_movement` | true / false | Collision and occupancy |
| `blocks_sight` | true / false | Inspection visibility and ranged targeting |
| `blocks_projectiles` | true / false | Ranged attack validation |
| `footprint` | 1×1, 1×2, 2×2 | Tables, tanks, machinery |
| `pushable` | true / false | One empty crate in Storage |
| `cover_level` | 0 / 1 | Solid props can block ranged lines |

### Material and category properties

| Material / tag | Intended meaning | MVP behaviour |
|---|---|---|
| `stone` | Masonry, walls, foundation | Blocks movement and projectiles; usually blocks sight |
| `metal` | Machinery, doors, drone bodies | Can be conductive; may block movement and projectiles |
| `glass` | Specimen tanks and panels | Blocks movement; transparent to sight and projectiles |
| `wood` | Crates and old furniture | Blocking; the empty storage crate can be pushed |
| `organic` | Fungal matter and biological entities | Used for sample identity and biological classification |
| `mechanical` | Robots, processors and machinery | Used for sample identity and mechanical classification |
| `hybrid` | Integrated organic-machine entity | Used for hybrid research classification |
| `conductive` | Entity can carry electrical status/effects | Required by charged status and electrical hazard rules |

### State properties

- `is_open` / `is_closed`
- `is_searched`
- `is_active` / `is_disabled`
- `is_powered`
- `is_collected`
- `current_hp` / `max_hp` (only for actors and any destructible object added later)
- `status_effects`
- `contained_item_ids`

### Extensible properties (data-ready, not simulated in MVP)

`flammable`, `wet`, `temperature`, `corrosive`, `absorbent`, `brittle`, `toxic`, `magical_affinity`, `mass_class` and `rot_state` may be added to entity Resources later. Do not build full fire, fluid, temperature or corrosion simulations in this prototype. The point is to establish a property-driven architecture, not to simulate every physical law immediately.

## 5.4 Inspection rules

- Inspect is free and never advances a turn.
- Inspecting a visible entity opens its information panel.
- The panel displays name, short description, known category, visible state and known properties.
- Unknown properties may be labelled `Unknown` until discovered by a sample, text or research note.
- Inspection must not reveal hidden enemy intent or concealed loot unless the player has a relevant discovery.
- Hovering a visible entity may show a small name tooltip; clicking or pressing the inspect key opens the full panel.

## 5.5 Interaction verbs

The prototype supports the following shared verbs:

| Verb | Applies to | Turn cost |
|---|---|---:|
| `Inspect` | All visible gameplay entities | 0 |
| `Open` / `Close` | Doors and supported containers | 1 |
| `Search` | Containers, cabinets, specimen storage | 1 |
| `Activate` / `Disable` | Terminals and hazard controllers | 1 |
| `Push` | Objects with `pushable=true` | 1 |
| `Collect` | Ground pickups and secured sample capsules | 1 |
| `Read` | Non-combat text / logs | 0 |
| `Use` | Explicitly supported stations or controls | 1 if it changes world state; otherwise 0 |

Interaction is contextual. Pressing the interact key while adjacent to multiple entities opens a small target list ordered by distance, then stable entity ID. The player chooses the intended object. Do not silently interact with the wrong prop.

## 5.6 Prototype world rules

### Rule A — Occupancy

A blocking entity occupies its footprint. No actor can enter an occupied footprint. Removing or moving the entity updates GridService occupancy immediately after the action resolves.

### Rule B — Transparency versus collision

An object can block movement without blocking sight or projectiles. Glass specimen tanks use this rule. This makes the world more interesting than a single `solid` boolean.

### Rule C — Doors change the map

A closed door blocks movement and sight. Opening it consumes one turn and updates passability. Closing it also consumes one turn. Doors do not need keys in this prototype.

### Rule D — Pushable objects

The Storage room contains one empty wooden crate with `pushable=true`. When the player interacts with it, the crate moves one cell directly away from the player if the destination cell is walkable and unoccupied. If the destination is blocked, the action fails without consuming a turn. The crate can be used to block a corridor or block a ranged line. It cannot be pushed diagonally or pushed by an enemy in the MVP.

### Rule E — Electrical hazard

The Generator room contains a connected group of charged floor cells. Each active cell has `hazard_id = electrical_floor`. An actor ending the environment phase on an active charged cell receives 3 electrical damage. The Conductive Graft mutation increases the player's damage from this hazard by 1. The Security Drone receives 4 damage because its body is tagged `conductive`. The Spore Crawler receives 2 damage because it is not conductive. The Grafted Sentinel receives 3 damage.

The nearby control panel can disable the generator. Disabling it consumes one turn and removes the hazard from all linked floor cells. The panel's state visibly changes to `OFF`.

### Rule F — Charged status

The Conductive Graft mutation applies `Charged` to an enemy after a successful bump attack. `Charged` lasts for two subsequent completed world turns. Arcane Pulse deals bonus damage to a Charged target and consumes the status. Details are in Section 9.

### Rule G — Material tags affect interactions

- Glass tank: movement-blocking, transparent, not pushable.
- Metal console: movement-blocking, opaque where its model says so, conductive, interactable.
- Wooden crate: movement-blocking, blocks projectiles, pushable while empty.
- Stone wall: movement-blocking, opaque, not pushable.
- Organic growth: does not block movement unless explicitly marked; inspectable; biological tag.

## 5.7 Emergent interaction examples

These are required design tests. They should work because of shared rules, not because each example has a bespoke scripted cutscene.

| Situation | Shared rules involved | Emergent result |
|---|---|---|
| A player positions behind a storage crate while a Drone has line of sight | Projectile blocking + object footprint | The crate blocks the Drone's ranged action; the Drone must reposition |
| A player lures a Drone onto charged floor cells | Enemy pathfinding + hazard cells + mechanical/conductive tags | The Drone takes electrical damage from the room itself |
| A player pushes the empty crate into a corridor | Pushable + occupancy + pathfinding | The crate changes the route for both player and enemies |
| A player attacks a creature with Conductive Graft, then uses Arcane Pulse | Bump attack + Charged status + ability effect | The two abilities form a predictable tactical combo |
| A player opens a door before a ranged exchange | Door state + line of sight + pathfinding | A single interaction changes movement and targeting options |
| A player fires through the glass specimen tank | Transparency + projectile rules | The tank blocks movement but does not block the ranged action |

## 5.8 Emergent gameplay implementation principle

Do not hard-code `if player does X in room Y, play outcome Z`. Implement a small set of reusable rules:

1. Entity properties determine movement, visibility and interaction affordances.
2. Actions query those properties before resolving.
3. Effects query target tags and current statuses.
4. The environment resolves active hazards using the same entity data.
5. Events report what changed; UI explains the outcome.

The prototype has a deliberately limited ruleset, but the architecture should allow new tags and effects to be added without rewriting the turn manager or every object scene.

---

# 6. Turn system and player actions

## 6.1 Turn state machine

The dungeon turn controller has these states:

1. `PLAYER_INPUT`
2. `PLAYER_ACTION_RESOLVE`
3. `ENEMY_PHASE`
4. `ENVIRONMENT_PHASE`
5. `STATUS_AND_COOLDOWN_TICK`
6. `PRESENTATION`
7. Return to `PLAYER_INPUT`
8. `RUN_ENDED` when player HP reaches zero or extraction is confirmed

Only TurnManager may advance the world turn. Actor scripts request actions; they do not independently start enemy turns.

## 6.2 Exact action table

| Action | Default input | Validity | Turn cost |
|---|---|---|---:|
| Move | WASD / arrows | Destination is walkable and unoccupied | 1 |
| Bump melee | Move into adjacent hostile | Hostile is adjacent and targetable | 1 |
| Ranged action | R, select target, confirm | Target within range and clear line of sight; charge available | 1 |
| Active ability | Q, select target, confirm | Ability unlocked, ready and target valid | 1 |
| Wait | Space | Always | 1 |
| Interact | E, select adjacent entity | Entity exposes a valid interaction | Defined by verb; generally 1 for state changes |
| Inspect | Tab / click | Entity visible | 0 |
| Inventory / research panel | I / UI | Always when not in a modal world action | 0; pauses world |
| Open/close ordinary menu | Esc | Menu available | 0; pauses world |

## 6.3 Invalid action handling

Invalid actions do not consume a turn. Show one short reason in the log or contextual prompt.

Examples:

- `Blocked: wall.`
- `No target in range.`
- `Line of sight blocked.`
- `No charges remaining.`
- `That object cannot be pushed.`
- `Destination occupied.`
- `Ability not ready.`

Do not advance enemies for invalid actions.

## 6.4 Turn resolution order

For every valid player world action:

1. Validate action legality and capture the current world turn index.
2. Resolve the player action.
3. Resolve direct effects: damage, status application, pickup, object state change and actor defeat.
4. If the player is defeated, enter `RUN_ENDED` immediately; do not continue the enemy phase.
5. Resolve active enemies in stable order: ascending `spawn_order`, then `entity_id` as tie-breaker.
6. Resolve enemy direct effects and defeat checks after each enemy action.
7. Resolve environmental hazards for actors occupying active hazard cells.
8. Tick statuses and cooldowns that were already active before this turn; newly applied effects do not lose a duration tick on the same turn they were applied.
9. Update the world turn counter and emit `turn_completed`.
10. Update HUD, prompts, combat log and enemy intent previews.
11. Return to `PLAYER_INPUT`.

## 6.5 Animation and input lock

- While a world action is being presented, ignore additional movement input.
- Default cell movement animation: 0.08–0.12 seconds (visual only; does not change turn rules).
- Default hit reaction: 0.08 seconds.
- Enemy actions animate sequentially, not simultaneously, so cause and effect remain readable.
- A reduced-animation setting may shorten or skip presentation without changing simulation results.

## 6.6 Input repeat

One key press should normally produce one movement request. Key repeat may be supported only after a configurable delay and must not produce uncontrolled multiple turns. Use an input buffer or explicit key-press state; never rely on operating-system repeat alone for turn advancement.

---

# 7. Player character and combat

## 7.1 Player prototype stats

| Stat | Prototype default | Notes |
|---|---:|---|
| Maximum HP | 24 | TUNABLE |
| Starting HP | 24 | Restored at headquarters |
| Base bump damage | 4 | Before equipment or mutation effects |
| Movement | 1 cardinal cell per action | No movement points or stamina |
| Starting ranged charges | 6 per expedition | Spent one per valid ranged action |
| Ranged action damage | 4 | Abstract pulse action; TUNABLE |
| Ranged range | 6 Manhattan cells | Requires line of sight |
| Active spell slots | 1 | One slot in prototype |
| Passive mutation slots | 1 | One slot in prototype |

The player has no mana, stamina or hunger bars in the prototype. Do not add multiple parallel resource systems.

## 7.2 Bump-to-melee

1. Player issues a cardinal move request.
2. GridService checks the destination.
3. If the destination contains an adjacent hostile actor, convert the request to a melee action.
4. Player remains on the original cell.
5. CombatResolver applies the equipped close-range implement's damage and effects.
6. The action consumes one turn.
7. If no hostile occupies the destination, resolve movement normally if the cell is walkable.

Bumping into a wall or non-hostile blocking object does not attack and does not consume a turn. Interacting with a prop requires the Interact action.

## 7.3 Starting melee implement

**Name:** Field Implement  
**Type:** Close-range equipment  
**Base damage:** 4  
**Range:** Adjacent cardinal cell  
**Special effects:** None  
**Persistence:** Starting loadout; remains available after each expedition

This is a generic fictional game item. Its function is to establish bump combat, not to introduce a complex equipment tree.

## 7.4 Ranged action

**Name:** Pulse Tool  
**Type:** Ranged equipment slot  
**Damage:** 4  
**Range:** 6 Manhattan cells  
**Charges:** 6 per expedition  
**Targeting:** One visible hostile actor  
**Turn cost:** 1 valid action  
**Special rules:** Requires a clear projectile line; consumes one charge only after the target is confirmed and the action is valid.

No weapon mod tree, firing modes, projectile physics, detailed durability or ammunition crafting in this prototype.

## 7.5 Damage resolution

Prototype damage calculation:

`final_damage = max(1, base_damage + flat_bonus - flat_reduction)`

Apply target-specific damage modifiers after calculating the base value. Keep damage numbers integer-valued in the first build. Do not introduce a complicated armour penetration or critical-hit system.

## 7.6 Defeat and drops

- An actor is defeated when `current_hp <= 0`.
- Remove it from occupancy immediately.
- Play the defeat animation.
- Spawn configured drops on its former cell or the nearest valid adjacent cell.
- Emit `actor_defeated(actor_id, killer_id, drop_ids)`.
- Do not resolve another action for a defeated actor.

---

# 8. Status effects and abilities

## 8.1 Status: Charged

| Property | Value |
|---|---|
| ID | `charged` |
| Duration | 2 subsequent completed world turns |
| Applied by | Conductive Graft on successful bump melee |
| Visual | Small cyan electrical icon and brief edge spark |
| Tooltip | `Charged: Arcane Pulse deals bonus damage and consumes this effect.` |
| Stacking | Reapplication refreshes duration to 2; it does not stack damage |

## 8.2 Status: Spored

| Property | Value |
|---|---|
| ID | `spored` |
| Duration | 2 subsequent completed world turns |
| Applied by | Rooted Custodian spore discharge |
| Effect | 1 damage at the end of each affected actor's next two completed turns |
| Stacking | Reapplication refreshes duration; damage does not stack |
| Visual | Muted red-brown spore icon; no full-screen effect |

## 8.3 Passive mutation: Conductive Graft

**Unlock condition:** Complete the Bioelectric Interface Study in the Laboratory.  
**Install location:** Laboratory modification station.  
**Prototype effect:** Successful bump melee applies Charged to the target for 2 subsequent completed world turns.  
**Trade-off:** The player takes +1 damage from active electrical floor hazards.  
**Persistence:** Permanent once accepted.  
**Slot:** Uses the single prototype passive mutation slot.

The mutation is a character-build decision. The prototype represents acceptance through a clear confirmation interface; it does not simulate a real-world medical procedure.

## 8.4 Active spell: Arcane Pulse

**Unlock condition:** Defeat the Rooted Custodian, secure the Archive Tablet, then decipher it in the Library.  
**Target:** One visible hostile actor.  
**Range:** 4 Manhattan cells.  
**Base damage:** 5 arcane damage.  
**Charged bonus:** +3 damage if target is Charged; consumes Charged.  
**Cooldown:** 3 subsequent completed world turns.  
**Turn cost:** 1 valid use.  
**Resource:** No mana cost.  
**Slot:** One active ability slot.

If the target is not Charged, Arcane Pulse deals 5 damage. If the target is Charged, it deals 8 damage and removes Charged. The ability cannot target an unseen cell or pass through a blocking entity.

## 8.5 Cooldown timing

A cooldown set by an action does not tick on the turn in which it was activated. It decreases by 1 at the end of each later completed world turn. A cooldown of 3 therefore becomes ready after three further valid world actions have completed.

---

# 9. Enemies and AI

## 9.1 Shared enemy rules

Every enemy has:

- A stable entity ID and spawn order.
- HP and a damage profile.
- Movement and line-of-sight properties.
- Tags such as `organic`, `mechanical`, `hybrid`, `conductive`.
- A behaviour state.
- A drop table.
- A visible intent indicator when preparing a special attack.

Enemy actions use the same grid, occupancy, line-of-sight, hazard and status rules as the player. Avoid giving enemies invisible exceptions unless an archetype explicitly has an immunity tag.

## 9.2 Spore Crawler

| Property | Value |
|---|---:|
| ID | `spore_crawler` |
| HP | 6 |
| Tags | `organic`, `biological` |
| Melee damage | 3 |
| Movement | 1 cardinal cell per enemy phase |
| Preferred range | Adjacent |
| Special | None in MVP |
| Drop | 1 Fungal Tissue (guaranteed) |
| Electrical floor damage | 2 |

AI:
1. If adjacent to player, melee attack.
2. Otherwise find the shortest walkable path to the player and move one cell.
3. If no path exists, wait.
4. Crawler does not open doors or push objects in the prototype.

## 9.3 Security Drone

| Property | Value |
|---|---:|
| ID | `security_drone` |
| HP | 8 |
| Tags | `mechanical`, `conductive` |
| Ranged damage | 3 |
| Ranged range | 5 Manhattan cells |
| Movement | 1 cardinal cell per enemy phase |
| Preferred range | 2–4 cells |
| Special | None in MVP |
| Drop | 1 Drone Processor + 1 Mechanical Salvage (guaranteed) |
| Electrical floor damage | 4 |

AI:
1. If player is visible and within range 2–5, use ranged action.
2. If player is closer than 2 cells, move to a legal neighbouring cell that increases distance where possible.
3. If player is not visible or is outside range, move one cell toward a position with line of sight.
4. If blocked, choose the lowest-cost walkable path; if no path exists, wait.

The Drone does not automatically know the player's location through opaque walls.

## 9.4 Grafted Sentinel

| Property | Value |
|---|---:|
| ID | `grafted_sentinel` |
| HP | 14 |
| Tags | `hybrid`, `organic`, `mechanical` |
| Melee damage | 4 |
| Movement | 1 cardinal cell per enemy phase |
| Special attack | Spore Burst |
| Special damage | 2 to marked cells |
| Drop | 1 Hybrid Sample (guaranteed) |
| Electrical floor damage | 3 |

AI:
1. If adjacent, melee attack unless its Spore Burst is ready and the player is in its marked area.
2. If player is within Manhattan distance 2, telegraph Spore Burst: mark the four cardinal cells adjacent to the Sentinel.
3. On the next Sentinel activation, resolve the marked burst. Any actor still on a marked cell takes 2 damage and receives Spored for 2 subsequent completed turns.
4. After the burst, wait one Sentinel activation before telegraphing it again.
5. Otherwise approach by shortest path.

## 9.5 Enemy intent UI

- A telegraph must be visible before damage resolves.
- Mark affected cells with a high-contrast pattern plus an icon; do not rely on colour alone.
- The combat log says, for example, `Grafted Sentinel prepares a spore burst.`
- On the resolution turn, the log names the effect and damage.
- If the player leaves the marked cells, the attack misses them.

---

# 10. Boss: The Rooted Custodian

## 10.1 Identity

The Rooted Custodian is the Annex's central security system, overtaken by the biological organism it was built to contain. It is rooted to the central chamber and does not move during the prototype encounter.

## 10.2 Boss stats

| Property | Prototype default |
|---|---:|
| HP | 36 |
| Movement | Stationary |
| Tags | `hybrid`, `mechanical`, `organic`, `conductive`, `boss` |
| Phase count | 1 |
| Attack patterns | 3 |
| Recovery window | 1 boss activation after each resolved attack |
| Drops | 1 Core Specimen + 1 Archive Tablet |

## 10.3 Attack patterns

### A. Mechanical Slam

- Trigger: player is at Manhattan distance 1.
- Telegraph: mark all four cardinal cells adjacent to the boss.
- Resolution: on the next boss activation, each actor still on a marked cell takes 5 damage.
- Player response: move away before resolution.
- Recovery: boss skips its next attack decision for one activation.

### B. Electrical Sweep

- Trigger: player is on the same row or column and within 5 cells.
- Telegraph: mark the line from the boss outward toward the room edge, up to 5 cells.
- Resolution: on the next boss activation, actors still on marked cells take 4 electrical damage.
- Player response: leave the marked line or use a blocking object if the line-of-sight rule allows it to break the attack.
- Recovery: boss skips its next attack decision for one activation.

### C. Spore Discharge

- Trigger: neither Slam nor Sweep is a valid selection.
- Telegraph: mark a 3×3 area centred on the player's current cell.
- Resolution: on the next boss activation, actors still inside the marked area take 2 damage and receive Spored for 2 subsequent completed turns.
- Player response: move outside the marked area.
- Recovery: boss skips its next attack decision for one activation.

## 10.4 Boss decision priority

At each boss decision:

1. If a pending telegraphed attack exists, resolve it.
2. Else if player distance is 1, choose Mechanical Slam.
3. Else if player is in same row/column at distance 2–5, choose Electrical Sweep.
4. Else choose Spore Discharge.
5. After resolving any attack, enter one-activation Recovery.
6. After Recovery, evaluate priority again.

The boss does not retarget a telegraph after it has been placed. The marked cells are fixed until resolution, giving the player a fair response window.

## 10.5 Boss reward and persistence

- On defeat, spawn the Core Specimen and Archive Tablet.
- The player must collect the Archive Tablet to secure it.
- Once the tablet has been secured, it remains in campaign inventory after death.
- The boss is available again on a later expedition for combat testing, but the tablet does not drop again.
- The first boss defeat unlocks the boss result entry in the Research Notebook.

---

# 11. The Mycelium Annex: exact prototype content

## 11.1 Premise

The Mycelium Annex was an underground research wing built to investigate an organism capable of interfacing with artificial systems. The organism spread through the facility, altering specimens and compromising machinery. The site was sealed, but parts of its security network remain active.

## 11.2 Objectives

- Main: reach the Central Chamber and defeat the Rooted Custodian.
- Research: collect at least one Fungal Tissue, one Drone Processor and one Hybrid Sample.
- Optional: locate the Specimen Vault for additional samples and credits.
- Major reward: recover the Archive Tablet and unlock the first spell at headquarters.

## 11.3 Room graph

Main route:

`Entry Vestibule → Storage → Incubation → Research Lab → Generator → Security Checkpoint → Central Chamber`

Optional branch:

`Security Checkpoint → Specimen Vault`

The Specimen Vault is a dead-end optional branch. The player returns to the Checkpoint to proceed to the Central Chamber.

## 11.4 Room dimensions and exact contents

Coordinates below are local room grid coordinates, with `(0,0)` at the top-left. Door cells are connectors and should be kept clear of props. The exact decorative tile layout may vary, but gameplay objects and spawn markers should match this table.

### Room 01 — Entry Vestibule

| Field | Definition |
|---|---|
| Room ID | `annex_entry` |
| Size | 14×10 |
| Connectors | East door at `(13,5)` to Storage |
| Player spawn | `(2,5)` |
| Enemies | None |
| Interactables | Intake Terminal `(5,3)`; Supply Crate `(9,6)` |
| Loot | Supply Crate: 4 credits |
| Purpose | Teach movement, free inspection, opening/searching a container and the interaction prompt |

Intake Terminal can be read for free and contains a short text log. Supply Crate requires Search (1 turn) and is searched only once.

### Room 02 — Storage

| Field | Definition |
|---|---|
| Room ID | `annex_storage` |
| Size | 14×10 |
| Connectors | West `(0,5)` to Entry; East `(13,5)` to Incubation |
| Enemies | 1 Spore Crawler at `(9,3)` |
| Interactables | Salvage Crate `(4,3)`; Empty Pushable Crate `(7,6)` |
| Loot | Salvage Crate: 6 credits + 1 Mechanical Salvage |
| Purpose | Teach hostile bump attack, searching and pushing a world object |

The Empty Pushable Crate is initially sealed. After it is searched and emptied, it becomes pushable. Its footprint is 1×1; it blocks movement and projectiles; it is opaque; material is wood.

### Room 03 — Incubation

| Field | Definition |
|---|---|
| Room ID | `annex_incubation` |
| Size | 16×10 |
| Connectors | West `(0,5)` to Storage; East `(15,5)` to Research Lab |
| Enemies | 2 Spore Crawlers at `(6,4)` and `(11,6)` |
| Interactables | Fungal Growth `(8,2)`; Specimen Cabinet `(12,2)` |
| Loot | Specimen Cabinet: 1 Fungal Tissue; one crawler drop is enough for the minimum recipe, the second provides a spare |
| Purpose | Introduce biological tags, specimen collection and organic environmental detail |

Fungal Growth is inspectable and biological. It is not harvestable in the prototype; the creature drops provide the samples. Specimen Cabinet is a searchable container and is searched once.

### Room 04 — Research Lab

| Field | Definition |
|---|---|
| Room ID | `annex_research` |
| Size | 16×12 |
| Connectors | West `(0,6)` to Incubation; East `(15,6)` to Generator |
| Enemies | 1 Spore Crawler at `(10,8)` |
| Interactables | Research Terminal `(4,3)`; Glass Specimen Tank `(9,3)`; Archive Desk `(12,9)` |
| Loot | Archive Desk: 5 credits + one Research Note (knowledge entry only) |
| Purpose | Reinforce inspection, text discovery and transparency-versus-collision rules |

The Glass Specimen Tank is 1×2 cells, blocks movement, does not block sight or projectiles, has `glass` material and is not pushable. Research Terminal and Archive Desk are readable; reading text costs no turn.

### Room 05 — Generator

| Field | Definition |
|---|---|
| Room ID | `annex_generator` |
| Size | 14×10 |
| Connectors | West `(0,5)` to Research Lab; East `(13,5)` to Checkpoint |
| Enemies | 1 Security Drone at `(10,3)` |
| Interactables | Generator Control Panel `(3,5)`; Maintenance Crate `(10,7)` |
| Loot | Maintenance Crate: 5 credits + 1 Mechanical Salvage |
| Hazard | Charged floor cells `(6,3)`, `(7,3)`, `(8,3)`, `(8,4)`, `(8,5)` |
| Purpose | Demonstrate shared material tags, hazard rules, control-panel interaction and luring an enemy across a dangerous route |

The hazard is active when the room is entered. The Control Panel disables all five cells with one valid interaction. It can be activated once; once off, it stays off for the remainder of the expedition. The Security Drone may cross the hazard if its shortest path does so, demonstrating that world hazards affect enemies too.

### Room 06 — Security Checkpoint

| Field | Definition |
|---|---|
| Room ID | `annex_checkpoint` |
| Size | 16×10 |
| Connectors | West `(0,5)` to Generator; North `(8,0)` to Vault; East `(15,5)` to Central Chamber |
| Enemies | 1 Security Drone at `(9,3)`; 1 Grafted Sentinel at `(12,7)` |
| Interactables | Security Console `(4,2)`; Metal Storage Cabinet `(5,7)` |
| Loot | Metal Storage Cabinet: 6 credits |
| Purpose | Combine ranged pressure, hybrid enemy behaviour, cover and optional exploration decision |

Security Console contains a free readable log. It does not unlock the boss door in this prototype. Metal Storage Cabinet is a searchable container; metal, blocks movement, blocks projectiles, opaque and not pushable.

### Room 07 — Specimen Vault (optional)

| Field | Definition |
|---|---|
| Room ID | `annex_vault` |
| Size | 12×10 |
| Connectors | South `(6,9)` to Checkpoint |
| Enemies | 1 Grafted Sentinel at `(8,4)` |
| Interactables | Sealed Specimen Cabinet `(3,3)`; Glass Tank `(8,2)`; Credit Drawer `(3,7)` |
| Loot | Cabinet: 1 Hybrid Sample; Credit Drawer: 10 credits |
| Purpose | Reward detour with the hybrid sample needed for the second research discovery |

The vault's cabinet is searchable and consumed once. The Glass Tank blocks movement but is transparent to sight and projectiles. The Credit Drawer is searchable once.

### Room 08 — Central Chamber

| Field | Definition |
|---|---|
| Room ID | `annex_central` |
| Size | 18×12 |
| Connectors | West `(0,6)` to Checkpoint; South `(9,11)` to Extraction Exit (becomes active after boss defeat) |
| Boss | Rooted Custodian at `(9,5)` |
| Interactables | Central Archive Console `(9,2)`; Extraction Door `(9,11)` |
| Loot | Rooted Custodian: Core Specimen + Archive Tablet |
| Purpose | Boss encounter, major research recovery and expedition completion |

The Archive Console can be inspected before the boss but not deciphered in the dungeon. After the boss is defeated, the Archive Tablet is dropped. The exit becomes interactable once the tablet is collected or the boss is defeated; collecting the tablet is required to unlock the spell.

## 11.5 Spawn and room reset rules

- Player spawn is always `(2,5)` in Entry.
- Enemies use fixed spawn markers in the prototype.
- Room enemies respawn at their original spawn markers on each new expedition.
- Containers reset per expedition, except persistent campaign unlocks are not re-granted as duplicate unlocks.
- The Generator panel and hazards reset to active each new expedition.
- Doors begin in their authored default state.
- The optional Vault is never required to reach the boss.

## 11.6 Navigation and soft-lock rules

- Every main-route connector must be reachable.
- No prop may permanently block a required door cell.
- The pushable crate must not be spawnable in a location where it can permanently seal the only route.
- The boss exit becomes active after defeat.
- The player can always return through the main route or use the extraction exit after boss completion.

---

# 12. Items, samples and drops

## 12.1 Sample families

| Sample ID | Display name | Family | Sources | Primary use |
|---|---|---|---|---|
| `fungal_tissue` | Fungal Tissue | Biological | Spore Crawler; Incubation specimen cabinet | Bioelectric Interface Study |
| `drone_processor` | Drone Processor | Mechanical | Security Drone | Bioelectric study and Resonance blueprint |
| `hybrid_sample` | Hybrid Sample | Hybrid | Grafted Sentinel; Vault cabinet | Resonance blueprint |
| `core_specimen` | Core Specimen | Hybrid / Boss | Rooted Custodian | Bestiary / future research record; no recipe in MVP |
| `archive_tablet` | Archive Tablet | Knowledge | Rooted Custodian | Library unlock for Arcane Pulse |

## 12.2 Non-sample resources

| Resource ID | Display name | Use |
|---|---|---|
| `credits` | Credits | Purchases and crafting fee |
| `mechanical_salvage` | Mechanical Salvage | Crafting the Resonance Implement |

Credits are tracked as integers. Mechanical Salvage is stackable. Samples are stored in secured research inventory once collected.

## 12.3 Pick-up rules

- Ground pickups show a small icon and name when the player is adjacent.
- `Collect` consumes one turn.
- A sample is moved immediately into secured research inventory; it is not held in a vulnerable temporary bag.
- Credits go into the run wallet.
- If the player cannot carry an ordinary item, show a clear message; do not silently discard it.
- The first prototype has no weight or encumbrance system.

## 12.4 Guaranteed drop table

| Source | Guaranteed drop |
|---|---|
| Each Spore Crawler | 1 Fungal Tissue |
| Each Security Drone | 1 Drone Processor + 1 Mechanical Salvage |
| Each Grafted Sentinel | 1 Hybrid Sample |
| Rooted Custodian | 1 Core Specimen + 1 Archive Tablet |

The first dungeon includes enough enemies and searchable containers to obtain the two research recipes, provided the player explores the optional Vault and defeats the relevant enemies. Duplicate samples are intentionally available so discovering one recipe does not make the second impossible.

---

# 13. Laboratory and experimentation

## 13.1 Purpose

The Laboratory is the prototype's signature meta-progression system. It should feel like a research interface, not an ordinary fixed crafting list.

## 13.2 Experiment interface

- Left column: secured sample inventory, grouped by family.
- Centre: Input Slot A and Input Slot B.
- Right column: Notebook result, known properties and discovery history.
- Bottom: Run Experiment button and a clear input-consumption summary.
- A sample can be selected from inventory and assigned to either slot.
- Input order does not matter for prototype recipes.
- The UI shows sample name, quantity, family and known properties.

## 13.3 Experiment resolution

1. Player selects two sample stacks.
2. The system checks exact recipe input IDs and quantities.
3. If the recipe is known and already completed, show `Already discovered` and do not consume samples.
4. If a valid undiscovered recipe is found, show its result preview and consumption summary.
5. On confirmation, consume the listed inputs and unlock the result.
6. If no recipe matches, show a short observation message, do not consume samples, and record the attempted pairing in the notebook as `No stable result found`.
7. The notebook can display clues about sample families, but must not reveal unknown recipe outputs automatically.

Unsuccessful experimentation must not randomly consume rare specimens. This encourages curiosity and experimentation instead of recipe guessing anxiety.

## 13.4 Exact recipe 01 — Bioelectric Interface Study

| Field | Value |
|---|---|
| Recipe ID | `recipe_bioelectric_interface` |
| Inputs | 1 Fungal Tissue + 1 Drone Processor |
| Input order | Any |
| Consumes inputs | Yes, only on successful first discovery |
| Result | Unlock Conductive Graft research / installation option |
| Discovery text | `The fungal tissue's response pattern remains stable when paired with the drone processor's electrical substrate. A conductive biological interface may be possible.` |
| Persistence | Permanent research unlock |

After discovery, the player sees a separate `Accept Modification` confirmation. Accepting installs Conductive Graft. Declining leaves it available at the Laboratory.

## 13.5 Exact recipe 02 — Resonance Implement Blueprint

| Field | Value |
|---|---|
| Recipe ID | `recipe_resonance_implement` |
| Inputs | 1 Drone Processor + 1 Hybrid Sample |
| Input order | Any |
| Consumes inputs | Yes, only on successful first discovery |
| Result | Unlock Resonance Implement blueprint |
| Discovery text | `The hybrid interface can stabilize a compact resonance channel. The result is a close-range implement with improved output.` |
| Persistence | Permanent blueprint unlock |

## 13.6 Notebook behaviour

The notebook stores:

- Sample families discovered.
- Known properties for each sample.
- Pairings already tested.
- Successful recipe IDs.
- Unlocked mutations and blueprints.
- Boss and enemy research entries.

A recipe discovery should create a visible toast and a new entry in the Notebook. Do not force the player to read a long explanation before continuing.

---

# 14. Mutation, equipment crafting, Gym and Library

## 14.1 Mutation installation

Conductive Graft is installed at the Laboratory after the player completes recipe 01. The confirmation panel shows:

- Exact benefit: bump attacks apply Charged for 2 turns.
- Exact drawback: +1 damage from electrical floor hazards.
- Persistence: permanent.
- Confirmation: `Accept Modification` / `Not Now`.

No procedural medical interaction or real-world bodily modification instructions are represented.

## 14.2 Craftable equipment: Resonance Implement

| Field | Value |
|---|---|
| Item ID | `resonance_implement` |
| Category | Close-range equipment |
| Unlock | Recipe 02 |
| Crafting cost | 2 Mechanical Salvage + 10 Credits |
| Base damage | 6 |
| Range | Adjacent cardinal cell |
| Special effect | None in the prototype |
| Equip slot | Close-range slot, replaces Field Implement |
| Persistence | Remains in headquarters equipment inventory after crafting |

The crafting UI must show the blueprint requirement, required materials, current quantities, credit fee and resulting stat comparison. Crafting is disabled until all requirements are met.

## 14.3 Gym upgrade

**Upgrade:** Conditioning I  
**Cost:** 25 Credits  
**Effect:** Maximum HP increases from 24 to 28.  
**Purchase limit:** Once.  
**Persistence:** Permanent.  
**Interface:** Current HP maximum, new HP maximum, cost and confirmation button.

The Gym is a menu interaction, not a separate training minigame.

## 14.4 Purchasing interface

The prototype has one purchasable resource bundle:

| Item | Cost | Contents | Purchase limit |
|---|---:|---|---:|
| Salvage Pack | 10 Credits | 2 Mechanical Salvage | 3 per campaign |

The Gym upgrade is purchased at the Gym, not the Shop. The Shop is a compact optional purchase panel at headquarters. No vendor inventory rotation or bargaining system.

## 14.5 Library and Arcane Pulse

- Archive Tablet is recovered from the Rooted Custodian.
- The tablet appears in the Library's recovered-text list.
- Selecting it shows its source, a short flavour description and `Undeciphered` status.
- Pressing `Decipher` requires no additional sample or credit in the prototype.
- Deciphering is a one-time, free headquarters interaction.
- Result: unlock Arcane Pulse.
- The player sees the spell's exact range, damage, cooldown and Charged interaction before leaving the Library.

No full language-deciphering minigame is required yet. Future language systems can expand this interface later.

---

# 15. Economy and balancing baseline

## 15.1 Credit sources in first dungeon

| Source | Credits |
|---|---:|
| Entry Supply Crate | 4 |
| Storage Salvage Crate | 6 |
| Research Archive Desk | 5 |
| Generator Maintenance Crate | 5 |
| Checkpoint Metal Cabinet | 6 |
| Vault Credit Drawer | 10 |
| **Maximum placed credits** | **36** |

These are fixed prototype values. Do not add random credit multipliers yet.

## 15.2 Economy rules

- Player starts each expedition with 0 run credits.
- Looted credits add to the run wallet.
- Successful extraction banks all run credits into campaign credits.
- Death discards all unbanked run credits.
- Secured samples are unaffected by credit loss.
- Purchases and crafting happen only at headquarters.
- No purchase can be made if the player lacks credits or materials.

## 15.3 Balance targets

- A basic enemy should take approximately 2–4 successful player actions to defeat, depending on equipment and status interactions.
- The player should survive several ordinary mistakes but remain threatened by multiple enemies acting together.
- The boss should require movement in response to telegraphs, not simply standing adjacent and trading damage.
- Arcane Pulse should be impactful but not replace bump attacks and ranged actions.
- The mutation should create a useful melee-to-magic synergy without being mandatory.

---

# 16. UI / UX specification

## 16.1 Visual UX goals

- The dungeon map remains the primary visual focus.
- Panels are compact and do not obscure nearby threats.
- Important information is always readable against dark backgrounds.
- Every turn-consuming action produces feedback.
- Inspecting is free and encouraged.
- All state changes are communicated through text, icons, animation or a combination; never colour alone.

## 16.2 Main Menu

Elements:

- Specimen Zero logo/title.
- Background image or subtle animated scene.
- New Expedition.
- Continue (disabled if no save exists).
- Settings.
- Quit.

New Expedition starts at Headquarters. Continue loads the latest valid campaign save.

## 16.3 Headquarters screen

Layout:

- Main central view of the research base.
- Three clear destinations: Laboratory, Gym and Library.
- Credits displayed in the top bar.
- Secured sample count or sample inventory shortcut.
- Current unlock notifications.
- Expedition gate / Descend button.

The three stations should look like physical spaces in the same base, but each may open a focused overlay panel for the prototype.

## 16.4 Dungeon HUD

| Region | Contents | Behaviour |
|---|---|---|
| Top-left | HP bar/value, mutation icon, status icons | Always visible; status icons open tooltips |
| Top-centre | Dungeon name, room label, world turn | Small, low emphasis |
| Top-right | Selected target panel | Appears when a target is selected or inspected |
| Bottom-left | Combat/event log | Show latest 3–5 entries; expandable history |
| Bottom-centre | Equipped close-range implement, ranged charges, spell slot | Show hotkeys and readiness |
| Bottom-right | Context prompt | Shows the currently available interaction and input |

## 16.5 Interaction prompts

When the player is adjacent to an interactable, display:

- Object name.
- Available action(s).
- Required key.
- Whether the action consumes a turn.

Example: `Generator Control Panel — E: Disable (1 turn)`.

When multiple interactables are adjacent, pressing E opens a compact selection list instead of choosing one arbitrarily.

## 16.6 Targeting UX

Ranged action:

1. Press R.
2. Enter targeting mode.
3. Highlight visible valid targets.
4. Show target name, current HP if known, distance and line-of-sight state.
5. Confirm target.
6. If invalid, show the reason and do not consume a turn or charge.
7. On valid confirmation, resolve the action and exit targeting mode.

Arcane Pulse uses the same flow, with its range and cooldown displayed.

## 16.7 Enemy intent UX

- Regular enemies show simple state: approaching, aiming, retreating or preparing a special.
- Boss and Sentinel telegraphs mark exact threatened cells.
- Use a shape/pattern and icon as well as colour.
- The combat log explains the intent in one sentence.

## 16.8 Laboratory UX

- Left: secured sample list and quantity.
- Centre: two input slots.
- Right: known recipe result or neutral unknown-result panel.
- Bottom: Run Experiment, input consumption summary and confirmation.
- A valid new experiment reveals the result before final confirmation.
- Invalid combinations return samples and record the attempt.

## 16.9 Gym UX

- Current maximum HP.
- Upgrade card.
- Before → after comparison.
- Cost.
- Purchase confirmation.
- If already purchased, show `Completed`.

## 16.10 Library UX

- Recovered texts listed on left.
- Selected text details in centre.
- Decode state and action on right.
- Result spell preview after deciphering.

## 16.11 Inventory UX

Tabs:

- Equipment.
- Samples.
- Salvage and resources.
- Knowledge / documents.

Show secured sample quantities separately from transient run items if any are introduced later. The prototype does not require weight capacity.

## 16.12 Expedition Summary UX

Display:

- Outcome: extracted or died.
- Rooms visited.
- Enemies defeated.
- Boss result.
- Samples secured.
- Credits banked or lost.
- New discoveries.
- Button: Return to Headquarters.

## 16.13 Accessibility and comfort

- UI scale and text scale options.
- Rebindable controls.
- Colour states paired with icon/shape/pattern.
- Optional post-processing toggles for grain, scanlines and chromatic aberration.
- Reduced screen shake and reduced animation settings.
- No prolonged full-screen flashing.
- UI font remains readable; distressed typography is reserved for title and decorative headings.

---

# 17. Art, lighting and sound implementation notes

## 17.1 Visual target

Dark, hand-dithered pixel art with illustrated environmental sprites, heavy outlines, deep shadows, textured surfaces and restrained colour accents. The visual style should resemble an illustrated, aged display without copying any one game's assets.

## 17.2 Required sprite groups

### Ground and architecture

- Floor variations: wood, stone, concrete, metal grate.
- Separate floor decals: stains, cracks, papers, debris, fungal growth.
- Walls: straight sections, corners, top/cap, wall face and shadow pieces.
- Doors: closed and open states.
- Corridors and connector transitions.

### Props

- Tables, shelves, cabinets, crates, chairs and storage units.
- Research terminals, control panels, specimen tanks and generator machinery.
- Props must have grid footprint and property data where they affect gameplay.

### Actors

- Player scientist.
- Spore Crawler.
- Security Drone.
- Grafted Sentinel.
- Rooted Custodian.

Prioritize distinct silhouette, idle, movement and action feedback. The turn-based model does not require long real-time animation sets.

### Effects

- Melee impact, ranged impact, Charged status, Arcane Pulse, spore telegraph, spore impact, electric floor activation and actor defeat.

## 17.3 Scene render layers

1. Ground TileMapLayer.
2. Decal TileMapLayer.
3. Static wall / architecture TileMapLayer.
4. Dynamic prop entities.
5. Actors, y-sorted where appropriate.
6. Foreground wall faces / foreground props.
7. Particles and action effects.
8. HUD and menus.

## 17.4 Post-processing order

1. Base pixel-art scene using nearest-neighbour texture filtering.
2. Hand-authored dithering / texture already present in sprites.
3. Lighting and shadows.
4. Restrained colour grading.
5. Subtle vignette.
6. Very light film grain.
7. Optional subtle chromatic aberration.
8. Optional very faint scanlines.

Do not rely on shaders to create the whole art style. The scene should still look good with post-processing disabled. Gameplay UI and grid readability take priority over visual distortion.

## 17.5 Audio

- Ambient: low mechanical hum, distant ventilation and subtle organic ambience.
- Combat: short cues for hit, blocked action, enemy intent, ability activation and enemy defeat.
- Interaction: restrained open/search/activate sounds.
- UI: subtle clicks and confirmation sounds.
- Boss: tension layer that does not mask attack warnings.

---

# 18. Godot project architecture

## 18.1 Engine baseline

Use Godot 4.6 as the baseline for this specification, or another compatible Godot 4.x release selected at project start. Use `TileMapLayer` nodes for separate tile layers. Check the official documentation for the exact editor version before using version-specific APIs.

## 18.2 Architecture principles

- Separate simulation from presentation.
- GridService is the authority for grid coordinates, occupancy and spatial queries.
- TurnManager is the sole authority for advancing turns.
- CombatResolver owns damage and status resolution.
- World entities expose data and interaction capabilities; they do not directly advance turns.
- UI listens to signals and does not own game rules.
- Static definitions are custom Resources.
- Runtime state belongs to scene instances or state objects, not shared Resource assets.
- Keep global singletons limited to persistent campaign state, save/load and scene routing.

## 18.3 Suggested project folders

```text
res://
  scenes/
    main/Main.tscn
    headquarters/Headquarters.tscn
    dungeon/Dungeon.tscn
    dungeon/rooms/
      EntryRoom.tscn
      StorageRoom.tscn
      IncubationRoom.tscn
      ResearchRoom.tscn
      GeneratorRoom.tscn
      CheckpointRoom.tscn
      VaultRoom.tscn
      CentralChamber.tscn
    actors/
      Player.tscn
      Enemy.tscn
      Boss.tscn
    world/
      WorldProp.tscn
      Container.tscn
      Door.tscn
      Terminal.tscn
      Pickup.tscn
    ui/
      MainMenu.tscn
      DungeonHUD.tscn
      TargetPanel.tscn
      InteractionPrompt.tscn
      InventoryPanel.tscn
      ResearchPanel.tscn
      ExpeditionSummary.tscn
  scripts/
    core/
      TurnManager.gd
      GridService.gd
      DungeonController.gd
      RunController.gd
      CampaignState.gd
      SaveManager.gd
    actors/
      Actor.gd
      PlayerController.gd
      EnemyAI.gd
    world/
      WorldEntity.gd
      InteractionResolver.gd
      HazardSystem.gd
    systems/
      CombatResolver.gd
      InventorySystem.gd
      ResearchSystem.gd
      StatusSystem.gd
    ui/
      HUDController.gd
  data/
    actors/
    objects/
    items/
    abilities/
    statuses/
    recipes/
    rooms/
  art/
    tilesets/
    characters/
    props/
    effects/
    ui/
  audio/
  shaders/
  themes/
```

## 18.4 Main scene tree

```text
Main (Node)
├── WorldRoot (Node2D)
│   └── ActiveScene (Headquarters or Dungeon)
└── UIRoot (CanvasLayer)
    ├── ScreenLayer
    └── ToastLayer
```

## 18.5 Dungeon scene tree

```text
Dungeon (Node2D)
├── WorldGrid (Node2D)
│   ├── GroundLayer (TileMapLayer)
│   ├── DecalLayer (TileMapLayer)
│   ├── WallLayer (TileMapLayer)
│   ├── HazardLayer (TileMapLayer)
│   ├── PropRoot (Node2D)
│   ├── ActorRoot (Node2D)
│   └── ForegroundRoot (Node2D)
├── Camera2D
├── GridService (Node)
├── TurnManager (Node)
├── InteractionResolver (Node)
├── CombatResolver (Node)
├── HazardSystem (Node)
├── DungeonController (Node)
└── DungeonHUD (CanvasLayer)
```

The room scenes may be instanced into one connected world coordinate space, or loaded one at a time with door transitions. For the first prototype, choose the implementation that makes connector handling and state persistence easiest. The logical room graph must remain independent of this visual-loading decision.

## 18.6 Core script responsibilities

| Script / node | Owns | Must not own |
|---|---|---|
| TurnManager | Action validation entry point, turn sequence, enemy phase, environment phase, cooldown ticks | UI layout or sprite drawing |
| GridService | Cell/world conversion, occupancy, walkability, line of sight, neighbors, path query | Actor stats or item definitions |
| DungeonController | Room graph, room loading, spawn points, exits and expedition flow | Damage formulas |
| PlayerController | Convert user inputs into action requests | Advancing enemies directly |
| EnemyAI | Choose an enemy's next legal action | HUD updates or direct UI references |
| CombatResolver | Damage, defeat, status application and combat result events | UI node paths |
| InteractionResolver | Validate and resolve shared interaction verbs | Turn advancement outside TurnManager |
| HazardSystem | Evaluate active hazard cells and apply effects | Player input or UI layout |
| ResearchSystem | Recipe matching, input consumption, permanent unlock result | Dungeon combat |
| InventorySystem | Item quantities, pickups, secured samples and equipment state | Turn sequencing |
| CampaignState | Persistent credits, samples, unlocks, loadout and upgrades | Temporary animation state |
| SaveManager | Serialize and load campaign data | Game rules and UI presentation |

## 18.7 Autoloads

Recommended autoloads:

- `CampaignState`: persistent research, secured sample counts, recipes, abilities, mutation, equipment, credits and upgrades.
- `SaveManager`: versioned save/load and settings.
- `SceneRouter`: optional scene transition helper.

TurnManager must belong to the active Dungeon scene, not be an autoload.

---

# 19. Data resources and runtime state

## 19.1 General rule

Use custom `Resource` files for static content definitions that designers adjust in the Inspector. Do not store live HP, remaining cooldown or searched state in shared definition Resources. Runtime state belongs to the instance.

## 19.2 `WorldEntityData`

Suggested fields:

```gdscript
class_name WorldEntityData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var entity_type: StringName
@export var material_tags: Array[StringName] = []
@export var property_tags: Array[StringName] = []
@export var footprint: Vector2i = Vector2i.ONE
@export var blocks_movement: bool = false
@export var blocks_sight: bool = false
@export var blocks_projectiles: bool = false
@export var pushable: bool = false
@export var conductive: bool = false
@export var transparent: bool = false
@export var interaction_ids: Array[StringName] = []
@export var sprite: Texture2D
```

Additional fields may be added as required, but avoid turning the Resource into a collection of untyped arbitrary flags. Prefer explicit fields for properties that affect shared systems.

## 19.3 `WorldEntityState`

Runtime state should hold:

- `entity_id`
- `definition_id`
- `grid_cells`
- `is_open`
- `is_searched`
- `is_active`
- `is_collected`
- `current_hp` if applicable
- `contained_items`
- `status_effects`
- `spawn_order`

## 19.4 `ActorData`

Fields:

- `id`, `display_name`, `sprite`
- `max_hp`
- `base_melee_damage`
- `ranged_damage`, `ranged_range` where applicable
- `movement_profile`
- `sight_range`
- `material_tags`, `property_tags`
- `electric_hazard_damage`
- `behaviour_id`
- `drop_table_id`

## 19.5 `ItemData`

Fields:

- `id`, `display_name`, `description`, `icon`
- `category` (sample, salvage, equipment, document, consumable)
- `sample_family` where applicable
- `stack_limit`
- `credit_value` where applicable
- `is_persistent_when_collected`
- `recipe_tags`
- `equipment_slot` and stat modifiers where applicable

## 19.6 `AbilityData`

Fields:

- `id`, `display_name`, `description`, `icon`
- `target_type`
- `range`
- `base_damage`
- `damage_type`
- `cooldown_turns`
- `unlock_condition_id`
- `effect_ids`

## 19.7 `StatusData`

Fields:

- `id`, `display_name`, `description`, `icon`
- `duration_turns`
- `stacking_rule`
- `end_of_turn_effect_id`
- `visual_effect_id`

## 19.8 `RecipeData`

Fields:

- `id`, `display_name`, `description`
- `input_item_ids` and required quantities
- `result_unlock_id`
- `consume_inputs_on_success`
- `discovery_message`
- `is_repeatable` (false for prototype discoveries)

## 19.9 `RoomData`

Fields:

- `id`, `scene`, `room_size`
- `connector_positions`
- `spawn_markers`
- `interactable_markers`
- `loot_markers`
- `hazard_markers`
- `room_tags`

---

# 20. Signals and event flow

Recommended signals:

| Signal | Emitted by | Listeners |
|---|---|---|
| `action_requested(action_data)` | PlayerController | TurnManager |
| `action_resolved(result)` | TurnManager | HUD, log, animation controller |
| `turn_started(turn_index)` | TurnManager | EnemyAI, HUD |
| `turn_completed(turn_index)` | TurnManager | HUD, save checkpoint logic |
| `actor_health_changed(actor_id, old_hp, new_hp)` | CombatResolver | Actor UI, HUD, log |
| `actor_defeated(actor_id, killer_id, drops)` | CombatResolver | InventorySystem, DungeonController, log |
| `entity_state_changed(entity_id, state)` | InteractionResolver | WorldEntity view, HUD |
| `sample_secured(item_id, quantity)` | InventorySystem | CampaignState, toast, notebook |
| `discovery_unlocked(discovery_id)` | ResearchSystem | CampaignState, toast, Notebook |
| `boss_defeated(boss_id)` | CombatResolver | DungeonController, objective UI |
| `run_ended(outcome)` | RunController | Expedition Summary, SceneRouter |

The HUD should react to events instead of polling every node every frame.

---

# 21. Save data

## 21.1 Save payload

Save stable campaign data only:

```json
{
  "save_version": 1,
  "campaign_credits": 0,
  "secured_samples": {},
  "secured_resources": {},
  "unlocked_recipes": [],
  "unlocked_abilities": [],
  "unlocked_mutations": [],
  "installed_mutation": "",
  "crafted_items": [],
  "permanent_upgrades": [],
  "discovered_entities": [],
  "archive_tablets": [],
  "headquarters_loadout": {},
  "settings": {}
}
```

## 21.2 Save rules

- Save after returning to Headquarters and after permanent unlocks or purchases.
- Save when a sample is secured if practical; otherwise save at the next safe state transition.
- Do not save active enemy turns or transient animation state.
- Use a versioned structure.
- Keep a developer reset option for testing.
- Write to a temporary save file and replace the prior save after a successful write where practical.

---

# 22. Implementation milestones

## M1 — Grid foundation

Build:
- Test room with floor and walls.
- Player grid coordinate and visual movement.
- GridService occupancy.
- Wall collision and invalid movement feedback.

Exit criteria:
- Player moves exactly one cell per valid action.
- Invalid movement consumes no turn.
- Visual position always matches logical grid position.

## M2 — Turn system and basic combat

Build:
- TurnManager state machine.
- Bump-to-melee.
- Pulse Tool targeting.
- HP and defeat.
- One Spore Crawler AI.
- Combat log.

Exit criteria:
- Every valid player world action causes exactly one enemy phase.
- Every enemy acts at most once per enemy phase.
- Bump attack does not move the player into the enemy cell.
- Invalid ranged actions consume neither turn nor charge.

## M3 — Entity properties and interaction framework

Build:
- WorldEntityData and runtime state.
- Inspect panel for all gameplay entities.
- Door open/close.
- Container search.
- Pushable crate.
- Glass tank transparency.
- Shared interaction resolver.

Exit criteria:
- All gameplay-relevant props can be inspected.
- Interactions are derived from properties and state.
- Pushing changes occupancy and line-of-sight correctly.
- Glass blocks movement but not sight/projectiles.

## M4 — First dungeon and emergent hazard

Build:
- Eight room templates and connectors.
- Fixed room graph.
- Security Drone and Grafted Sentinel.
- Generator hazard and control panel.
- Loot and sample pickups.

Exit criteria:
- Main route is connected and no door is soft-locked.
- Enemies respect walls and object occupancy.
- Drone can be affected by the Generator hazard.
- Control Panel disables all linked hazard cells.

## M5 — Persistence and headquarters

Build:
- Secured sample inventory.
- Credits and death loss.
- Expedition Summary.
- Campaign save/load.
- Headquarters scene and station navigation.

Exit criteria:
- Samples survive death.
- Unbanked credits are lost on death and retained after extraction.
- Campaign unlocks survive reload.

## M6 — Laboratory, mutation, crafting and Gym

Build:
- Two-slot experiment interface.
- Recipe matching and notebook.
- Conductive Graft installation.
- Resonance Implement blueprint and crafting.
- Conditioning I purchase.

Exit criteria:
- Both recipes resolve deterministically.
- Failed pairings consume no samples.
- Conductive Graft changes bump attacks and electric hazard damage.
- Crafted item changes the close-range damage value.

## M7 — Boss and Library

Build:
- Rooted Custodian state machine.
- Three telegraphed attacks and recovery.
- Archive Tablet drop and persistence.
- Library decipher interaction.
- Arcane Pulse and Charged synergy.

Exit criteria:
- Player can read telegraphs and move out of marked cells.
- Boss defeat produces the correct drops.
- Deciphering unlocks Arcane Pulse.
- Arcane Pulse consumes Charged and applies the correct bonus.

## M8 — Presentation and usability pass

Build:
- Final compact HUD layout.
- Interaction prompts and target previews.
- Lighting, art, sound and optional post-processing.
- Accessibility toggles.

Exit criteria:
- All core information remains readable.
- No optional shader effect hides a grid cell, hazard or target.
- Reduced-effect settings work independently.

---

# 23. Acceptance test checklist

## Grid and turns

- [ ] A valid move advances exactly one cell and one world turn.
- [ ] Bumping an adjacent hostile performs melee and leaves the player in place.
- [ ] Bumping a wall does not advance time.
- [ ] Inspect does not advance time.
- [ ] Inventory and ordinary menus pause the world.
- [ ] One valid player action produces one enemy phase.
- [ ] Enemies resolve in stable order.
- [ ] Player death stops the current turn immediately.

## Entity properties and emergent interactions

- [ ] Every gameplay-relevant entity can be inspected.
- [ ] Interaction prompts show only actions supported by the entity's properties and current state.
- [ ] A closed door blocks movement and sight; an open door does not.
- [ ] A glass specimen tank blocks movement but not sight/projectiles.
- [ ] A pushable crate moves one cell when a valid push is requested.
- [ ] A pushable crate cannot move into an occupied or blocked cell.
- [ ] A pushed crate blocks the correct movement and projectile cells.
- [ ] A ranged action is blocked by solid props and opaque walls.
- [ ] Electrical hazard damages actors according to their defined properties.
- [ ] Disabling the Generator turns off all linked hazard cells.
- [ ] A Drone can be lured onto an active hazard and take damage.
- [ ] Conductive Graft applies Charged to a melee target.
- [ ] Arcane Pulse deals the correct bonus to a Charged target and consumes the status.

## Combat and enemies

- [ ] Pulse Tool requires range, line of sight and a remaining charge.
- [ ] Invalid ranged attempts consume no charge and no turn.
- [ ] Spore Crawler approaches and attacks when adjacent.
- [ ] Security Drone respects line of sight and attempts to maintain distance.
- [ ] Grafted Sentinel telegraphs before Spore Burst resolves.
- [ ] Boss telegraphs all threatened cells before each attack.
- [ ] Boss recovery lasts one boss activation.
- [ ] Boss defeat produces Core Specimen and Archive Tablet exactly once per campaign.

## Progression and persistence

- [ ] Fungal Tissue, Drone Processor and Hybrid Sample can be secured.
- [ ] Secured samples remain after death.
- [ ] Credits are banked after extraction and lost on death.
- [ ] Bioelectric Interface Study consumes one of each input only on successful first discovery.
- [ ] Unknown pairings do not consume samples.
- [ ] Conductive Graft persists after death and save/load.
- [ ] Resonance blueprint unlocks from its exact pairing.
- [ ] Resonance Implement requires 2 Mechanical Salvage and 10 Credits.
- [ ] Conditioning I costs 25 Credits and raises max HP from 24 to 28.
- [ ] Archive Tablet can be deciphered in Library.
- [ ] Arcane Pulse unlock persists after save/load.

## UI and accessibility

- [ ] HUD shows HP, target, equipment charges, spell state and recent log.
- [ ] Target preview shows range and line of sight.
- [ ] Interaction prompt displays action name and turn cost.
- [ ] Boss telegraphs do not rely on colour alone.
- [ ] Text remains readable over the art.
- [ ] Grain, scanlines and chromatic aberration can be disabled independently.
- [ ] UI/text scale and reduced animation options work.

---

# 24. Developer rules and guardrails

1. Do not add new buttons when a passive effect or contextual interaction can achieve the same result.
2. Do not make every object a one-off scripted exception. Use shared properties and interaction rules.
3. Do not add a property unless at least one current or planned system can use it.
4. Do not build general procgen before the fixed dungeon is fun and stable.
5. Do not add more than one new active spell, one passive mutation and one craftable equipment item in this prototype.
6. Do not make failed recipe experiments randomly consume rare samples.
7. Do not make inspection consume a turn.
8. Do not let invalid actions advance the world.
9. Do not let visual effects obscure the grid, target markers or hazards.
10. Keep content definitions in Resources or data files so balance changes do not require rewriting core logic.
11. Keep simulation deterministic for the same action sequence and random seed wherever practical.
12. When adding a world object, ask: what does it block, what is it made of, what can be done with it, and which shared rules can affect it?

---

# 25. Definition of done

The Specimen Zero prototype is complete when a player can enter the Mycelium Annex, understand turn-based combat without a tutorial wall, inspect and interact with meaningful world entities, exploit at least one emergent environmental interaction, defeat the Rooted Custodian, return with discoveries, conduct research, install a mutation, craft one item, decipher one magical text, and begin another expedition with a meaningfully different set of options.

The prototype is not complete merely because the dungeon can be traversed or the boss can be defeated. The research loop and the systemic world must both be demonstrably fun.

---

# 26. Official Godot references

Use documentation matching the project's installed Godot version. The following official pages support the architectural choices in this specification:

- [TileMapLayer class reference — Godot 4.6](https://docs.godotengine.org/en/4.6/classes/class_tilemaplayer.html)
- [Using TileSets — Godot stable documentation](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilesets.html)
- [TileSet class reference — Godot stable documentation](https://docs.godotengine.org/en/stable/classes/class_tileset.html)
- [Resource class reference — Godot stable documentation](https://docs.godotengine.org/en/stable/classes/class_resource.html)
- [Using signals — Godot stable documentation](https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html)

---

**End of Prototype Implementation Specification v0.1**
