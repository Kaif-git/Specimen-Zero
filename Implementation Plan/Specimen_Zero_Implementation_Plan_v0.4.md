# SPECIMEN ZERO
## Detailed Implementation Plan — v0.4: Emergent World Simulation

**Document type:** Prototype implementation plan / engineering handoff  
**Project:** Specimen Zero  
**Target engine:** Use the Godot version already configured in the project; do not upgrade the engine as part of this pass.  
**Game format:** Single-player, turn-based, top-down, grid-based science-fantasy roguelite  
**Primary dungeon:** The Mycelium Annex  
**Status:** Proposed implementation pass following v0.3  
**Companion documents:** `Specimen_Zero_Prototype_GDD_v0.1.docx`, `Specimen_Zero_Prototype_Implementation_Spec_v0.1.md`, `Specimen_Zero_Implementation_Plan_v0.2.md`, and `Specimen_Zero_Implementation_Plan_v0.3.md`  
**Purpose:** Extend the property-driven world foundation into a bounded, deterministic, turn-based environmental simulation. Make liquids, gases, fire, heat, cold, electricity, materials, destructible objects and actors interact through shared rules rather than bespoke room scripts.

---

# 0. Executive brief

## 0.1 What v0.4 must accomplish

v0.2 expanded combat and dungeon variety. v0.3 made the Laboratory and research loop meaningfully useful. v0.4 now makes the dungeon itself more systemic.

The goal is to move from a world where objects mostly provide cover, collision or a single interaction, to a world where gameplay-relevant entities have properties that matter across multiple systems. A metal cabinet should be conductive because it is made of metal, not because it has a special cabinet script. A water spill should conduct an electrical pulse because the liquid has conductive properties, not because the room designer placed a special electric-water tile. A flammable growth should burn because the material rules say it can ignite, not because the current room has a hand-authored fire event.

The player should be able to create situations the designer did not individually script, while those situations still follow predictable rules.

v0.4 adds five connected simulation families:

1. **Liquids:** water and coolant, pooling, limited source flow, wet actors, extinguishing and freezing.
2. **Gases:** spores, smoke and volatile vapour, bounded spread, dissipation, visibility and status effects.
3. **Fire and heat:** ignition, burning, damage, spread to flammable entities, smoke production and extinguishing.
4. **Cold and freezing:** cold fields, chilled actors, freezing liquid into ice, thawing and slippery-surface interactions.
5. **Electricity:** extend the v0.2 conductive hazard system so electrical effects can propagate through connected conductive materials, metal entities and liquid water.

These systems use shared material profiles, field definitions, reaction rules and the existing authoritative turn manager. They must work for both the player and enemies. They must not become a real-world physics or chemistry simulator.

## 0.2 Player-facing promise

The desired player thought is:

> “That floor is flooded. The generator is still live. I can draw the drone onto the wet tiles, or shut the breaker first. There is also a spore vent nearby, and I might be able to use the heat source to clear the cloud.”

The world provides consistent properties and consequences. The player discovers and combines them.

## 0.3 Scope boundary

This is a deliberately bounded simulation pass. Use grid cells, discrete intensity/density levels, limited propagation budgets and clear turn updates. No continuous physics, fluid volume solver, molecular chemistry, rigid-body simulation or free-form chemical crafting.

The implementation should prefer:

- data-driven material and field definitions;
- discrete per-cell state;
- deterministic propagation order;
- small authored reaction rules;
- generic damage/status/property resolution;
- bounded active field counts and lifetimes;
- explicit player feedback and inspectable outcomes;
- automated tests for combinations.

## 0.4 Preconditions and implementation agent instructions

Before editing:

1. Create a source-control branch or complete project backup from the finished v0.3 state.
2. Run the full v0.2 and v0.3 test suites and record the baseline.
3. Inspect the actual `GridService`, `WorldEntity`, `WorldEntityData`, `WorldEntityState`, `TurnManager`, `EnvironmentSystem` or `HazardSystem`, `CombatResolver`, `InteractionResolver`, `EnemyAI`, `CampaignState`, `SaveManager`, `ResearchSystem`, `ContentRegistry` and dungeon room data.
4. Preserve the current canonical IDs, sample definitions, recipe IDs, save fields, enemy IDs and room graph. Do not rename a live ID to match this document.
5. Do not silently change v0.2 weapon, ability, healing, enemy or room balance. v0.4 is not a combat rebalance pass.
6. Do not rewrite the v0.3 Laboratory or research resolver. Environmental discoveries may use v0.3's known-property display, but new simulation rules are not lab recipes unless explicitly stated.
7. Implement and test one simulation family at a time. Keep each family independently disableable in debug builds.
8. If the current project code differs from the architecture described here, adapt the responsibilities to the current code while preserving the behavioural contracts.
9. Do not add content-specific branches such as `if entity.id == "coolant_pipe"` inside the simulation resolver. Content IDs may identify Resources, but shared systems must respond to their properties/capabilities.
10. Do not implement all planned systems in one large untested script. Use small systems with explicit contracts and a bounded set of `.tres` definitions.

---

# 1. Design pillars and locked continuity

## 1.1 Core design pillar

**Gameplay-relevant things have properties, and shared rules use those properties.**

This principle applies to actors, terrain, liquids, gases, props, doors, hazards, projectiles and devices. It does not mean every decorative stain or background pixel needs an interaction button. Decorative art may remain non-simulated. Anything that can materially change a player's tactical decision must have a coherent data definition and participate in applicable shared systems.

## 1.2 What v0.4 inherits unchanged

| Area | v0.4 continuity rule |
|---|---|
| Camera and map | Top-down 2D, cardinal grid, room-and-corridor dungeon. No side-scrolling or isometric conversion. |
| Time | Turn-based. All world-changing player actions resolve through one `TurnManager`. |
| Basic combat | Bump-to-melee and separate firearm targeting remain. |
| Active abilities | Repulsor Burst, Overclock Strike and unlocked Arcane Pulse remain as defined in v0.2. |
| Defense | No Guard, Block, Brace, parry stance or universal damage-reduction action. |
| Survival | Finite Field Medkits during expeditions; automatic full HP recovery at Headquarters after death/extraction. |
| Equipment | Modular Head/Torso/Arm/Leg slots and current owned modules remain. |
| Ammunition | Finite magazines, reserve ammo, reloads, HQ stock and field resupply remain. |
| Dungeon | Mycelium Annex route graph, biological/mechanical branches, Research Hub, Field Requisition room, optional area, boss and extraction remain. |
| Enemies | v0.2 archetypes and their AI roles remain. v0.4 adds environmental awareness and interactions without replacing their core roles. |
| Research | v0.3 catalogue, survey, characterization, protocols, experiments, notebook, fabrication and existing recipe IDs remain. |
| Magic | Archive Tablet and Arcane Pulse remain on the Library path. Lab systems do not replace language/text discovery. |
| Persistence | Secured specimens, research discoveries, blueprints, modules and HQ stock follow existing save rules. |

## 1.3 v0.4 is not

Do not implement:

- real fluid dynamics or gravity simulation;
- continuous temperature/pressure simulation;
- hundreds of chemical compounds or a free-form alchemy system;
- a general-purpose elemental reaction engine that can invent arbitrary reactions;
- persistent fire that can destroy the entire procedural dungeon;
- unlimited gas/liquid spread across the full map;
- permanent world destruction between separate expeditions;
- complex wind, buoyancy, smoke volume or gas pressure calculations;
- a second dungeon, new boss or major campaign chapter;
- a new hunger/thirst/oxygen/temperature survival meter for the player;
- random damage or accuracy systems;
- a new combat stance or defence action;
- per-pixel simulation or physics-body collision for map entities;
- content-specific `if id == ...` logic inside core environmental systems.

---

# 2. Simulation model

## 2.1 World layers

Each grid cell is composed of separate logical layers. Do not bake liquids, gas, fire or electricity into the floor tile sprite.

| Layer | Contains | Example |
|---|---|---|
| Base terrain | Floor/wall/terrain material and walkability | Concrete floor, stone wall, metal grate |
| Fixture/entity occupancy | Actors and props with footprints/capabilities | Scientist, drone, cabinet, glass tank |
| Liquid overlay | One liquid type and a discrete depth | Water depth 2, coolant depth 1 |
| Gas overlay | One or more bounded gas entries with density/lifetime | Spore density 2, smoke density 1 |
| Thermal state | Discrete temperature level / local source | Neutral, warm, hot, cold |
| Fire state | Burning intensity and remaining lifetime | Flame intensity 2, 3 turns left |
| Electrical state | Charge pulse/source marker and remaining active duration | Live conduit pulse |
| Temporary surface state | Ice, char, wetness, residue or similar derived state | Frozen water surface |

The simulation uses the grid as its source of truth. Sprites and particles only visualize state changes.

## 2.2 Cell field state

Use one per-cell runtime structure (or equivalent) rather than scattering independent dictionaries across unrelated systems.

Suggested conceptual fields:

```gdscript
class_name CellFieldState
extends RefCounted

var liquid_id: StringName = &""
var liquid_depth: int = 0 # 0..3
var liquid_source_id: StringName = &""
var liquid_flow_direction: Vector2i = Vector2i.ZERO

var gases: Dictionary = {} # gas_id -> GasCellEntry
var temperature_level: int = 0 # -2..+2
var heat_source_turns: int = 0
var cold_source_turns: int = 0

var fire_intensity: int = 0 # 0..3
var fire_turns_remaining: int = 0
var electric_charge_turns: int = 0

var surface_state: StringName = &"" # e.g. ice, charred, wet
var surface_turns_remaining: int = 0
```

Adapt this to the project's current typed GDScript style. Avoid using unvalidated arbitrary dictionaries if the project already uses custom `Resource`/state classes.

Rules:

- `liquid_depth == 0` means no liquid; `liquid_id` must be empty.
- A cell contains at most one primary liquid type in v0.4. Mixing water and coolant resolves through an authored reaction rule; do not create a multi-liquid mixture model.
- A cell may contain up to two gas types at once. If a third would be added, merge with a compatible type or reject the lower-priority gas according to explicit `GasData` rules; do not silently grow an unbounded array.
- Temperature is discrete, not a float. `-2` is very cold, `0` neutral, `+2` very hot.
- Fire and electric charge are separate field states; a cell can carry other states subject to the reaction rules.
- All timers advance in completed world turns, not real-time seconds.

## 2.3 Active-cell optimization

Do not scan every cell in every room each turn if the map grows. Maintain an active-cell set for cells containing a source, liquid flow, gas, fire, thermal state, electric charge or temporary surface effect.

After a cell becomes inactive, remove it from the active set. Rebuild or validate the active set after loading a save.

v0.4 map scale is small, but this data structure prevents a future full-map loop from becoming an unnecessary per-turn cost.

## 2.4 Shared rule execution

The environmental systems must read:

- material tags and numeric material response values;
- entity property tags and capabilities;
- field type and intensity/density;
- actor resistances and vulnerabilities;
- current cell occupancy and neighbouring cells;
- runtime state of devices/doors/containers;
- existing statuses.

They must not read the name of a specific room or special-case an enemy ID to decide whether it burns, gets wet, freezes or conducts electricity.

---

# 3. Turn resolution and environment phase

## 3.1 One environmental update per world turn

The existing v0.2 turn manager is authoritative. v0.4 must integrate into its current `ENVIRONMENT_PHASE`; it must not add a second turn clock.

For every valid player action:

1. Validate and resolve player action.
2. Resolve immediate action effects and defeat checks.
3. Resolve enemy actions in stable order.
4. Resolve active environment sources and propagation.
5. Resolve environmental reactions.
6. Apply field effects to actors and destructible props.
7. Tick statuses/cooldowns according to existing duration rules.
8. Increment world turn and refresh presentation.

The exact call names can follow the project, but the order must be documented and tested.

## 3.2 Environment sub-pass order

Within `EnvironmentSystem.advance_world_turn()` use this order:

1. **Source emission:** active vents, leaks, generators, burners and cold units emit/update fields.
2. **Snapshot:** copy relevant active-cell states so propagation results do not depend on Dictionary iteration order.
3. **Liquid flow:** move or expand eligible liquid according to its source/flow rule.
4. **Gas propagation:** spread/dissipate gas using the previous snapshot.
5. **Thermal update:** sources apply heat/cold; unpowered thermal cells move one step towards neutral.
6. **Reaction pass:** evaluate water/fire, coolant/water, heat/gas, electricity/conductive paths, and authored interactions.
7. **Field damage/status pass:** apply each active field's effect once per affected actor/prop per world turn.
8. **Lifetime/decay pass:** decrement durations and remove expired fields.
9. **Spatial cache update:** refresh occupancy, field lookup, LOS/projectile queries and map overlay signals where needed.

Propagation and reactions use a snapshot and commit a mutation batch. Do not let a newly spread field recursively spread multiple times in the same environment phase.

## 3.3 Deterministic ordering

- Sort active grid coordinates by row (y), then column (x), before propagation.
- Sort entity targets by stable `entity_id`.
- Use a documented cardinal neighbour order: north, east, south, west.
- If a rule has multiple possible destinations, use priority fields and then the cardinal order as tie-breaker.
- If the project uses seeded randomness for a spread chance, derive it from the run seed, world turn, source ID and cell coordinate. Do not use non-reproducible global randomness.
- Identical seed + identical action sequence must produce identical field states.

## 3.4 Effects applied once

An actor occupying multiple affected cells or connected to a field through multiple paths must not take duplicate damage from the same source during one environment phase. Maintain a per-phase set of `(source_instance_id, target_entity_id, effect_id)` resolutions.

Different independent sources may affect the same actor, but each is resolved once according to its source identity.

## 3.5 Turn costs

Environmental changes occur after every valid world action, including movement, shooting, reloading, ability use, medicine, push and wait. Inspect, inventory, map, catalogue, laboratory, notebook and other safe Headquarters UI actions remain free and do not advance a dungeon turn.

---

# 4. Material and property system

## 4.1 MaterialData Resource

Create or extend a material Resource. Materials define broad response characteristics; individual entities can override only when a specific object is intentionally composite or specially treated.

Suggested fields:

```gdscript
class_name MaterialData
extends Resource

@export var id: StringName
@export var display_name: String
@export var tags: Array[StringName] = []
@export_range(0.0, 1.0) var conductivity: float = 0.0
@export_range(0.0, 1.0) var flammability: float = 0.0
@export_range(0.0, 1.0) var absorbency: float = 0.0
@export_range(0.0, 1.0) var heat_retention: float = 0.0
@export var thermal_resistance: int = 0
@export var impact_resistance: int = 0
@export var supports_ice: bool = false
@export var blocks_liquid: bool = false
@export var blocks_gas: bool = false
```

Use typed tags for categorical traits and simple numeric values only where a threshold/ranking is needed. Do not add dozens of floating-point physical values.

## 4.2 Initial material profiles

Values below are v0.4 tuning defaults. Use a normalized 0.0–1.0 scale for conductivity and flammability.

| Material | Tags | Conductivity | Flammability | Absorbency | Key behaviour |
|---|---|---:|---:|---:|---|
| Metal | `mechanical`, `conductive`, `heat_conductive` | 1.0 | 0.0 | 0.0 | Relays electricity through connected metal cells/entities; heats quickly. |
| Glass | `transparent`, `brittle`, `non_conductive` | 0.0 | 0.0 | 0.0 | Can block movement while allowing sight/projectiles per entity definition; can break if destructible. |
| Concrete/Stone | `rigid`, `non_flammable` | 0.0 | 0.0 | 0.0 | Blocks movement/projectiles according to terrain/entity definition; does not burn. |
| Wood/Paper | `organic` or `plant_derived`, `flammable`, `absorbent` | 0.0 | 0.8 | 0.4 | Can ignite and burn; may soak shallow water. |
| Living Tissue | `organic`, `flammable`, `absorbent` | 0.1 | 0.5 | 0.7 | May burn, become wet, host spores and receive biological effects. |
| Fungal Growth | `organic`, `flammable`, `spore_compatible`, `absorbent` | 0.2 | 0.6 | 0.9 | Supports spore fields; can burn or become saturated. |
| Rubber/Insulator | `insulating`, `heat_sensitive` | 0.0 | 0.3 | 0.0 | Reduces electrical transmission; can soften/burn under heat. |
| Ceramic | `rigid`, `insulating`, `heat_resistant` | 0.0 | 0.0 | 0.0 | Resists heat and electrical propagation. |
| Water | `liquid`, `conductive`, `wetting` | 0.8 | 0.0 | 1.0 | Conducts electrical pulses; extinguishes fire; makes actors wet. |
| Coolant | `liquid`, `cold_source`, `non_flammable` | 0.0 | 0.0 | 1.0 | Lowers temperature; can freeze standing water. |
| Smoke | `gas`, `sight_obscuring` | 0.0 | 0.0 | 0.0 | Obscures sight at sufficient density; no direct damage by default. |
| Spores | `gas`, `organic`, `status_bearing` | 0.0 | 0.0 | 0.0 | Can apply Spored to susceptible actors. |
| Volatile Vapour | `gas`, `flammable` | 0.0 | 0.0 | 0.0 | Can ignite and cause a short, bounded flash event. |

Do not assume that all metal objects are electrically connected merely because they are both metal. They must be adjacent through the grid or joined by an explicit conductor/connection. Do not assume all transparent objects are projectile-transparent; sight, movement and projectile blocking remain separate properties.

## 4.3 Property tags

Keep the controlled vocabulary small and validate all tags in ContentRegistry.

v0.4 additions:

- `flammable`
- `flammable_gas`
- `conductive`
- `insulating`
- `absorbent`
- `wet`
- `liquid`
- `gas`
- `sight_obscuring`
- `heat_sensitive`
- `heat_resistant`
- `cold_sensitive`
- `cold_resistant`
- `spore_susceptible`
- `push_resistant`
- `brittle`
- `waterproof`
- `gas_permeable`
- `liquid_blocking`

Preserve existing v0.2/v0.3 tags such as `organic`, `mechanical`, `hybrid`, `conductive`, `regenerative`, `spore_bearing`, `volatile`, `computational`, `power_storage`, `mechanical_interface`, `dense`, `impact_resistant`, `anomalous`, `resonant` and `arcane_text`. Avoid duplicate concepts with different spellings.

## 4.4 Actor properties

Actors use properties/tags from their `ActorData` plus current statuses and installed modules. Examples:

- A Security Drone: `mechanical`, `conductive`, `heat_sensitive`, `spore_susceptible` only if the actual design permits it.
- Spore Crawler: `organic`, `absorbent`, `spore_susceptible`, `flammable`.
- Grafted Sentinel: `organic`, `mechanical`, `hybrid`, `conductive`, `spore_susceptible`.
- Player: baseline `organic`; installed modules/mutations may add `insulating`, `conductive` or resistance modifiers.

Do not hard-code the actor ID in field resolution. If a new actor has the relevant property tags, the shared rule must apply.

## 4.5 Composite objects

An object may have several material components (e.g. metal frame + glass panel). For v0.4, support one primary material plus additional component tags/overrides. Do not implement a full multi-material mesh. The entity's data explicitly lists which component properties are exposed to the environment.

---

# 5. Liquid system

## 5.1 Goals

Liquids provide tactical terrain changes and connect the electrical, fire, cold and material systems. They do not need realistic fluid dynamics.

v0.4 implements two liquid types:

1. **Water:** conductive, wetting and fire-extinguishing.
2. **Coolant:** non-conductive, cold-producing and capable of freezing standing water.

No blood simulation, acid pools, fuel liquid or arbitrary chemical mixtures in v0.4. Blood stains remain decals unless explicitly promoted to a gameplay field later.

## 5.2 LiquidData

Required fields:

- `id`, display name and description;
- material/property tags;
- conductivity value;
- whether the liquid wets actors;
- whether it extinguishes fire and at what depth;
- whether it applies a thermal source;
- whether it can freeze/thaw;
- maximum depth (3);
- flow mode (`static`, `source_directional`, `bounded_spread`);
- flow interval and maximum spread radius;
- associated visuals/audio.

## 5.3 Cell depth and visual states

| Depth | Presentation | Gameplay effect |
|---:|---|---|
| 0 | No liquid | None |
| 1 | Thin sheen/puddle | Actor becomes Wet after entering/ending turn here; can conduct electricity through connected wet cells. |
| 2 | Shallow pool | Same Wet effect; forms a clear conductive path. |
| 3 | Deep pool | Same Wet effect; strong visual pool. Still walkable in v0.4 unless underlying terrain blocks movement. |

Do not add swimming, drowning or movement-point costs. The game has no oxygen/hydration meter. Depth is primarily a visual and connectivity signal; it may alter the conductivity response only through data values.

## 5.4 Liquid sources and spills

Three ways to create liquid:

- a leaking source entity emits one depth unit into its configured outlet cell each environment phase;
- a destructible container releases a defined starting depth into its occupied/adjacent floor cells;
- an ability or authored room event can create a bounded spill using the same `create_liquid_field()` API.

A source has a limited active duration or a state-controlled `active` flag. A shut valve stops emission. The liquid already on the floor remains until removed, evaporated by configured heat, absorbed/cleared by a rule, or frozen.

## 5.5 Limited liquid flow

Use a deliberately simple deterministic rule:

- A directional leak emits only along its configured `flow_direction`.
- A `bounded_spread` puddle may expand at most one cell per environment phase, only into walkable cells, only until `max_spread_radius` and `max_cells` are reached.
- A cell can receive at most one depth unit from the same source in one phase.
- Flow uses the snapshot/commit process and cannot flow through a wall or an entity with `blocks_liquid`.
- If several destination cells are equally valid, choose the data-defined priority order, then north/east/south/west.
- No liquid spreads into a different room graph node through a closed door.
- No source may create more than its configured total volume.

This is not fluid dynamics. It is bounded tile-state propagation.

## 5.6 Wet status

When an actor enters or remains on water, apply/refresh `wet` for 2 completed world turns. If an actor is directly hit by a water/coolant spill effect, apply the same status if `wetting=true`.

`wet` is a property/status marker, not periodic damage. It has these consequences:

- the actor is treated as electrically connected to adjacent water/conductive cells;
- electrical damage may receive the configured wet-target bonus;
- a waterproof/insulating property can prevent or reduce the effect according to data;
- UI displays the Wet icon and tooltip.

Do not apply Wet to actors merely because they are standing on decorative blue floor art; only actual liquid fields count.

## 5.7 Water interactions

- Water extinguishes fire on its cell at depth 1 or greater.
- Water cells conduct electrical pulses to connected water cells and adjacent conductive entities according to Section 9.
- Water applies Wet to actors occupying it.
- Heat at level +2 may evaporate one depth unit per environment phase; evaporation produces a small smoke/steam field if the reaction rule specifies it.
- Cold at level -1 or lower freezes water into an Ice surface state according to Section 8.
- Water does not damage actors by itself.

## 5.8 Coolant interactions

- A coolant source creates a Cold field at its cell and may set adjacent cells to temperature -1 according to its radius/strength.
- Coolant does not conduct electricity in v0.4.
- Coolant reduces fire intensity by one on the same cell each environment phase; at depth 2+, extinguishes it immediately.
- Coolant plus water resolves through the freezing rule if temperature threshold is met.
- Coolant does not apply Wet unless its `wetting` property is explicitly true. Default: false.

---

# 6. Gas system

## 6.1 Goals

Gases make room layout, vents, containers and environmental reactions matter. v0.4 includes three gas types:

1. **Spore Cloud:** biological gas that can apply Spored to susceptible actors.
2. **Smoke:** sight-obscuring gas produced by fire and smoke devices.
3. **Volatile Vapour:** flammable gas released by damaged pressure equipment; ignites through authored fire/heat/electrical rules.

No oxygen simulation, breathing meter, wind simulation or multi-gas chemical equilibrium.

## 6.2 GasData

Fields:

- `id`, display name and description;
- tags and affected actor tags;
- `max_density` (1–3);
- `spread_radius` (1–4 Manhattan cells);
- `max_active_cells` (hard cap per source);
- `spread_per_turn` (maximum new cells or density changes per environment phase);
- `dissipation_per_turn` / lifetime;
- `blocks_sight_at_density`;
- `blocks_projectiles` (default false for all v0.4 gases);
- status/effect entries;
- flammability/ignition threshold if applicable;
- sprite/particle/overlay/audio data.

## 6.3 Gas density

| Density | Presentation | Gameplay |
|---:|---|---|
| 0 | Absent | No effect |
| 1 | Wispy | Visual only unless gas definition specifies a low-threshold effect |
| 2 | Noticeable | Applies configured status to susceptible actor once per environment phase; may obscure sight if threshold says 2 |
| 3 | Dense | Full configured effect; blocks sight if configured; visually prominent |

Gas never blocks movement in v0.4. Gas does not block projectiles by default. Smoke may block sight but does not become a physical wall.

## 6.4 Bounded propagation

- Gas is emitted from a source cell and expands by Manhattan distance.
- Spread uses line-of-gas checks: walls, closed doors and `blocks_gas` entities stop propagation; gas-permeable grates/vents allow it.
- At most one Manhattan ring expands per configured interval.
- A source cannot affect more than `max_active_cells` at once.
- Source emission is deterministic and uses active duration/density settings.
- Existing gas density decays by one after its lifetime/decay interval unless replenished by the source.
- When a source is deactivated, existing cloud does not vanish immediately; it dissipates over the configured number of turns.
- Multiple sources may overlap. The same gas type uses the highest density from any source; different gas types may coexist up to the two-type per-cell cap.
- If the cap is reached, apply the `priority` value in GasData, then stable ID order. Log a debug warning when a gas is suppressed by the cap.

## 6.5 Spore Cloud

| Field | v0.4 default |
|---|---:|
| Gas ID | `spore_cloud` (use canonical existing ID if one exists) |
| Max density | 3 |
| Spread radius | 3 cells |
| Max active cells/source | 16 |
| Density threshold for effect | 2 |
| Effect | Apply/refresh `spored` for 2 turns to `spore_susceptible` actors |
| Sight blocking | No |
| Dissipation after source stops | 2 turns |
| Damage | None directly |

Spored retains its current canonical status ID and existing effect values. Do not create a second status named `spored` if one exists already. Existing v0.3 Spore Suppressant continues to remove Spored and apply its resistance effect using the shared status system.

## 6.6 Smoke

| Field | v0.4 default |
|---|---:|
| Gas ID | `smoke` |
| Max density | 3 |
| Spread radius | 2 cells |
| Max active cells/source | 12 |
| Density threshold for sight blocking | 2 |
| Blocks projectiles | No |
| Actor damage | None |
| Dissipation | 2 turns after source stops |

Smoke blocks line of sight at density 2 or 3. It does not block bullets in v0.4. Existing Smoke Canister behaviour from v0.2 must be routed through this gas field system rather than a separate special-case LOS patch.

## 6.7 Volatile Vapour

| Field | v0.4 default |
|---|---:|
| Gas ID | `volatile_vapour` |
| Max density | 3 |
| Spread radius | 2 cells |
| Max active cells/source | 9 |
| Ignition threshold | Density 1+ with a valid ignition event |
| Sight blocking | No |
| Direct damage | None before ignition |
| Ignition outcome | One bounded flash event; remove affected vapour and apply configured thermal damage to actors/flammable props in affected cells |

Ignition must be data-driven: any effect with `ignition` capability may trigger the gas's configured reaction. It is not limited to a specific weapon or room ID. For v0.4, a single flash event may affect only the connected vapour cells belonging to the same source, capped by `max_active_cells`.

## 6.8 Gas sources

Initial source entities:

- Spore Vent: emits Spore Cloud until its valve is closed or its finite source timer ends.
- Damaged Pressure Canister: releases Volatile Vapour when destroyed or opened.
- Fire/overheated object: produces Smoke according to fire data.

Sources have generic capabilities such as `emits_gas`, `openable`, `activatable`, `destructible` and a `gas_output_id`. The environment resolver reads those properties. Do not hard-code `spore_vent` or `pressure_canister` inside GasSystem.

---

# 7. Fire and heat system

## 7.1 Goals

Fire provides a readable danger field and a way to exploit flammable props/gases. v0.4 fire is local, short-lived and bounded. It must not turn every room into an uncontrolled map-wide burn simulation.

## 7.2 FireData

Fields:

- ID/name/description;
- intensity 1–3;
- base thermal damage per environment phase;
- lifetime in completed turns;
- ignition threshold for target material flammability;
- spread radius (1 cell);
- maximum new burning cells per source/turn;
- smoke output density;
- whether it can ignite volatile vapour;
- visual/audio references.

## 7.3 Fire state

| Intensity | Meaning | Default actor damage/turn |
|---:|---|---:|
| 0 | Not burning | 0 |
| 1 | Small flame | 2 thermal |
| 2 | Active flame | 3 thermal |
| 3 | Flash/high flame | 4 thermal for one application, then intensity falls to 2 |

The exact values are initial tuning defaults. Damage is applied through the common damage pipeline so actor and prop resistances/tags matter.

## 7.4 Ignition

A fire/heat/ignition effect can ignite an entity if:

- the entity or its material exposes `flammable`;
- flammability is at or above the configured threshold;
- the material is not protected by `waterproof`, `fire_resistant` or a specific resistance modifier sufficient to prevent ignition;
- the entity is not already burning.

At ignition, set fire intensity/lifetime from the target material and fire rule. Do not create a new fire node every frame. Store it as a runtime field state or a bounded active fire instance.

## 7.5 Fire spread

- Fire may attempt to ignite cardinally adjacent flammable entities/terrain only.
- One burning tile may ignite at most one new adjacent target per environment phase.
- A connected fire source group may create at most 2 new burning cells per environment phase by default.
- `flammability` and a configured spread threshold determine eligibility.
- A seeded deterministic roll may choose among eligible targets; tests must use stable seeds.
- Fire cannot spread through walls, closed doors or non-adjacent rooms.
- Water at depth 1+ extinguishes fire on that cell.
- Coolant reduces fire intensity; coolant depth 2+ extinguishes immediately.
- Stone, concrete, glass, ceramic and metal do not ignite under the default profiles.
- Burning organic/wood/paper props can be destroyed after their integrity reaches zero, leaving a charred non-flammable residue/decal or runtime surface state.

Fire is not persistent between separate expeditions. It is part of the current run state only.

## 7.6 Damage and actor interaction

- Actors on a burning cell receive fire damage once per environment phase.
- Actors adjacent to fire do not take damage unless the FireData explicitly provides a one-cell heat aura; default: no adjacency damage.
- Fire damage can apply `burning` only if that status is configured. In v0.4, use direct per-phase thermal damage and short visual feedback first; add the status only if it improves clarity.
- A fire-resistant or heat-resistant actor uses generic resistance data.
- A burning actor does not spread fire to every cell it walks over in v0.4. Actor-carried fire spread is deferred.

## 7.7 Heat fields

Temperature is an integer from -2 to +2.

| Temperature | State | Default consequence |
|---:|---|---|
| -2 | Severe cold | Freeze standing water; apply Chilled to cold-sensitive actors. |
| -1 | Cold | Contributes to freezing when combined with coolant/source duration. |
| 0 | Neutral | No thermal effect. |
| +1 | Warm | No direct damage; prevents freezing and slows cooling. |
| +2 | Hot | May ignite highly flammable materials and evaporate shallow water; occupants on a hot source cell may take 1 thermal damage if configured. |

Heat sources have a configured radius and number of turns. They raise nearby cells one discrete step towards their target temperature each environment phase. Without a source, the cell moves one level towards neutral after the configured hold time.

Do not implement heat transfer based on real material thermal conductivity beyond the simple `heat_conductive` tag. If adjacent heat-conductive cells connect, heat may spread one level per turn, capped at +2.

## 7.8 Burning and smoke output

Each active fire cell may add one Smoke density unit to its own cell or a neighbouring cell according to FireData. Do not emit smoke every frame; emission is turn-based and bounded by the gas density cap. If smoke reaches density 2, enemy and player LOS queries observe it through the common grid opacity function.

---

# 8. Cold, freezing and ice

## 8.1 Goals

Cold provides a counter to fire, a means of changing water terrain and a small number of status/positioning interactions. It is not a separate temperature survival minigame.

## 8.2 Cold sources

Initial cold sources:

- Coolant leak from a damaged pipe;
- cold-storage unit in the laboratory/containment rooms;
- optional player/environment effect only if already supported by current ability data.

A cold source sets its cell to -2 and adjacent cells to -1 within configured radius. It remains active only while the source is enabled or until its timer expires.

## 8.3 Chilled status

`chilled` is applied to actors occupying temperature -2 cells for a completed environment phase if they have `cold_sensitive` and lack adequate cold resistance.

Prototype effect: reduce the actor's next push resistance by one tier for one turn, minimum normal pushability. It does not reduce the number of actions, disable the actor or create a second turn-economy system. If an actor already has no push resistance, chilled only displays as a cosmetic/status indicator.

If this effect proves too obscure in playtesting, change it to a simple 1-turn movement/attack debuff only in a separately documented balance revision. Do not silently introduce a speed system in v0.4.

## 8.4 Water freezing

When water depth 1+ occupies a cell at temperature -1 or lower for one full environment phase:

- remove the liquid state;
- set surface state to `ice` for 3 completed world turns;
- preserve a trace/visual indicator of water origin for inspection;
- the cell remains walkable if its base terrain was walkable;
- the ice surface is non-conductive by default;
- if heat reaches +1 or higher, the ice begins thawing; at +2 it converts back to water depth 1 after one environment phase.

## 8.5 Slippery push interactions

Ice is not a new movement mode. When an actor is pushed across an ice cell by a push effect:

- the push resolver checks the next cell in the same direction;
- if it is walkable and empty, the target slides one additional cell;
- the effect cannot exceed one additional cell;
- if the next cell is blocked, the target stops on the ice cell;
- actor push resistance still applies before the slide rule.

This makes frozen water tactically useful without adding action-point or momentum systems.

## 8.6 Thawing and reactions

- Heat +2 thaws ice to shallow water.
- Fire extinguishes or is prevented from remaining on frozen cells according to the fire/water rule; do not allow a tile to be simultaneously burning and frozen.
- Coolant does not freeze itself.
- Two liquid types do not blend; the authored coolant+water reaction converts the water surface to ice and removes the coolant from the cell after resolution.

---

# 9. Electricity and conductive networks

## 9.1 Extend the v0.2 system, do not replace it

v0.2 introduces active electrical floor hazards and conductive material tags. v0.4 extends this into connected electrical propagation through water and conductive objects. Existing generator panels, hazard IDs and current mutation/module modifiers must continue to work through the same source/effect interfaces.

## 9.2 ElectricalSourceData

Fields:

- ID/display name;
- base damage;
- pulse interval (completed turns);
- active duration or switch-controlled state;
- propagation range (Manhattan steps);
- maximum affected cells;
- maximum actor targets;
- required connection tags (e.g. `conductive`, `wet`);
- target actor/prop filters;
- status effects (e.g. Charged);
- telegraph/icon/visuals.

## 9.3 Conductive connection rule

A conductive network can propagate from a source to:

- adjacent conductive floor cells;
- adjacent liquid cells whose LiquidData conductivity meets the source threshold;
- adjacent conductive entities occupying connected cells;
- adjacent actors with `wet` when they occupy or touch a connected conductive field.

Connectivity is cardinal only. Diagonal cells do not connect. Opaque walls, non-conductive barriers and disconnected grid cells break the chain. A conductor that blocks movement may still conduct electricity; movement and conductivity are independent.

Use bounded breadth-first search from the source:

- maximum network distance: 6 cardinal steps;
- maximum visited cells: 24;
- maximum actor targets per pulse: 8;
- each actor receives one application per source pulse;
- a connected entity is considered only once even if it occupies multiple cells.

All limits are data-driven with these defaults. If the network exceeds the limit, stop expanding deterministically and display a debug warning; do not process an unbounded map scan.

## 9.4 Damage and Wet interaction

- Base electrical hazard damage: 3.
- Wet actor bonus: +1 damage unless insulated/waterproof modifier overrides.
- Electrical resistance subtracts according to the shared damage pipeline.
- Electrical insulation may stop propagation through an actor but does not necessarily prevent direct damage from an electrical projectile; effect data defines whether damage is direct or network-based.
- Conductive Graft's current effect remains unchanged unless the live project defines otherwise. Its existing `+1 electrical floor hazard damage received` drawback remains in v0.4.
- A successfully affected actor receives/refreshes `charged` for 2 turns if the source's effect definition includes it.
- Arcane Pulse's existing Charged interaction must work through generic status/effect rules, not a v0.4 special case.

## 9.5 Electricity and liquid water

If an electrical source is connected to a water cell:

1. Build the connected conductive network.
2. Include contiguous water cells and conductive entities under the connection rule.
3. Find eligible actors within the network.
4. Apply one electrical result per actor.
5. Mark affected cells with a short-lived electric overlay for readability.
6. Decay the pulse according to source interval/duration.

Do not make every water pool permanently electrified. The source must be active and have a valid connection.

## 9.6 Player counterplay

Player responses should be ordinary actions/interactions already supported by v0.2:

- deactivate a breaker or generator control;
- close a valve to stop water/coolant emission;
- move out of the connected field;
- push or destroy a conductive object if its properties allow it;
- use a non-conductive route or object as cover if line/connection rules support it.

No new Guard or special “insulate” stance is added.

---

# 10. Reaction rules

## 10.1 Authored reactions, not a free-form chemistry engine

Use a small collection of `ReactionRuleData` resources. Each rule defines its trigger conditions, target properties, output state changes and limits. The resolver performs generic matching; it should not contain a long chain of `if liquid == water` / `if gas == spores` branches.

A rule can match:

- one or more field types;
- required material/entity tags;
- minimum intensity/density/depth/temperature;
- source state/capability;
- optional actor/prop target classes;
- a location/adjacency condition;
- priority and per-turn limit.

A reaction result can:

- create/remove/replace a field;
- alter liquid depth;
- alter temperature;
- ignite/extinguish a cell;
- apply a status/damage effect;
- alter an entity runtime state;
- spawn a bounded byproduct gas/decal;
- destroy a destructible entity through the common HP pipeline.

Do not use arbitrary script execution embedded in a Resource. Use typed effect records interpreted by the shared resolver.

## 10.2 Required v0.4 reaction rules

| Rule ID | Conditions | Result |
|---|---|---|
| `reaction_water_extinguishes_fire` | Water depth ≥1 on a burning cell | Remove fire; keep shallow water; clear burning state. |
| `reaction_coolant_extinguishes_fire` | Coolant depth ≥2 on a burning cell | Extinguish fire immediately; coolant remains. |
| `reaction_coolant_freezes_water` | Water + coolant/cold temperature ≤-1 | Replace water with Ice surface for 3 turns; consume coolant from that cell. |
| `reaction_heat_evaporates_water` | Water + temperature +2 for a full environment phase | Remove 1 liquid depth; create Steam/Smoke-like short visual field if data says so. |
| `reaction_ice_thaws` | Ice + temperature +2 | Replace Ice with water depth 1. |
| `reaction_fire_ignites_volatile_vapour` | Fire/ignition effect intersects Volatile Vapour density ≥1 | One bounded flash event; clear connected vapour from the source group; apply configured thermal effect. |
| `reaction_fire_burns_flammable` | Fire adjacent to a flammable entity/material above threshold | Ignite target, subject to per-source spread cap. |
| `reaction_electricity_conducts_water` | Active electric source connected to conductive water network | Apply bounded electrical pulse to eligible actors/props. |
| `reaction_spores_affect_susceptible` | Spore density ≥2 and actor has `spore_susceptible` | Apply/refresh Spored. |
| `reaction_smoke_obscures_sight` | Smoke density ≥2 | LOS queries treat that cell as sight-obscuring; projectile blocking remains false. |
| `reaction_hot_surface_ignites_paper` | Temperature +2 and flammable target in same cell | Ignite target if not protected by water/resistance. |

These are the complete initial reaction set. Add new rules only when a playable content interaction requires them and there are tests for the new rule.

## 10.3 Reaction conflicts and priority

A single cell may meet several reaction conditions at once. Use explicit priority values. Suggested order:

1. safety/termination reactions (extinguish fire with water/coolant; remove invalid mutually exclusive state);
2. ignition/flash reaction;
3. freeze/thaw reaction;
4. field damage/status application;
5. decay/visual residue.

A reaction that consumes or replaces a field prevents lower-priority rules from using that consumed state during the same phase. This must be tested; do not let a cell both remain on fire and be extinguished in the same committed state.

---

# 11. New Mycelium Annex content

v0.4 adds a small set of environmental objects and situations using the existing Annex rooms. Do not add a second dungeon or new boss.

## 11.1 New environment devices and props

| Entity | Properties/capabilities | Behaviour | Player interactions |
|---|---|---|---|
| Coolant Pipe | Metal, conductive, leak_source, emits_liquid, `coolant` output | Leaks into a bounded line/pool while active | Inspect, close valve, break pipe |
| Spore Vent | Mechanical/organic fixture, emits_gas, `spore_cloud` output | Emits spores into a bounded local field | Inspect, activate/deactivate, close vent if valve exists |
| Pressure Canister | Metal shell, destructible, contains `volatile_vapour` | On destruction/opening, releases vapour around its cell | Inspect, open if safe capability is present, shoot/break |
| Breaker Panel | Mechanical, activatable, linked_source_id | Toggles one linked electrical source | Inspect, activate/deactivate |
| Glass Specimen Tank | Glass, transparent, blocks movement; projectile behaviour per data; destructible; contains sample/liquid source | Can be seen through; if broken, releases its defined contents | Inspect, break, collect released specimen if supported |
| Organic Growth Mat | Organic, absorbent, flammable, spore_compatible, destructible | Can become wet, host spores and burn | Inspect, sample if capability enabled, burn/clear through world effects |
| Metal Storage Cabinet | Metal, conductive, blocks movement/projectiles, destructible/searchable | Can act as connected conductor; may contain salvage | Inspect, search, destroy if applicable |
| Floor Drain | Mechanical, liquid-absorbing, activatable | Removes a limited liquid depth from connected adjacent cells when active | Inspect, activate/deactivate |
| Cold Storage Unit | Mechanical, heat_resistant, cold_source, activatable | Applies local cold field while powered | Inspect, activate/deactivate |

Not all these props need to appear in every room. Introduce them in readable, controlled combinations.

## 11.2 Room placements

Use existing v0.2 geometry families and room graph. Add environment props to suitable existing rooms:

| Room | New content | Teaching purpose |
|---|---|---|
| Decon Passage | Small drain and shallow water spill | Introduce liquid and Wet status safely. |
| Incubation Gallery | Spore Vent and organic growth mats | Introduce gas spread and Spored. |
| Fungal Greenhouse | Spore Vent, flammable growth mat, one water source | Let player compare spores, water and fire. |
| Maintenance Bay | Coolant Pipe, metal cabinet, breaker panel | Introduce leaks and conductive equipment. |
| Generator Hall | Active electrical source, metal grates, water connection option | Demonstrate conductivity and electricity. |
| Specimen Vault | Glass tanks with different contents | Demonstrate transparency, breakability and released contents. |
| Containment Ward | Pressure Canister and cold storage unit | Introduce volatile vapour and freezing. |
| Optional Salvage Cache | Destructible storage prop and gas/field hazard | Optional systemic challenge/reward. |

Existing boss arena patterns are unchanged. The boss room can contain one optional conductive feature only if it does not invalidate current telegraphs or boss balance.

## 11.3 Encounter composition

Do not turn v0.4 into an enemy-count expansion. Keep v0.2's enemy roster and target placements. Instead, create a few encounters where environmental systems change how the existing enemies are approached.

Examples:

- Security Drone beside a powered metal conduit and shallow water;
- Spore Lobber behind a dense Spore Cloud;
- Grafted Sentinel near a coolant spill and flammable growth;
- Crawler group near a pressure canister that the player can choose to ignite;
- Security Sentry in a room where a breaker panel can be disabled to remove its electrical support.

Each setup must be solvable without relying on one required trick. The player can still shoot, use abilities, move or bypass the optional room.

---

# 12. Enemy and AI interaction with the environment

## 12.1 General rule

Enemies use the same field and material rules as the player. AI should not be immune to a hazard just because it is an enemy, and it should not receive special damage because its ID is on a list.

An enemy can have a behaviour profile that evaluates nearby hazards using its properties/resistances. That is a decision preference, not a separate hazard simulation.

## 12.2 Basic environmental awareness

Add a simple hazard-cost query to pathfinding/AI:

- compute the likely field effect on the candidate tile for that actor's tags;
- assign a movement penalty if the tile would apply a harmful effect;
- assign neutral/positive value if the actor is resistant or benefits from the field;
- allow the AI to take a hazardous tile if no reasonable safe route exists or if its behaviour profile is aggressive;
- use deterministic tie-breaks.

Do not build a general planning/utility AI overhaul. Only add enough awareness to prevent obviously irrational behaviour.

## 12.3 Behaviour defaults

| Enemy role | Environmental response |
|---|---|
| Spore Crawler | Can tolerate Spore Cloud; avoids active fire if a safe route is nearby. |
| Spore Stalker | Avoids fire and electrical networks when possible; prioritizes flanking through safe cells. |
| Spore Lobber | Prefers a position with line of sight; does not deliberately enter fire; may remain in spore fields if resistant. |
| Security Drone | Vulnerable to connected electricity unless its data says insulated; avoids wet conductive cells when another path exists. |
| Security Sentry | Stationary; field effects can damage/disable it through generic properties. |
| Grafted Sentinel | May tolerate spores; still responds to fire/electric damage according to its resistances. |
| Containment Brute | Avoids severe fire if path cost is reasonable; pushes/passes through low-threat water normally. |
| Rooted Custodian | Existing boss behaviour unchanged; receives field effects only if its data declares susceptibility. |

These are proposed AI weights. Keep them in behaviour profile data rather than enemy-ID branches.

## 12.4 Line of sight and gas

`GridService.blocks_sight()` must account for base terrain, entity state and active gas overlays. Smoke density 2+ blocks sight. Spore Cloud does not block sight by default. Gas never blocks projectiles in v0.4. Do not let a field overlay change physical movement collision.

---

# 13. Interaction and UI/UX

## 13.1 Inspect panel

Inspect is free and should clearly explain known facts without exposing undiscovered ones.

For props, display:

- display name and category;
- material (if known);
- known properties (e.g. Conductive, Flammable, Transparent);
- current state (open/closed, active/inactive, leaking, burning, wet, frozen, damaged);
- available interactions;
- warning if the object is currently dangerous.

For fields, display:

- field type and density/intensity;
- affected cells/radius where practical;
- known effects;
- lifetime or source state if known;
- whether it is connected to an active source.

For enemies, display known resistances/vulnerabilities only if discovered through v0.3 knowledge/bestiary rules. Do not reveal hidden data through debug-style inspection in normal play.

## 13.2 Environmental overlay controls

Add optional overlays toggled by UI/debug hotkeys:

- Liquid overlay: distinguish water vs coolant and show depth 1–3.
- Gas overlay: show gas type and density.
- Thermal overlay: show cold/neutral/hot cells.
- Electrical overlay: show connected conductive network and active source.
- Property overlay (debug only): show materials, tags, capabilities and footprints.

Normal players should not have to keep overlays enabled. Use small icons, edge tinting and subtle patterns in the ordinary art view.

## 13.3 Player feedback

Every field change must have concise feedback:

- `The coolant freezes the water.`
- `The breaker cuts power to the conduit.`
- `The drone is shocked through the flooded floor.`
- `The spore cloud spreads into the passage.`
- `The flame catches on the fungal growth.`
- `The water extinguishes the fire.`
- `The pressure canister ruptures and releases vapour.`

Do not log every cell movement as a separate line. Group events by source/reaction and summarize the number of affected cells/actors.

## 13.4 Visual readability

- Use a clear floor overlay for liquid that does not obscure the base tile.
- Gas uses semi-transparent dithered clusters/particles; density changes must be obvious.
- Fire uses a small tile animation and light effect, but the logical footprint is the cell grid.
- Ice gets a clear edge highlight or crack texture.
- Electrical networks get brief connecting sparks/lines during a pulse, not continuous high-frequency animation.
- Important states use icon + pattern + text, not colour alone.
- CRT/noise post-processing must not obscure field density or hazard telegraphs.

## 13.5 Interaction prompts

Use existing generic interactions where possible:

- `Inspect` for all gameplay-relevant entities and fields;
- `Activate/Deactivate` for breaker panels, vents, cold storage and drains;
- `Open/Close` for valves and doors;
- `Search` for containers;
- `Push` for pushable props;
- `Break`/attack for destructible props through the normal attack action;
- `Collect` for released/visible pickups.

No new action button is required for spilling, igniting, freezing or shocking. These are consequences of existing action/effect rules.

---

# 14. Godot architecture and data contracts

Use the current project structure and naming where it is sound. The following types are responsibilities, not mandatory exact filenames.

## 14.1 Resource definitions

### `MaterialData`

- `id`, display name, description;
- tags;
- conductivity/flamability/absorbency values;
- heat/cold resistance tiers;
- ice/liquid/gas compatibility flags;
- icon/texture references where useful.

### `LiquidData`

- `id`, display name;
- properties/material tags;
- conductivity/wetting/extinguishing/cold-source values;
- flow mode/interval/radius/cap;
- visual/audio metadata.

### `GasData`

- `id`, display name;
- tags and actor susceptibility rules;
- maximum density, spread radius and active-cell cap;
- propagation/dissipation settings;
- sight/projectile properties;
- status/effect outputs;
- priority and visuals.

### `FireData`

- `id`, display name;
- intensity/damage/lifetime;
- ignition threshold;
- spread cap and smoke output;
- gas ignition rules;
- visuals/audio.

### `EnvironmentalSourceData`

- source ID/name;
- output field type and data ID;
- outlet/footprint;
- active state defaults;
- emission rate, lifetime and activation capability;
- linked controller ID if it is genuinely linked to a switch;
- room placement constraints.

### `ReactionRuleData`

- ID/name;
- required fields/material/property tags;
- intensity/temperature/adjacency conditions;
- priority and per-phase cap;
- typed effect list;
- consumption/replace/decay behaviour;
- log message localization key.

### `WorldFieldState` / `CellFieldState`

Runtime state only. Must not be stored in shared Resource definitions.

## 14.2 Runtime systems

| System | Responsibility | Must not do |
|---|---|---|
| `EnvironmentSystem` | Own environment phase orchestration and active-cell ticking | Directly animate UI or special-case room IDs |
| `LiquidSystem` | Bounded liquid emission/spread/depth updates | Simulate real fluids or write actor HP directly |
| `GasSystem` | Bounded gas spread, density, dissipation and LOS overlay queries | Block projectiles or movement by default |
| `ThermalSystem` | Discrete heat/cold source updates | Use continuous floats or create a survival meter |
| `FireSystem` | Ignition, burning lifetime/spread and fire field effects | Run unbounded chain reactions |
| `ElectricalSystem` | Bounded connectivity and electrical pulses | Use entity ID checks to determine conductivity |
| `ReactionResolver` | Evaluate ReactionRuleData and apply typed state changes | Contain a long hard-coded list of named recipes |
| `MaterialResolver` | Provide property/material response and resistance queries | Own art sprites or UI |
| `GridService` | Continue authoritative occupancy/LOS/projectile/walkability and add field-aware sight queries | Own damage formulas or field lifetimes |
| `CombatResolver` | Apply common damage to actors and destructible props | Decide field propagation |
| `EnemyAI` | Score route cells using predicted hazard effects | Have a duplicate hazard engine |
| `ContentRegistry` | Load/validate Resources and cross-references | Construct all runtime field state |
| UI panels | Visualize state and send action requests | Modify fields/HP directly |
| `SaveManager` | Save/restore stable field and device states | Save animation particles or intermediate mutation batches |

## 14.3 Typed effect vocabulary

Use typed effect definitions already available from v0.2/v0.3 if possible. v0.4 may need:

- `create_liquid_field`
- `create_gas_field`
- `create_fire_field`
- `set_temperature`
- `apply_electrical_pulse`
- `extinguish_fire`
- `freeze_liquid`
- `thaw_surface`
- `damage_entity`
- `apply_status`
- `alter_entity_state`
- `destroy_entity`
- `emit_gas`
- `emit_liquid`

Effect handlers should validate the target/state before committing. A failure must not partially apply an effect sequence.

## 14.4 ContentRegistry validation

At startup, validate:

- duplicate/empty material, liquid, gas, fire, source and reaction IDs;
- unknown property tags;
- invalid field references;
- density/depth/intensity ranges;
- spread radius and active-cell caps greater than zero and within global limits;
- invalid actor/status/property references;
- reaction rule ambiguities and cycles that would re-trigger infinitely in one phase;
- incompatible mutual-exclusion states (e.g. fire and ice in one cell);
- source links to missing devices/controls;
- room markers outside room bounds;
- missing visuals for required field types;
- saved state referring to removed definitions.

Errors should identify the Resource path and field. Do not silently ignore invalid data.

---

# 15. Persistence and save migration

## 15.1 Current expedition state to persist

If the existing project supports saving during an expedition, persist at a turn boundary:

- liquid ID/depth/source/flow direction for active cells;
- gas entries, density and remaining lifetimes;
- temperature levels and active thermal source timers;
- fire intensity/lifetime/source identity;
- electrical source active state and pulse timer;
- temporary ice/char/wet surface states and remaining durations;
- device state (valves, breakers, vents, cold storage);
- destroyed/opened/activated entity runtime state;
- deterministic run seed and current world turn.

Do not serialize particles, animation frames or an in-progress environment snapshot. Save only after the environment phase has completed.

## 15.2 Death/extraction rules

- Environmental field states belong to the current expedition and are cleared when that run ends.
- Do not preserve fire, flooding, vapour or destroyed room props into the next expedition.
- Existing campaign research, samples, recipes, manufactured items, modules and HQ resources follow v0.2/v0.3 persistence rules.
- No new persistent currency is introduced.

## 15.3 Save version migration

- Increment the save schema version.
- Add empty default field-state/device-state arrays for older saves.
- Preserve existing player inventory, banked/run credits, HQ ammunition stock, module loadout, sample catalogue, analysis state, experiment history, research unlocks, Arcane Pulse and current room graph data.
- Existing saves load with no active environmental fields unless current data already stores an equivalent hazard state.
- Keep canonical IDs and compatibility aliases.
- Back up save files before migration and test with a v0.2 save and a v0.3 save.

---

# 16. Debugging and developer tools

Environmental simulation is hard to validate if the result is visible only through sprites. Add a debug overlay/tools panel.

## 16.1 Debug overlay

For selected cell, show:

- coordinates and base terrain ID;
- material ID/tags;
- liquid ID/depth/source;
- gas IDs/densities/source/lifetime;
- temperature;
- fire intensity/lifetime;
- electrical connectivity/source;
- surface state and lifetime;
- occupants/footprints;
- blocking flags (movement, sight, projectiles, gas, liquid);
- last reaction rule IDs applied this turn.

## 16.2 Debug actions

In development builds only:

- spawn water/coolant at selected cell;
- spawn spore/smoke/vapour gas;
- set temperature to -2, 0 or +2;
- ignite/extinguish selected cell;
- activate/deactivate an electrical source;
- toggle a breaker/valve;
- step exactly one environment phase;
- clear all field state in the current room;
- print connected conductive cells;
- display AI hazard cost for candidate movement tiles.

Debug controls must never appear in normal player UI or release builds.

## 16.3 Logging

Log one grouped event per source/reaction, not one line per cell. Include source ID, reaction ID, affected cell count and affected actor/prop IDs in debug logs. Keep player-facing combat/event log concise.

---

# 17. Implementation work packages

Implement in dependency order. Each package needs tests before new content is layered on it.

## WP0 — Baseline and v0.3 compatibility audit

1. Inspect current project and engine version.
2. Run v0.2/v0.3 tests.
3. Inspect grid and environment/hazard code.
4. Record existing property tags, status IDs, save schema and all field/hazard IDs.
5. Confirm Arcane Pulse, Charged, Spored, Spore Suppressant, conductive mutation/module modifiers and v0.3 catalogue still work.
6. Create v0.4 branch/checkpoint.

**Exit:** existing expedition and research loop passes before environment changes.

## WP1 — Cell field state and environment orchestration

1. Add typed cell runtime field state.
2. Add active-cell tracking.
3. Add `EnvironmentSystem` integration to the existing environment phase.
4. Implement snapshot/commit mutation batches.
5. Implement deterministic coordinate/entity ordering.
6. Add debug field inspector and one-turn step tool.
7. Add tests for inactive cells, timers, stable order and save boundaries.

**Exit:** empty field states can be created/ticked/cleared without affecting existing gameplay.

## WP2 — Material profiles and generic property queries

1. Add/extend MaterialData.
2. Normalize tags and remove duplicate spellings.
3. Add material validation.
4. Add generic queries for conductivity, flammability, absorbency, thermal resistance and field compatibility.
5. Ensure actors/props/terrain use the same property query path.
6. Add tests for entity data combinations and hidden-vs-known properties.

**Exit:** adding a material Resource changes shared property queries without resolver branches.

## WP3 — Liquids and Wet

1. Add LiquidData and CellFieldState liquid fields.
2. Implement water placement, depth, source emission and bounded spread.
3. Implement Wet status application and expiry.
4. Implement water extinguishing and water/heat/cold hooks.
5. Add coolant source and its cold/anti-fire behaviour.
6. Add drain interaction.
7. Add visuals, inspect panel and field overlay.
8. Add tests for walls, doors, blockers, depth cap and source shutoff.

**Exit:** water and coolant work in at least three Annex room setups and do not create unbounded spread.

## WP4 — Gas and visibility

1. Add GasData and bounded gas state.
2. Implement source emission, spread, density and dissipation.
3. Implement Spore Cloud and Spored susceptibility.
4. Implement Smoke and field-aware LOS.
5. Implement Volatile Vapour source and ignition-ready state.
6. Route existing Smoke Canister and Spore Lobber gas effects through the shared GasSystem where compatible.
7. Add overlays, inspection and tests.

**Exit:** gas affects player/enemies through tags, has bounded reach and updates perception correctly.

## WP5 — Fire, heat and burning

1. Add FireData and fire cell state.
2. Implement ignition by typed effects and hot surfaces.
3. Implement bounded spread to flammable targets.
4. Implement damage to actors/props through common CombatResolver.
5. Implement smoke byproduct.
6. Implement water/coolant extinguishing.
7. Implement destructible burning props and charred residue.
8. Add deterministic seeded spread tests and a fire test room.

**Exit:** fire can start, spread within caps, damage, extinguish and expire predictably.

## WP6 — Cold, freezing and thawing

1. Implement cold source fields and discrete temperature.
2. Implement Chilled status.
3. Implement water-to-ice and ice-to-water reaction.
4. Add slippery push extension (one extra cell max).
5. Ensure fire/ice mutual exclusion.
6. Add coolant/water test room and tests.

**Exit:** a player can freeze a water spill, use it tactically and later thaw it without adding movement complexity.

## WP7 — Electricity and reaction rule resolver

1. Extend the existing electrical source model.
2. Implement bounded conductive BFS over connected conductive cells/entities/liquid water.
3. Include Wet actors and actor insulation/resistance modifiers.
4. Add typed ReactionRuleData and priority/ambiguity validation.
5. Implement the required v0.4 reaction set.
6. Ensure Charged/Arcane Pulse synergy still uses generic status/effect rules.
7. Add tests for multiple paths, multi-cell targets, wall breaks, water bridges and source deactivation.

**Exit:** electrical propagation emerges from connectivity and properties, not room/entity IDs.

## WP8 — Enemy environmental awareness

1. Add a hazard-cost query for pathfinding candidates.
2. Add simple behaviour-profile preferences for hazard avoidance/tolerance.
3. Ensure stationary sentries/props still receive field effects.
4. Ensure enemies do not see through smoke or opaque walls.
5. Add deterministic tests for path choice and unavoidable hazards.

**Exit:** enemies react sensibly to fields without a large AI rewrite.

## WP9 — Annex content, UI, save and end-to-end validation

1. Add the new environment devices/props to existing Annex room templates.
2. Add optional systemic encounters without changing the route graph count or boss requirements.
3. Add field overlays, inspection text, grouped combat log and visual effects.
4. Add save schema migration and turn-boundary field persistence if supported.
5. Run the complete v0.2/v0.3 regression suites.
6. Play a full expedition with every field type.
7. Tune spread caps, damage, visibility, timing and readability.

**Exit:** the Mycelium Annex is playable from Headquarters to extraction/death, with emergent environmental interactions that are predictable, bounded and testable.

---

# 18. Acceptance tests

## 18.1 Turn and determinism

- [ ] Every valid world action advances exactly one world turn.
- [ ] Inspect, inventory, map, Lab and Notebook UI do not advance turns.
- [ ] Environment phase runs exactly once after enemy phase.
- [ ] Propagation uses a snapshot and cannot cascade more than one iteration in a turn.
- [ ] Active cells are processed in deterministic order.
- [ ] Same run seed and action sequence produce same field states.
- [ ] One actor is not damaged multiple times by one source through multiple connected cells.

## 18.2 Materials and properties

- [ ] Metal exposes conductive and heat-conductive properties.
- [ ] Glass may block movement while allowing sight/projectiles according to entity data.
- [ ] Wood/paper/fungal growth expose flammability and absorbency as configured.
- [ ] Stone/concrete do not ignite under default heat/fire thresholds.
- [ ] Rubber/ceramic insulate according to their profiles.
- [ ] Unknown player knowledge does not remove real simulation properties.
- [ ] New entity with known tags uses shared rules without ID-specific branches.

## 18.3 Liquid

- [ ] Water can be created by a source, a spill or a defined action effect.
- [ ] Water depth remains between 0 and 3.
- [ ] Liquid does not pass through walls, closed doors or `blocks_liquid` entities.
- [ ] Bounded spread obeys radius, cell and per-turn limits.
- [ ] Closing a source stops future emission but does not erase existing water.
- [ ] Actors on water receive/refresh Wet according to the defined turn timing.
- [ ] Water extinguishes fire at depth 1+.
- [ ] Water connects conductive networks when an electrical source is active.
- [ ] Coolant is not conductive by default and applies cold as defined.
- [ ] Drains remove only the configured amount/connected area.

## 18.4 Gas

- [ ] Spore Cloud spreads only within configured radius/cell cap.
- [ ] Spored applies only to susceptible actors at the configured density threshold.
- [ ] Spore Suppressant works with the existing v0.3 status ID and removes/protects as defined.
- [ ] Smoke density 2+ blocks sight for player and enemy LOS queries.
- [ ] Smoke does not block projectiles in v0.4.
- [ ] Volatile Vapour remains harmless before ignition unless its data says otherwise.
- [ ] Ignition clears/consumes only the bounded vapour source group and applies effects once.
- [ ] Deactivated gas sources dissipate over time rather than disappearing immediately.
- [ ] A source cannot flood an entire dungeon beyond its cap.

## 18.5 Fire and heat

- [ ] Only flammable/protected property results determine ignition.
- [ ] A burning actor/prop receives one damage application per source per environment phase.
- [ ] Fire spreads at most the configured number of new cells per phase.
- [ ] Fire cannot spread across non-adjacent rooms or through blocking walls.
- [ ] Water extinguishes fire.
- [ ] Coolant reduces/extinguishes fire according to depth.
- [ ] Stone, glass, concrete, ceramic and metal do not ignite using default profiles.
- [ ] Burning props can be destroyed through shared damage handling.
- [ ] Fire creates bounded Smoke and expires when its timer ends.
- [ ] Fire/ice cannot coexist in the same cell after reaction commit.

## 18.6 Cold and ice

- [ ] Cold source creates discrete temperature values within -2..+2.
- [ ] Water freezes after the specified cold threshold/phase.
- [ ] Ice remains walkable when base terrain is walkable.
- [ ] Ice is non-conductive by default.
- [ ] Heat +2 thaws ice into shallow water.
- [ ] Push across ice slides target one additional cell at most, if the next cell is legal.
- [ ] Chilled applies only to cold-sensitive actors and has no hidden movement/turn economy.

## 18.7 Electricity

- [ ] Conductive BFS uses cardinal connectivity only.
- [ ] A non-conductive barrier breaks the chain.
- [ ] Conductive metal cells/entities and water connect when adjacent.
- [ ] Wet actors can be affected if they are connected to the network.
- [ ] Each actor is hit once per source pulse.
- [ ] Multi-cell entities are processed once.
- [ ] Network radius/cell/actor caps are enforced.
- [ ] Deactivating the source stops new pulses.
- [ ] Existing mutation/module modifiers use generic damage modifiers.
- [ ] Arcane Pulse and Charged synergy still works.

## 18.8 AI and content

- [ ] AI hazard scoring evaluates the same fields that affect the player.
- [ ] Vulnerable enemies avoid hazardous route cells when a reasonable alternative exists.
- [ ] Resistant enemies do not avoid harmless fields unnecessarily.
- [ ] Smoke affects enemy perception as it affects player perception.
- [ ] Existing v0.2 enemy roles and room graph remain intact.
- [ ] New field props appear only in rooms with valid placement markers.
- [ ] Optional encounters have more than one reasonable response.

## 18.9 Persistence and regression

- [ ] v0.3 save migrates with empty field state defaults.
- [ ] Existing campaign inventory, research, modules, recipes, spells and ammunition remain intact.
- [ ] Current expedition field state saves only at a completed turn boundary if run saving is supported.
- [ ] Death/extraction clears field states from the ended expedition.
- [ ] v0.2/v0.3 acceptance tests continue passing.
- [ ] No field system creates negative timers, invalid depth/density or orphaned active cells.

---

# 19. Playtest scenarios and expected emergent outcomes

These are system validation scenes, not scripted solutions the player must discover. Each scenario must also be solvable through ordinary weapons, abilities, movement or bypass where reasonable.

## Scenario A — Flooded generator lane

**Setup:** a live generator powers a metal conduit in a maintenance corridor. A coolant/water pipe has leaked, creating a shallow water path. A Security Drone patrols the lane.

**Expected outcomes:**

- With the breaker active, water joins the conductive network and the drone can be shocked if its properties allow it.
- The player can deactivate the breaker, stop future pulses and cross safely after the current pulse rules resolve.
- The player can use a different corridor or shoot the drone from a valid line of sight.
- Moving a conductive cabinet can extend or interrupt the network if the connection changes.

**What this proves:** liquid, conductivity, devices, AI and props use shared connectivity rules.

## Scenario B — Spore-filled incubation room

**Setup:** a Spore Vent emits Spore Cloud into a room with organic growth mats and a drain/valve control.

**Expected outcomes:**

- The cloud spreads within a bounded radius and applies Spored only to susceptible actors.
- Closing the vent stops new emission but cloud dissipates over time.
- The player can use Spore Suppressant, retreat, shoot the vent if destructible, or bypass the room.
- Fire may clear/burn susceptible growth and create smoke, but it is not a guaranteed “correct” answer.

**What this proves:** gas propagation, susceptibility, source controls and alternate solutions.

## Scenario C — Vapour canister and ignition

**Setup:** a pressure canister sits near a damaged electrical source and several enemies.

**Expected outcomes:**

- Opening or destroying the canister releases bounded Volatile Vapour.
- An eligible ignition event triggers one flash reaction for the connected vapour group.
- Actors/props in affected cells receive configured thermal damage once.
- The vapour is consumed; it does not repeatedly explode each turn.
- The player can avoid ignition and fight conventionally.

**What this proves:** destructible props release field content, gas can react to another field/effect, reaction consumes state atomically.

## Scenario D — Coolant and flooded floor

**Setup:** coolant leaks into a shallow water patch in a containment ward.

**Expected outcomes:**

- Coolant lowers local temperature and freezes the water under configured conditions.
- Ice remains walkable but becomes slippery for push effects.
- A player can use Repulsor Burst or another push effect to slide a susceptible enemy one extra cell across the ice.
- A nearby heat source can thaw the ice into water again.

**What this proves:** two fields can create a new surface state that affects an existing combat ability.

## Scenario E — Burning organic growth

**Setup:** flammable fungal growth blocks a side passage; water is pooled in one cell and a pressure vapour source is nearby.

**Expected outcomes:**

- An ignition-capable effect can start fire on the growth.
- Fire spreads only within the cap to adjacent flammable materials.
- Water extinguishes fire where the fields overlap.
- Fire creates bounded smoke and can change line of sight.
- The growth may be destroyed and leave charred residue; the floor graph remains traversable if the passage was intended to open.

**What this proves:** materials, fire, liquids, smoke, destruction and room navigation interact.

## Scenario F — Player versus enemies in the same field

**Setup:** the player and two enemy types occupy/approach a gas/electrical/fire field.

**Expected outcomes:**

- All actors use the same field-resolution pipeline.
- Different outcomes come from data-driven tags/resistances, not team identity.
- An enemy can be harmed by an environmental hazard it is not resistant to.
- The player can be harmed by the same hazard if not protected.
- AI may choose safe tiles according to behaviour profile and hazard cost.

**What this proves:** the world rules are not player-only or enemy-only scripts.

---

# 20. Playtest metrics and tuning questions

Collect local debug metrics only. Do not add external analytics or telemetry.

Track:

- active field cells by type per turn;
- number of source emissions;
- cells added/removed by liquid/gas/fire propagation;
- reactions executed by rule ID;
- actors/props affected by each field;
- duplicate effects prevented by per-phase guards;
- fire spread cap hits;
- gas/liquid spread cap hits;
- average environment update time;
- AI path cells rejected due to hazard cost;
- player interaction frequency with valves, breakers, drains and devices;
- field-caused player damage and enemy damage;
- field-caused deaths;
- field interactions intentionally triggered by players;
- saves loaded with active fields and migration outcomes.

Playtest questions:

1. Can players predict the important consequences from inspection and visual feedback?
2. Do environmental effects create new tactics without making every room dangerous noise?
3. Is the water/electricity interaction understandable and avoidable?
4. Does gas create meaningful pressure without obscuring the entire screen?
5. Does fire spread slowly enough to remain tactical rather than chaotic?
6. Does ice change positioning in a way players notice and can exploit?
7. Are sources and control panels easy to find and understand?
8. Can players solve each situation in more than one way?
9. Do enemies react to hazards plausibly without feeling omniscient?
10. Are the visual effects readable with the dark pixel-art/CRT finish?
11. Are active-cell limits sufficient for the room size but strict enough to prevent performance issues?
12. Do new interactions arise from shared tags and rules rather than entity-ID branches?

Do not solve confusing interactions by removing simulation depth immediately. First improve inspect text, telegraphs, overlays and event log feedback. If a rule remains unreadable or unfun, simplify the rule itself rather than adding a tutorial wall.

---

# 21. Recommended implementation order

| Order | Work package | Reason |
|---:|---|---|
| 1 | WP0 — Baseline | Protect v0.3 research/progression and verify current save behaviour. |
| 2 | WP1 — Cell state + environment orchestration | Establish a safe place for all field systems. |
| 3 | WP2 — Material profiles | Shared rules need consistent property queries. |
| 4 | WP3 — Liquids | Establish field overlay and Wet; later systems reuse it. |
| 5 | WP4 — Gas | Adds bounded propagation and visibility query. |
| 6 | WP5 — Fire/heat | Reuses material flammability, liquid extinguishing and gas output. |
| 7 | WP6 — Cold/ice | Reuses liquids, temperature and push interactions. |
| 8 | WP7 — Electricity/reaction rules | Extends existing hazard with connected water/material networks. |
| 9 | WP8 — AI awareness | Enemies respond to the now-stable environment queries. |
| 10 | WP9 — Annex content/UI/save/playtest | Place props and validate the full set in rooms. |

If an existing v0.2 electrical system needs a small compatibility adjustment for the field state model, make the minimal adapter in WP1/WP2; complete the generic connected network in WP7.

---

# 22. Definition of done

v0.4 is complete only when all of the following are true:

1. The v0.2 and v0.3 expedition, combat, progression and research loops remain functional.
2. The grid stores independent base terrain, entity, liquid, gas, thermal, fire and electrical states.
3. All field systems advance through one authoritative environment phase once per valid world turn.
4. Material profiles and property tags drive interactions through shared queries.
5. Water and coolant can be emitted/spilled, have bounded spread and interact with actors/terrain.
6. Wet affects electrical connectivity through a generic status/property rule.
7. Spore Cloud, Smoke and Volatile Vapour have bounded density, spread and dissipation.
8. Smoke affects LOS without blocking movement/projectiles.
9. Fire can ignite, spread within a cap, damage, create smoke, be extinguished and expire.
10. Heat/cold use discrete levels; water can freeze into ice and thaw back into water.
11. Ice modifies push resolution by at most one additional cell without adding a new movement/action economy.
12. Electrical pulses propagate through a bounded connected network of conductive cells/entities/water and affect each target once per source pulse.
13. Enemies receive the same environmental effects and have simple hazard-aware movement preferences.
14. Gameplay-relevant environmental props expose generic capabilities and can be inspected/operated/damaged through existing action systems.
15. At least six end-to-end emergent interactions can be demonstrated in the Mycelium Annex without bespoke room scripts for each outcome.
16. Environmental state is persisted at turn boundaries if expedition save/load is supported, and cleared on death/extraction.
17. All v0.4 acceptance tests pass, and v0.2/v0.3 regression tests remain green.

**Final design rule:** build a small, consistent world simulation rather than a collection of isolated gimmicks. The player should be able to reason about materials, fields and properties, combine them creatively, and see the same rules apply to enemies and objects. Every new system must be bounded, deterministic, inspectable and useful to the turn-based grid game.
