# SPECIMEN ZERO
## Detailed Implementation Plan — v0.6: Replayability

**Document type:** Prototype implementation plan / engineering handoff  
**Project:** Specimen Zero  
**Target engine:** Use the Godot version already configured in the project; do not upgrade the engine as part of this pass.  
**Game format:** Single-player, turn-based, top-down, grid-based science-fantasy roguelite  
**Primary dungeon:** The Mycelium Annex  
**Status:** Proposed implementation pass following v0.5  
**Companion documents:** `Specimen_Zero_Prototype_GDD_v0.1.docx`, `Specimen_Zero_Prototype_Implementation_Spec_v0.1.md`, and `Specimen_Zero_Implementation_Plan_v0.2.md` through `Specimen_Zero_Implementation_Plan_v0.5.md`  
**Purpose:** Make repeated expeditions through the existing Mycelium Annex meaningfully different through controlled route, room, encounter, environment, objective and reward variation, without adding a second dungeon or turning procedural generation into an uncontrolled maze.

---

# 0. Executive brief

## 0.1 What v0.6 must accomplish

v0.2 established combat and dungeon variety. v0.3 made collected specimens worth researching. v0.4 added a bounded environmental simulation. v0.5 connected those systems through persistent Headquarters progression and deliberate expedition preparation.

v0.6 focuses on the question that follows naturally from those systems:

**Why should the player want to descend into the Mycelium Annex again?**

The player should not feel that they are repeating the same route, clearing the same rooms, fighting the same enemy arrangements and collecting the same predictable loot every time. The Annex remains one facility with a consistent identity and narrative structure, but the actual expedition should vary in ways that change tactical decisions and discoveries.

v0.6 achieves this by combining a small number of controlled, authored variation layers:

1. **Route topology variation:** choose between several validated versions of the Annex room graph.
2. **Room template variation:** choose different geometry and prop layouts for the same narrative room role.
3. **Encounter remixing:** use more combinations of existing enemy archetypes, selected by room tags and a threat budget.
4. **Facility incidents:** apply one readable environmental or security condition to a small part of the facility during a run.
5. **Field Orders:** let the player accept one optional objective with a specific challenge and extraction reward.
6. **Optional discovery rooms:** rotate optional caches, observation rooms, containment spaces and maintenance side areas.
7. **Run debrief and expedition archive:** show what happened, record the route/seed and help the player understand how this run differed from previous ones.

The goal is **controlled variety, not unlimited procedural generation**. The Annex should still feel like the same coherent abandoned research facility. A player should recognize its geography and themes while encountering different room arrangements, threats, environmental conditions and optional rewards.

## 0.2 v0.6 player-facing promise

Before an expedition, the player sees a short briefing describing the facility condition and the available Field Orders. They select one optional objective or decline. They prepare their current loadout in the v0.5 system and enter the Annex.

Inside, the route may take a different shape. The biological and mechanical paths offer different risks and resources. The same room role may have different entrances, cover, tanks, consoles, hazard fields and enemy placements. A containment incident or power fault may change how a room behaves. An optional room may contain a cache, a research observation or a dangerous encounter. The player can complete an optional Field Order for a reward on successful extraction.

When the expedition ends, the debrief explains what was different, what the player achieved, what was recovered, what was spent and what was lost. The Expedition Archive keeps a small local history of previous runs.

## 0.3 Scope boundary

v0.6 expands replayability within the Mycelium Annex only. It does not add another dungeon, another boss, a new enemy species roster, a general-purpose quest system, infinite procedural generation, difficulty scaling by expedition count or an additional currency.

Use the current systems as the building blocks:

- route graph and room-template system from v0.2;
- existing encounter packs and enemy archetypes from v0.2;
- v0.3 specimens, research, notebook, blueprints and fabrication;
- v0.4 materials, hazards, liquids, gases, fire, heat, cold and electricity;
- v0.5 Headquarters, projects, Gym focus, loadout presets, Armory and Expedition Preparation.

## 0.4 Preconditions and implementation-agent instructions

Before editing:

1. Create a source-control branch or full project backup from the completed v0.5 state.
2. Run the v0.2–v0.5 test suites and record the baseline.
3. Inspect the actual dungeon graph builder, RoomData Resources, room scenes/templates, encounter pack definitions, loot/drop systems, environmental field state, save/load, Expedition Preparation, Field Requisition, map UI and death/extraction flow.
4. Preserve all canonical IDs for enemies, items, samples, recipes, projects, modules, abilities, rooms and save fields.
5. Do not rewrite v0.3 ExperimentResolver, v0.4 environment simulation or v0.5 Headquarters progression to implement replayability.
6. Keep one authoritative TurnManager. Generation, route selection, Field Order selection and map previews are not dungeon turns.
7. Use deterministic, isolated random streams. Do not use a global `randi()` call that makes unrelated room content change when one new random selection is added.
8. Every generated layout must pass graph validation before the player enters it. Use a known-good fallback layout if validation fails.
9. Do not add arbitrary stat scaling to make later expeditions harder. Variation comes from route, composition, geometry, hazards and objective choices.
10. Treat new numerical values and reward amounts in this document as provisional prototype defaults. Keep them in Resources/configuration so they can be balanced.
11. If the existing project does not yet fully implement one of the inherited systems, do not pretend it exists. Record the dependency and implement the minimum required compatibility layer without silently replacing the system.

---

# 1. Locked continuity from v0.2–v0.5

## 1.1 Core game rules remain unchanged

| Area | v0.6 rule |
|---|---|
| Camera | Top-down 2D, grid-based. No side-scrolling or isometric conversion. |
| Map | Rooms and corridors connected through a validated dungeon graph. |
| Time | Turn-based. One valid world-changing action advances one world turn through the authoritative TurnManager. |
| Movement | Cardinal grid movement. Bump into an adjacent hostile to perform the equipped melee attack. |
| Ranged combat | Firearms use finite magazines and reserve ammunition. Reloading consumes a turn. |
| Abilities | Repulsor Burst, Overclock Strike and unlocked Arcane Pulse remain as currently defined. |
| Defense | No Guard, Block, Brace, parry stance or generic defensive turn action. |
| Survival | Field Medkits remain limited during expeditions. HP restores automatically at Headquarters after death/extraction, according to v0.2. |
| Equipment | Existing firearm, melee/tool and Head/Torso/Arm/Leg module loadout remains. |
| Magic | Arcane Pulse remains learned through the Archive Tablet and Library. It is not bought as an ordinary shop item. |
| Research | Specimen Catalogue, Survey/Characterization, protocols, experiments, Notebook and fabrication remain. |
| World simulation | v0.4 material, liquid, gas, fire, heat, cold and electricity rules remain bounded, deterministic and turn-based. |
| Headquarters | Project Board, Lab, Gym, Library, Armory, Augmentation Rack and Expedition Preparation remain. |
| No extra meters | Do not add mana, stamina, hunger, thirst, fatigue or a new generic research/expedition currency. |

## 1.2 Persistent progression systems remain distinct

- Permanent conditioning remains a base-character improvement.
- Accepted mutations remain permanent biological adaptations.
- Modules remain replaceable owned equipment.
- Gym training focus remains one selected temporary preparation bonus per expedition.
- Magic remains knowledge-gated through recovered texts.
- Weapons, ammunition and consumables remain owned resources with the existing death/extraction rules.
- Headquarters projects remain permanent capabilities/services.

v0.6 may give the player more reasons to use these systems, but it must not change their meaning or persistence rules.

## 1.3 Existing dungeon content remains the foundation

Preserve the existing Mycelium Annex room roles, including:

- Entry Vestibule;
- Decon Passage;
- Storage Atrium;
- Incubation Gallery;
- Fungal Greenhouse;
- Maintenance Bay;
- Security Armory;
- Research Hub;
- Generator Hall;
- Field Requisition;
- Transit Gallery;
- Security Checkpoint;
- Salvage Cache;
- Specimen Vault;
- Containment Ward;
- Central Chamber;
- Extraction.

The route graph can select different validated topology definitions and optional nodes, but the Annex's identity and main progression remain recognizable.

## 1.4 Existing enemy archetypes remain the roster

Use the established seven regular archetypes and the Rooted Custodian:

1. Spore Crawler;
2. Spore Stalker;
3. Spore Lobber;
4. Security Drone;
5. Security Sentry;
6. Grafted Sentinel;
7. Containment Brute;
8. Rooted Custodian boss.

v0.6 does not require additional enemy species or boss attacks. More replayability should come from encounter combinations, positioning, room geometry, environmental incidents and objective context. Optional elite/condition variations may be used only as data modifiers on existing archetypes, not as a new enemy class or a separate combat system.

---

# 2. Replayability design goals

## 2.1 A run must differ in more than the seed number

A different seed alone is not a player-facing feature. The generated expedition must change at least three meaningful dimensions:

- route topology or branch structure;
- room geometry/template selection;
- encounter composition or spawn placement;
- environmental incident placement;
- optional room/reward selection;
- Field Order objective and its associated room changes.

Two runs may share a few familiar locations, but they should not produce the same sequence of room silhouettes, encounter packs and optional content every time.

## 2.2 Preserve authored quality

Do not generate arbitrary mazes. The Annex is a designed location with a coherent internal logic. Use authored graph variants and room templates with compatible connectors, dimensions, spawn markers and tags.

The generator selects and assembles authored pieces. It does not invent a new floorplan from nothing.

## 2.3 Give the player agency

Random variation is not enough. The player should make at least two meaningful expedition decisions:

1. Select one optional Field Order (or decline all of them).
2. Choose between the biological and mechanical route when the topology provides a branch choice.

The briefing should communicate risk and reward without revealing every enemy, loot placement or secret.

## 2.4 No artificial difficulty scaling

Do not increase enemy HP, damage, weapon damage requirements or hazard damage because the player has completed more expeditions. No hidden level scaling.

Difficulty variation comes from authored encounter composition, room geometry, environmental conditions and objective trade-offs. A run's expected threat budget must remain within defined bounds. Players should be able to learn and anticipate the systems.

## 2.5 Replayability must use existing progression

A run should create reasons to use the v0.3–v0.5 systems:

- different sample families make the Laboratory useful;
- material/environment incidents reward understanding v0.4 properties;
- mechanical vs. biological branches influence resource collection;
- Field Orders give a reason to visit optional rooms;
- the Gym focus and modules let the player prepare for known risks;
- the Armory gives a reason to manage ammo stock;
- Library magic remains a special discovery rather than a common reward.

No new universal currency is introduced.

---

# 3. Complete expedition flow in v0.6

## 3.1 Before entering

1. Player arrives at Headquarters after the previous run.
2. Discovery notifications are reviewed as in v0.5.
3. The player opens the Expedition Briefing.
4. The generator prepares a candidate Annex topology and a facility incident from the new run seed.
5. The player is shown three Field Order cards selected from the eligible order pool, plus `No Order`.
6. Player may accept one Field Order or decline.
7. Player sees the incident warning, order objective/reward and high-level branch resource profiles.
8. Player chooses a v0.5 loadout preset or edits the current loadout.
9. Existing Expedition Preparation checks ammo, supplies, weapons, modules and training focus.
10. On final confirmation, the run manifest is committed and the expedition begins.

Field Order selection is optional. It must never block the expedition launch.

## 3.2 During the expedition

- The player discovers the actual room graph gradually through exploration.
- The map shows known connectors and unexplored branches, but never reveals hidden enemies or undiscovered loot.
- The player sees the high-level branch label at the branch decision (Biological Route / Mechanical Route).
- Room geometry, prop arrangement, encounter pack and eligible environmental incident can differ from previous runs.
- Field Order objective progress is visible in a compact tracker.
- Optional rooms remain optional; no order can make a secret room mandatory for the main campaign route.
- Secured samples follow the v0.2 persistence rule and are never silently rolled back on death.
- Run credits and expedition ammunition/consumables follow their current v0.2 death/extraction rules.

## 3.3 At death or extraction

Show an Expedition Debrief with:

- run number and seed (seed display can be in a collapsible details panel);
- route topology name;
- biological/mechanical branch selected;
- facility incident;
- Field Order and completion state;
- rooms visited and optional rooms found;
- enemy archetypes encountered and defeated;
- boss result;
- specimens/materials secured;
- run credits earned/spent/lost/banked;
- ammunition fired, reloaded and remaining;
- medicine used and HP restored;
- abilities used;
- notable environmental reactions;
- one or two short discoveries/highlights.

The debrief must distinguish what is secured from what is lost. It must not misrepresent samples that v0.2 secures immediately as lost run loot.

## 3.4 After debrief

- The player returns to the existing Headquarters overview.
- Completed Field Order reward is granted only if extraction succeeds, unless an individual order explicitly states a secured-on-pickup reward.
- Death does not grant the extraction payout.
- Expedition Archive stores the completed run summary.
- Existing v0.3 Notebook and v0.5 discovery notifications remain authoritative for research and unlocks.

---

# 4. Deterministic run generation and manifest

## 4.1 Seed ownership

Every new expedition receives a unique `run_seed` created once at run start. The seed is stored in the current expedition state and shown in debug/debrief details.

Recommended seed derivation:

```gdscript
run_seed = stable_hash(campaign_id, expedition_index, generation_version)
```

This is conceptual pseudocode. Use a stable, documented hash, not a language/runtime hash that may change between engine versions. The campaign ID and expedition index are persistent values. Increment the expedition index only after a new run is successfully created.

A debug option may allow the developer to enter a fixed seed. Do not expose seed editing as a normal player feature in v0.6.

## 4.2 Independent random streams

Use derived seeds for independent generation subsystems:

- `graph_seed` — route topology and optional nodes;
- `room_seed` — room template and prop layout choices;
- `encounter_seed` — encounter pack choices and spawn marker assignment;
- `incident_seed` — facility incident selection and placement;
- `loot_seed` — non-guaranteed container loot and cache contents;
- `order_seed` — Field Order offer selection.

Derive each using `stable_hash(run_seed, subsystem_name)`. The name string must be stable. A change to loot selection must not reshuffle the route graph.

## 4.3 Determinism requirements

The same `run_seed`, generation version and content set must produce the same:

- graph topology;
- room template assignments;
- optional room selections;
- encounter pack selections;
- environmental incident;
- Field Order offer set;
- deterministic loot selections.

If a content change intentionally changes generation behaviour, increment `generation_version`. This does not require resetting saved campaigns; it only affects newly generated expeditions.

## 4.4 Anti-repeat history

Store the last 3 run manifests (or compact signatures) to reduce immediate repetition. The anti-repeat layer may reject a candidate topology/template/incident combination if it is too similar to a recent run, but it must remain deterministic for the current campaign history and run seed.

Anti-repeat rules:

- Avoid the same topology on two consecutive runs if at least one other valid topology exists.
- Avoid repeating the same facility incident on consecutive runs if at least two incidents are available.
- Avoid repeating the same optional reward room on consecutive runs if alternatives are available.
- Avoid the same room template in consecutive nodes.
- Avoid the same encounter pack in consecutive combat rooms.
- Avoid identical opening encounter and first three room geometry sequence on consecutive runs when valid alternatives exist.

Anti-repeat is best-effort, not an excuse to create an invalid graph. If all alternatives fail validation, use the valid candidate and log a debug warning.

## 4.5 Run manifest

Create a serializable `ExpeditionManifest` or equivalent record when generation succeeds.

Required fields:

- `run_seed`;
- `generation_version`;
- `expedition_index`;
- `topology_id`;
- `selected_branch_id` once selected;
- `room_node_records` (node ID, room role, room template ID, selected connector IDs);
- `optional_room_records`;
- `encounter_assignments` (room node ID, encounter pack ID, spawn marker assignments);
- `incident_id` and affected room node IDs;
- `field_order_id` and objective target IDs, if selected;
- `loot_selection_keys` or generated loot results;
- `boss_arena_variant_id`;
- generation validation result/version.

Persist the manifest with the active expedition. If the game is saved mid-run, reload the same manifest rather than generating a new map.

---

# 5. Route topology variation

## 5.1 Minimum target

Implement **three authored graph topologies**. Each topology must preserve the mandatory progression anchors:

- Entry;
- Decon/early navigation;
- Storage or equivalent first exploration room;
- Research Hub;
- Field Requisition safe room;
- Transit / pre-checkpoint section;
- Security Checkpoint;
- Containment Ward;
- Central Chamber boss;
- Extraction.

Biological and mechanical content must both remain discoverable across the run. A topology may present one as the main route and the other as an optional side route, but it must not make an existing v0.3 recipe impossible to pursue over the course of repeated expeditions.

## 5.2 Topology A — Split Branch / Reconnection

Preserve the original v0.2 topology as one selectable variant:

```text
                         ┌─ Incubation Gallery ─ Fungal Greenhouse ─┐
Entry ─ Decon ─ Storage ─┤                                         ├─ Research Hub
                         └─ Maintenance Bay ─ Security Armory ─────┘

Research Hub ─ Generator Hall ─ Field Requisition ─ Transit Gallery
                                                    │
                                                    └─ Optional Salvage Cache

Transit Gallery ─ Security Checkpoint ─ Containment Ward ─ Boss ─ Extraction
                              │
                              └─ Optional Specimen Vault
```

The player selects a primary branch at Storage. The other branch may appear as an optional side route only if the room budget permits. Do not make both mandatory in this topology.

## 5.3 Topology B — Research Hub Loop

```text
Entry ─ Decon ─ Storage Atrium ─ Research Hub ─ Generator Hall
                                    │                │
                     ┌──────────────┴───────┐        └─ Field Requisition
                     │                      │                 │
              Bio Loop                 Mechanical Loop        Transit Gallery
          Incubation Gallery          Maintenance Bay          │
          / Greenhouse                / Security Armory     Checkpoint
                     │                      │                 │
                     └──────────── reconnect ┴──────── Containment Ward
                                                              │
                                                             Boss ─ Extraction
```

This layout moves the research hub earlier and creates two short side loops. The player chooses one primary loop; the second may be an optional detour if the final node count and threat budget allow it. Ensure the Field Requisition safe room remains mandatory and reachable after the loop reconnection.

## 5.4 Topology C — Service Spine / Side Chambers

```text
Entry ─ Decon ─ Storage ─ Maintenance Bay ─ Research Hub ─ Field Requisition
                 │              │                 │                  │
                 │              └─ Optional       ├─ Optional         └─ Transit
                 │                 Armory          Greenhouse              │
                 └─ Optional                                                  Checkpoint
                    Incubation                                                  │
                                                                             Containment
                                                                                 │
                                                                                Boss
                                                                                 │
                                                                             Extraction
```

This topology creates a more direct mandatory spine with several optional side chambers. It should feel like an operational route through a facility rather than a repeated left/right branch.

## 5.5 Graph node count and pacing

- Target 12–14 room nodes per complete expedition, counting selected optional rooms.
- Do not force every optional room into every run.
- Keep a safe starting room and guaranteed Field Requisition room.
- Keep at least one optional high-risk/high-reward room reachable after the midpoint.
- Keep boss and extraction on the mandatory path.
- If a selected Field Order requires a particular room role, the graph must include a compatible optional or mandatory node.
- If the desired graph exceeds the node budget, remove a low-priority optional room; never remove the Field Requisition, boss or extraction.

## 5.6 Branch selection UX

When the player reaches a branch junction, show two concise route descriptions:

- **Biological route:** more organic specimens, fungal growth and spore-related hazards; expected resources include Fungal Tissue and Spore Sacs.
- **Mechanical route:** more machine components, security systems and conductive infrastructure; expected resources include Drone Processors and Mechanical Salvage.

Do not reveal exact enemy positions, encounter packs, loot amounts or hidden rooms. The route summary describes the theme and general risk/resource profile.

The player chooses by moving through a door/connector or using the map prompt. The branch choice is a normal movement/exploration decision and does not consume an extra turn merely to open a route selection modal.

---

# 6. Room template library and composition variation

## 6.1 Room templates are authored assets

A `RoomData` resource continues to describe a room role and permitted content. v0.6 adds or organizes multiple `RoomTemplateData` variants under that role.

Each template must define:

- stable template ID;
- room role/tags;
- geometry family;
- logical dimensions and walkable footprint;
- connector positions/directions;
- wall/pillar/partition layout;
- spawn markers and role constraints;
- object/prop arrangement markers;
- hazard/source markers;
- loot/container markers;
- optional event/incident-compatible markers;
- camera bounds;
- minimum clearance/path constraints;
- compatible encounter pack IDs.

Do not store run-specific enemy HP, opened-door state or live environmental field state inside the static template Resource. Those belong to the instantiated room/runtime state.

## 6.2 Template library target

Build or validate at least **18 meaningful room templates** distributed across the existing geometry families. These are logical floorplan variants, not 18 completely new art sets.

| Geometry family | Target templates | Key differences |
|---|---:|---|
| Compact vestibule / small room | 2 | Entry alcoves, divider placement and locker/prop positions |
| Long corridor / transit hall | 3 | Straight lane, offset alcoves, split lane with cover |
| L-shaped room | 3 | Different corner direction, inner pocket and connector positions |
| Atrium / broad irregular room | 4 | Central obstacles, asymmetrical perimeter, alternate sightlines |
| Multi-chamber laboratory | 3 | Two/three subrooms, door positions and glass partitions |
| Irregular containment room | 3 | Cell arrangement, blocked corners and central machinery |
| **Total** | **18** | Reuse existing sprites, tiles and prop families |

The target is a template library, not a demand that every existing room role receive a unique geometry family. Room roles can use multiple compatible templates.

## 6.3 Meaningful variation rule

Two templates count as different only if they differ in at least three gameplay-relevant ways:

- room silhouette/walkable footprint;
- connector placement;
- cover/obstacle placement;
- sightline lanes;
- subroom/door arrangement;
- interactable object positions;
- hazard/source placement;
- spawn marker positions;
- alternate path or side alcove;
- loot/container access route.

Changing only floor texture, decal placement or lighting does not count as a meaningful room variant.

## 6.4 Room role compatibility

A template may support more than one room role if its markers and tags satisfy all constraints. For example:

- a multi-chamber laboratory template can be used for Research Hub or specimen processing rooms;
- a long corridor template can be Transit Gallery or Decon Passage;
- an irregular containment template can be Containment Ward or Specimen Vault;
- an atrium template can be Storage Atrium, Greenhouse or Maintenance Bay if the marker set supports those objects.

Do not choose a template solely by visual similarity. The template must provide enough spawn, connector, interaction and hazard markers for the assigned room content.

## 6.5 Prop arrangement variants

Within each selected template, select one authored prop arrangement from its compatible arrangement list. Arrangement variation may change:

- tables, tanks, racks, shelves and cabinets;
- movable crates and barriers;
- broken machinery and debris;
- valves, vents and terminals;
- containers and loot access;
- light sources and shadow composition.

At least one route-relevant movement or sightline decision should change between major variants. Props that affect movement or projectiles must use the v0.2 property system and v0.4 environment rules.

## 6.6 Room selection constraints

- Do not use the same template in adjacent room nodes.
- Avoid using the same geometry family more than twice consecutively.
- Do not use the same prop arrangement in adjacent combat rooms.
- Each mandatory combat room must have at least two valid template/arrangement combinations.
- Safe rooms remain safe regardless of template selection.
- The Field Requisition room must always contain its terminal and clear access to at least one exit.
- The boss arena must have a dedicated valid template and a selected arena variant; never use an ordinary combat room as the boss arena.
- All connectors must align with the graph edges and open onto walkable cells.

---

# 7. Encounter director and enemy remixing

## 7.1 Purpose

The encounter director assembles varied groups from the existing enemy roster. It does not scale stats by run count. It selects a role-appropriate pack within a threat budget and validates that the room has enough safe spawn markers.

A combat room should feel like a distinct tactical problem:

- crawlers pressure the player at close range;
- stalkers threaten flanks and exposed positions;
- lobbers deny tiles and force movement;
- drones apply ranged pressure;
- sentries control lanes;
- grafted sentinels are durable hybrid threats;
- brutes telegraph high-impact charges.

The point is to combine roles, not simply add more enemies.

## 7.2 Preserve existing encounter packs

Keep the v0.2 pack IDs and compositions if already present. Do not delete them. Add the following six variation packs as new data Resources (or equivalent definitions) if they do not already exist:

| Pack ID | Composition | Intended use | Threat profile |
|---|---|---|---|
| `pack_greenhouse_cluster` | 1 Spore Lobber + 2 Spore Crawlers | Fungal Greenhouse / Incubation Gallery | Area denial + melee pressure |
| `pack_stalker_flank` | 2 Spore Stalkers + 1 Spore Crawler | L-shaped rooms / side corridors | Flanking and pursuit |
| `pack_drone_crossfire` | 2 Security Drones + 1 Spore Crawler | Maintenance / broad atrium | Ranged pressure with a melee screen |
| `pack_sentry_nest` | 2 Security Sentries + 1 Spore Stalker | Armory / checkpoint lanes | Line control plus flanker |
| `pack_hybrid_hunt` | 1 Grafted Sentinel + 1 Spore Lobber + 1 Spore Crawler | Research / containment | Durable target plus area denial |
| `pack_brute_support` | 1 Containment Brute + 1 Spore Stalker | Late containment areas | Telegraph threat plus flanking |

Compositions are provisional and must be validated against the existing enemy damage/HP values. Do not alter enemy base stats to make these packs fit; choose allowed rooms and budgets accordingly.

## 7.3 Threat budget

Use a simple authored threat-cost field on each enemy archetype. It is a selection budget, not a new visible player stat.

Suggested relative costs:

| Enemy | Threat cost |
|---|---:|
| Spore Crawler | 1 |
| Spore Stalker | 1 |
| Spore Lobber | 2 |
| Security Drone | 2 |
| Security Sentry | 2 |
| Grafted Sentinel | 3 |
| Containment Brute | 4 |

Room encounter tiers:

| Tier | Budget | Typical use |
|---|---:|---|
| Intro | 2–3 | First hostile room only |
| Standard | 4–5 | Most normal combat rooms |
| Advanced | 6–7 | Optional/high-risk/later rooms |
| Elite | 7–8 | One or two late rooms at most |

This budget helps avoid combinations that are unfair in narrow rooms. It does not increase enemy HP/damage. Tune costs by playtesting; the table is a starting point.

## 7.4 Encounter selection rules

The director receives:

- room role/tags;
- available spawn markers;
- geometry family;
- current route branch;
- run threat profile;
- incident modifier;
- recent encounter history;
- run seed.

It returns a compatible encounter pack and deterministic spawn assignment.

Rules:

1. Only select packs listed as compatible with the room role/template.
2. Respect the room's maximum threat budget and spawn marker count.
3. Do not place the same pack in consecutive combat rooms.
4. Do not repeat the same exact enemy composition in three consecutive rooms.
5. Avoid using the same dominant enemy role in three consecutive combat rooms.
6. At least four different regular archetypes should appear in a full standard expedition when the selected routes allow it.
7. At least one ranged/area-denial archetype should appear after the introductory rooms.
8. At least one mixed-role encounter should appear on the mandatory route.
9. The boss arena contains only the Rooted Custodian; do not add a swarm to it.
10. No regular spawn may overlap connector cells, player entry, required consoles, loot markers or blocking props.
11. If the chosen pack cannot fit, try another compatible pack. If none fit, use a lower-budget fallback pack.
12. Never silently discard an enemy from a pack while leaving the encounter definition marked as selected.

## 7.5 Population target

Preserve the v0.2 target of approximately **16–22 regular enemy placements across a complete expedition**, including only the branch/optional rooms actually visited. This is a broad route target, not a requirement to force every optional room to spawn enemies.

- First hostile encounter: 1–2 low-threat enemies.
- Standard combat room: usually 2–3 enemies.
- Advanced room: 3–4 enemies, uncommon.
- Elite room: 1–3 enemies with a higher threat budget, not a swarm.
- Safe room: 0 enemies.
- Boss arena: 1 boss.

A full expedition should contain non-combat spaces, safe supply access and at least one optional risk/reward decision. Do not populate every room with an encounter.

## 7.6 Encounter placement patterns

Support simple spawn formation tags:

- `front_pressure` — melee enemies nearest the likely entry but not adjacent to the player spawn;
- `cross_lane` — ranged enemies positioned on a valid sightline;
- `side_flank` — stalkers placed near a side path or alternate entrance;
- `guarded_objective` — one or more enemies positioned to protect a console/container;
- `hazard_edge` — enemies begin near, but not inside, a clearly communicated environmental hazard;
- `mixed_cover` — enemy positions use room obstacles to create different sightlines.

These are marker-selection patterns, not bespoke AI scripts. Enemy AI continues to use the existing behaviour profiles and shared world rules.

---

# 8. Facility incidents

## 8.1 Purpose

A Facility Incident is one temporary condition affecting a small part of the Annex during a particular expedition. It provides a recognizable change in atmosphere and gameplay while reusing v0.4 environmental systems.

Exactly one major incident is selected per run in v0.6. It must be shown in the Expedition Briefing before the player confirms the loadout. Incidents are not an extra currency, difficulty tier or permanent upgrade.

## 8.2 Incident rules

- Incident selection is deterministic from `incident_seed`.
- Each incident affects no more than 2 room nodes.
- The affected room nodes must support the incident's required markers and properties.
- Each incident has at least one player-readable countermeasure: switch, valve, route choice, line-of-sight change, insulation/module choice, medicine or simple tactical avoidance.
- Incident hazards use v0.4 shared systems; do not script direct damage by room ID.
- The incident must not block the mandatory route or make a required specimen inaccessible.
- The briefing tells the player the broad incident type and its known threat, not every exact tile affected.
- If a selected topology has no compatible room marker, choose another incident or use `routine_operations` as a fallback.

## 8.3 Incident catalogue

### `incident_spore_bloom` — Spore Bloom

**Affected rooms:** one compatible biological room and optionally one adjacent corridor.  
**Change:** a spore vent is active; Spore gas is emitted using v0.4 GasData and bounded spread rules. Existing fungal growth may have higher density.  
**Counterplay:** deactivate the vent using its control interaction, avoid high-density cells, or use Spore Suppressant where appropriate.  
**Reward context:** biological specimen collection and Spore Filtration research become more convenient, but the incident does not grant a new recipe automatically.  
**Briefing text:** `Biological overgrowth has reactivated one or more spore vents in the Annex.`

### `incident_power_fluctuation` — Power Fluctuation

**Affected rooms:** one mechanical room and/or Generator Hall.  
**Change:** one additional electrical source/network becomes active in a compatible room. Use the existing electrical connectivity system.  
**Counterplay:** operate a breaker or reroute through the room; conductive props and water behave according to v0.4 rules.  
**Reward context:** mechanical salvage and Drone Processor sources remain available.  
**Briefing text:** `The facility power network is unstable. Active conduits may energize connected materials.`

### `incident_coolant_leak` — Coolant Leak

**Affected rooms:** one service room or adjacent passage with a valid liquid source marker.  
**Change:** a bounded coolant spill occupies a small group of cells. If compatible with the template, it may freeze existing water under v0.4 rules.  
**Counterplay:** close the leak valve, use an alternate path or exploit the frozen/wet surface rules.  
**Reward context:** creates a different pathing/environment puzzle, not a guaranteed resource payout.  
**Briefing text:** `A damaged coolant line has flooded part of the service wing.`

### `incident_volatile_vapour` — Volatile Vapour

**Affected rooms:** one laboratory or containment room with gas-permeable geometry.  
**Change:** volatile vapour occupies a small bounded zone. Open flame/heat can ignite it according to the existing v0.4 reaction rules.  
**Counterplay:** deactivate the source/vent, avoid the field or use an existing control device.  
**Reward context:** an environmental hazard with possible tactical opportunities; no new explosive weapon or crafting chain.  
**Briefing text:** `A failed containment process has left volatile vapour in one sealed area.`

### `incident_security_lockdown` — Security Lockdown

**Affected rooms:** one security room and one compatible connector/checkpoint area.  
**Change:** one additional door/panel starts in a locked state and a security-focused encounter pack is selected from the allowed pool.  
**Counterplay:** use the connected console, find an alternate route or defeat the security threat to access the control.  
**Reward context:** may expose a secured armory/cache route; never locks the only route to the boss.  
**Briefing text:** `Automated security has reactivated parts of the Annex lockdown network.`

## 8.4 Incident fairness constraints

- Do not stack two incidents in one run.
- Do not put the incident's only countermeasure behind the same hazard it controls.
- Do not start the player on an active damage tile or inside a gas cloud.
- Do not allow incident fields to spread beyond v0.4 caps.
- Do not add permanent damage or status effects before the player has a chance to inspect/act.
- The first encounter of a run must not be made lethal by an incident.
- If an incident overlaps a Field Order modifier, validate the combined threat budget. If incompatible, suppress the Field Order's room modifier while retaining its objective/reward or choose a different offer.

---

# 9. Field Orders — optional expedition objectives

## 9.1 Purpose

Field Orders are optional objectives offered by Headquarters before a run. They give the player a reason to visit specific rooms, use world interactions or collect a particular resource type.

A Field Order is not a quest chain. It contains one primary objective, optional sub-conditions, a clear completion test and a reward paid on successful extraction.

The player may accept exactly one Field Order per expedition or choose `No Order`.

## 9.2 Offer selection

At the Expedition Briefing:

- show three distinct Field Order cards selected from the eligible pool;
- offer `No Order` as a valid choice;
- do not charge credits to accept or decline;
- do not allow an order to require a system/content item that is still locked or unavailable in the current save;
- if an order needs a specific room role, ensure the manifest includes a compatible room node before offering it;
- avoid offering the same order on consecutive runs when at least three eligible alternatives exist.

The offer set is generated from `order_seed`, filtered by campaign progression and topology compatibility.

## 9.3 Field Order definitions

The following six orders are the minimum v0.6 content set. Rewards are provisional banked-credit defaults. Adjust them after observing actual Annex economy, but do not add a new currency.

### Order 01 — Biological Survey

| Field | Value |
|---|---|
| ID | `order_biological_survey` |
| Objective | Secure 4 biological specimen units during the expedition. Count Fungal Tissue, Spore Sac and Dense Tissue; duplicates count. |
| Route requirement | At least one compatible biological room/container source must exist on the chosen route or guaranteed side room. |
| Modifier | Add one specimen-container marker to a biological room; do not increase enemy stats. |
| Completion | `run_biological_specimens_secured >= 4` |
| Reward | 20 banked credits on successful extraction |
| Failure | No payout if dead or incomplete; samples already secured remain secured under existing rules. |

### Order 02 — Mechanical Recovery

| Field | Value |
|---|---|
| ID | `order_mechanical_recovery` |
| Objective | Secure 2 Drone Processors and 3 Mechanical Salvage during the expedition. |
| Route requirement | A Drone or guaranteed mechanical container source must be reachable. If the player chooses the biological branch, provide a compatible optional mechanical cache/room, not a mandatory route detour. |
| Modifier | One mechanical container or salvage marker is added to a compatible service room. |
| Completion | Required resources collected during this run, tracked separately from pre-existing HQ inventory. |
| Reward | 22 banked credits on successful extraction |
| Failure | No payout if incomplete or the run ends in death. |

### Order 03 — Restore the Relay Network

| Field | Value |
|---|---|
| ID | `order_restore_relays` |
| Objective | Activate two disabled relay consoles in different rooms. |
| Route requirement | Two relay-console markers must be placed on reachable cells. |
| Modifier | The Power Fluctuation incident is excluded for this order unless the combined state has been specifically validated. |
| Completion | Two distinct relay device IDs are successfully activated. |
| Reward | 24 banked credits on successful extraction |
| Failure | No payout if incomplete or the run ends in death. |

### Order 04 — Containment Stabilization

| Field | Value |
|---|---|
| ID | `order_containment_stabilization` |
| Objective | Deactivate two active biological vent sources. |
| Route requirement | Two vents must be reachable on the selected topology; one may be in a side room. |
| Modifier | At least one vent emits Spore gas before shutdown using v0.4 rules. |
| Completion | Two distinct vent source IDs are disabled. |
| Reward | 22 banked credits on successful extraction |
| Failure | No payout if incomplete or the run ends in death. |

### Order 05 — Specimen Vault Retrieval

| Field | Value |
|---|---|
| ID | `order_specimen_vault_retrieval` |
| Objective | Visit the Specimen Vault and search the sealed recovery container. |
| Route requirement | A Specimen Vault or compatible containment side-room node must be included and reachable. |
| Modifier | Use an advanced/elite encounter pack compatible with the room's threat budget. Do not exceed normal v0.2 encounter limits. |
| Completion | Player enters the optional room and completes the container's `search` interaction. |
| Reward | 28 banked credits on successful extraction |
| Failure | No payout if incomplete or the run ends in death. |

### Order 06 — Security Data Recovery

| Field | Value |
|---|---|
| ID | `order_security_data_recovery` |
| Objective | Search two distinct security/research terminals and recover their log entries. |
| Route requirement | Two terminal markers must be reachable; one may be placed in the Security Checkpoint or optional room. |
| Modifier | One compatible security room uses a security-focused encounter pack or locked console state. |
| Completion | Two different terminal IDs are searched successfully. |
| Reward | 24 banked credits on successful extraction |
| Failure | No payout if incomplete or the run ends in death. |

## 9.4 Objective tracking rules

- Track progress in the current RunState, not in persistent campaign progress.
- For resource collection orders, count pickups collected during this specific run using pickup event IDs/quantities. Do not count old HQ inventory.
- For device objectives, record stable device instance IDs and count each device once.
- For room objectives, track room node IDs visited and interaction success.
- A Field Order can be completed before the boss, but payout occurs only on successful extraction.
- Death does not grant the credit payout. Secured specimens/resources retain existing persistence behaviour.
- Completing an order must not automatically complete another order with a similar condition.
- If a required marker is missing after generation, the offer must be removed/replaced before the briefing is shown.

## 9.5 Field Order UI

Each card displays:

- order name;
- one-sentence objective;
- broad route/room requirement;
- risk tag (Low / Moderate / High) based on authored encounter/environment change;
- reward amount;
- completion progress while in the dungeon.

Do not show secret spawn coordinates or exact hidden loot. Once accepted, the order appears in a compact HUD tracker. It can be collapsed but not abandoned for a reward exploit.

---

# 10. Optional rooms and rare discoveries

## 10.1 Optional content rotation

Every run should include at least one optional room or side-room opportunity after the midpoint. A run may include two if the room count remains in range.

The optional-room selector chooses from compatible authored nodes. It must consider topology, Field Order requirements, incident compatibility and recent history.

Minimum optional-room pool:

| Optional room ID | Theme | Main purpose | Risk/reward |
|---|---|---|---|
| `room_salvage_cache` | Storage pocket / debris | Credits, Mechanical Salvage, ammo | Low/moderate risk; small resource reward |
| `room_specimen_vault` | Glass containment cells | Rare biological/hybrid specimen container | High risk; research-oriented reward |
| `room_observation_theatre` | Glass partitions and control booth | Terminal log, line-of-sight puzzle and possible specimen cache | Moderate risk; information/research reward |
| `room_flooded_utility` | Shallow water, metal grates and breaker panel | Environmental interaction using v0.4 water/electricity rules | Moderate/high risk; salvage or supply cache |
| `room_quarantine_annex` | Spore vent, sealed doors and contaminated storage | Spore suppressant/sample opportunity | High risk; biological resource reward |
| `room_abandoned_infirmary` | Medical cabinets, beds and damaged equipment | Field Medkit or medical resource cache | Low/moderate risk; limited healing supply |

These are optional content roles/templates. Reuse existing Annex prop sprites, material rules and enemy archetypes. Do not build a new dungeon or new enemy species for these rooms.

## 10.2 Rare discovery rules

- Optional rooms may contain a guaranteed unique cache per run, but a cache's content is selected from a small data-driven reward table.
- Do not give out unique progression-critical items from a random table unless the generator guarantees the item is available elsewhere.
- A rare discovery may be a sample bundle, salvage, ammunition, a medical consumable, a research log or a known-protocol clue.
- Research unlocks and blueprints remain controlled by v0.3 rules. Do not randomly grant an unlocked recipe just because the player opened a chest.
- Archive Tablet and Core Specimen remain boss-linked as previously defined. Do not put them into ordinary loot tables.
- Do not make the same optional room or reward cache appear in every run.

## 10.3 Room-specific reward tables

Use `LootTableData` with weighted entries and guaranteed entries. Each table should have:

- stable ID;
- allowed room tags;
- guaranteed entries;
- weighted optional entries;
- min/max selection count;
- stack quantity range;
- per-run unique cap;
- progression safety flags.

Weighted choice is deterministic from `loot_seed` and room node ID. It must not affect guaranteed sample drop rules needed by v0.3 research.

## 10.4 Guaranteed research availability

Replayability cannot make v0.3 research unfinishable because the selected route omitted a sample source.

Preserve these availability requirements:

- Fungal Tissue remains obtainable from biological enemies/containers.
- Drone Processor remains obtainable from Security Drones/mechanical containers.
- Hybrid Sample remains obtainable from Grafted Sentinels or the Specimen Vault.
- Spore Sac remains obtainable from Spore Lobbers or biological containers.
- Dense Tissue remains obtainable from Containment Brutes.
- Core Specimen and Archive Tablet remain guaranteed boss rewards.

If a route topology or encounter pack omits a particular archetype from mandatory rooms, ensure a guaranteed optional/room container source or later repeat expedition opportunity. A Field Order can never be the only path to a required v0.3 recipe input.

---

# 11. Environmental and room incidents as replayability content

## 11.1 Use v0.4 simulation, not one-off scripts

Facility incidents and room events must use the existing EnvironmentSystem, MaterialResolver, ReactionResolver, GasSystem, LiquidSystem, FireSystem, ThermalSystem and ElectricalSystem. They may place a source, set a device state or activate an authored hazard field. They must not directly subtract HP or bypass shared turn order.

## 11.2 Incident placement algorithm

1. Select the incident from the run seed and recent incident history.
2. Query the selected topology for compatible room nodes and markers.
3. Select one or two valid nodes.
4. Validate the source/device, hazard footprint, countermeasure and mandatory path.
5. Check combined encounter threat with the selected encounter pack and Field Order.
6. Commit the incident to the manifest.
7. If validation fails, attempt another compatible node; if none exist, select another incident.
8. If all incident options fail, use `incident_routine_operations` (no modifier) and log a debug warning.

## 11.3 Event composition limits

- One major Facility Incident per run.
- At most two room nodes affected.
- At most one active high-damage environmental source introduced solely by the incident in a single room.
- Existing authored room hazards still function normally.
- Incident may replace a default room hazard rather than stack another on top.
- Do not allow one incident to disable the player's firearm, movement or all interaction options.

---

# 12. Boss arena variation without boss creep

## 12.1 Boss remains the Rooted Custodian

The Rooted Custodian retains its v0.2 HP, attack patterns, telegraph rules and reward. v0.6 does not add boss phases, random damage or new attack buttons.

## 12.2 Arena variants

Add three arena templates/arrangements that use the same boss and same attack rules:

| Variant | Arena change | Tactical difference |
|---|---|---|
| `arena_conduit_floor` | Exposed conductive conduit cells around selected lanes | Electrical/environment awareness matters; telegraphs remain readable |
| `arena_containment_pillars` | More pillars/cover with alternate walkable lanes | Sightlines and movement paths differ |
| `arena_flooded_perimeter` | Shallow water on selected perimeter cells and a safe central path | Water/electricity properties matter; boss telegraphs remain avoidable |

Constraints:

- The player starts on a safe cell with multiple valid movement options.
- Boss telegraph shapes fit within the arena.
- Mandatory route from entry to boss is clear.
- Arena hazards cannot begin active under the player spawn.
- Environmental hazards are visible/inspectable before they damage the player.
- The same boss HP/damage values apply in all variants.

---

# 13. Expedition Map, Briefing and UX

## 13.1 Expedition Briefing

A new Briefing panel is part of the v0.5 Expedition Preparation flow, not a separate progression system.

Show:

- `Mycelium Annex` name and short objective;
- selected route topology's high-level identity (not exact map);
- the Facility Incident and its known broad effect;
- biological/mechanical branch resource profiles;
- three offered Field Orders and `No Order`;
- selected v0.5 loadout preset;
- selected Gym training focus;
- weapon, ammunition, medkits and packed consumables;
- one final `Launch Expedition` button.

Do not display a complete unvisited map. The topology is an implementation choice, not an out-of-world level-select preview.

## 13.2 In-dungeon map

Extend the existing discovered map UI:

- current room and visited room nodes;
- discovered connectors and branch junctions;
- known optional route markers after they are discovered;
- current Field Order progress;
- Field Requisition location once discovered;
- boss icon only after the boss route is discovered or according to existing map knowledge rules;
- unknown connectors shown as unexplored, not as detailed room layouts.

The map should not reveal enemy positions outside current line of sight, hidden room contents or loot.

## 13.3 Field Order tracker

Compact tracker shows:

- objective name;
- progress (`1/2 relays activated`);
- optional reminder when approaching a compatible room;
- completed state (`Objective secured — extract to receive payout`).

Do not show an objective marker through walls if the device has not been discovered. Do not reveal secret optional room contents.

## 13.4 Environmental incident communication

- Show a single incident card in the briefing.
- When entering an affected room, show a small room event notification.
- The combat/event log records relevant incident activation and player countermeasure.
- Inspecting the source/field shows its state and known properties.
- Use icons + labels/patterns, not colour alone.

## 13.5 Expedition Debrief

Split debrief into clear groups:

**Expedition:** run number, seed, topology, selected branch, incident, Field Order.  
**Exploration:** rooms visited, optional rooms entered, route nodes discovered.  
**Combat:** enemies encountered/defeated by archetype, damage dealt by method, boss outcome.  
**Supplies:** ammunition fired, reloads, medicine and consumables used, purchases at Field Requisition.  
**Research:** secured samples, new catalogue entries, environmental observations.  
**Economy:** run credits earned/spent/lost/banked, Field Order payout.  
**Highlights:** 1–3 notable events (e.g. disabled vent, shocked drone through water, found optional specimen cache).

Death and extraction views must use accurate existing persistence semantics. If a sample was secured immediately on pickup, it appears under secured discoveries even if the player later died.

## 13.6 Expedition Archive

Add a local `Expedition Archive` accessible from Headquarters.

- Store the most recent 10 completed expedition summaries.
- Store run seed, topology, selected branch, incident, Field Order, outcome, rooms visited, boss state and key resource/combat totals.
- Show one compact row per run and a detail view.
- Allow sorting newest first; no complex charting is required.
- Do not upload analytics or transmit data externally.
- The Archive is a personal history tool, not a leaderboard.
- When the eleventh run is added, remove the oldest summary after saving the new one.
- Archive entries should not duplicate or own the campaign's specimen/resource inventory.

---

# 14. Godot architecture and data contracts

Use current project naming and architecture where it is sound. The following names describe responsibilities, not mandatory exact filenames.

## 14.1 `DungeonTopologyData`

Suggested fields:

- `id`, `display_name`, `description`;
- `node_definitions`;
- `edge_definitions`;
- `mandatory_node_roles`;
- `optional_node_roles`;
- `route_branch_options`;
- `room_count_min`, `room_count_max`;
- `compatible_incident_ids`;
- `compatible_field_order_ids`;
- topology weight/anti-repeat metadata.

## 14.2 `RoomTemplateData`

Suggested fields:

- `id`, `room_role_id`, `geometry_family`;
- logical dimensions and walkable footprint reference;
- connector positions/directions;
- prop arrangement IDs;
- spawn marker data;
- loot marker data;
- environmental source/device markers;
- compatible encounter IDs;
- allowed incident tags;
- allowed Field Order objective markers;
- camera bounds and validation constraints.

## 14.3 `EncounterPackData`

Suggested fields:

- `id`;
- array of enemy definitions and counts;
- threat cost/budget;
- required room tags;
- forbidden room tags;
- spawn formation ID;
- minimum marker count;
- branch affinity;
- optional role-repeat weight/cooldown;
- optional hazard/incident compatibility.

## 14.4 `FacilityIncidentData`

Suggested fields:

- `id`, display name, briefing description;
- allowed room roles/tags;
- required room markers;
- typed source/device state changes;
- affected room count min/max;
- countermeasure description;
- incompatible incident/order tags;
- optional debrief highlight key.

Do not place direct HP damage in this resource. It places sources/states that v0.4 systems resolve.

## 14.5 `FieldOrderData`

Suggested fields:

- `id`, display name, briefing description;
- objective type and objective data;
- route/room role requirements;
- required markers/devices;
- optional room/encounter/incident modifier;
- credit reward and optional existing-item reward;
- risk label;
- prerequisite research/project IDs;
- compatibility tags;
- completion conditions.

Field Order objectives should use typed objective definitions (collect item quantity, activate device count, disable source count, search terminal count, visit room role + interact) rather than a custom branch in a monolithic `RunController` for every order.

## 14.6 `ExpeditionManifest`

Serializable run-generation result. It is the source of truth for the current run's selected graph, templates, encounters, incidents, Field Order, loot and arena variant.

## 14.7 `ExpeditionSummaryData`

Serializable record for the last 10 completed runs. This is debrief history and must not reference live Node instances.

## 14.8 Runtime responsibilities

| Component | Responsibility | Must not own |
|---|---|---|
| `RunGenerationService` | Seed streams, topology selection, template selection, validation and manifest creation | Enemy AI or UI presentation |
| `DungeonGraphBuilder` | Assemble a graph from the selected topology and compatible room roles | Unrestricted random maze generation |
| `RoomPopulationDirector` | Select encounter/prop/loot arrangements within budgets | Enemy HP/damage scaling by run number |
| `IncidentResolver` | Apply Facility Incident changes to compatible room runtime states | Direct damage or one-off room scripts |
| `FieldOrderService` | Validate offers, track objective progress and grant extraction payout | Persistent specimen inventory ownership |
| `ExpeditionBriefingUI` | Display incident, order offers and branch profile | Mutating campaign inventory directly |
| `ExpeditionDebriefService` | Build accurate summary from RunState/events | Recomputing or changing combat outcomes |
| `ExpeditionArchive` | Store/read last 10 summaries | Duplicating campaign progression data |
| `ContentRegistry` | Load/validate topology/template/encounter/incident/order Resources | Runtime state generation |
| `SaveManager` | Persist active manifest and completed summaries | Re-running random generation on load |

## 14.9 Signals / event contract

Use existing signals where possible; add only needed events:

- `expedition_manifest_created`;
- `room_node_discovered`;
- `room_node_entered`;
- `branch_selected`;
- `encounter_assigned` / `encounter_resolved`;
- `facility_incident_applied`;
- `field_order_progress_changed`;
- `field_order_completed`;
- `expedition_ended`;
- `expedition_summary_created`;
- `expedition_archive_updated`.

The UI listens and formats information. It does not calculate objective completion by scraping visible labels or directly editing RunState.

---

# 15. Save, persistence and migration

## 15.1 Active expedition state

Persist:

- active run seed and generation version;
- complete ExpeditionManifest;
- current selected branch and player room/position;
- current world turn and existing actor/entity runtime state;
- room visited/discovered state;
- selected Field Order and objective progress;
- incident device/source state and active environment state via v0.4 schema;
- loot/container searched/open state;
- run credits, ammunition/medicine and current inventory according to existing v0.2 rules;
- RNG stream state only if the generator or gameplay uses ongoing random rolls after launch; otherwise generation decisions are already committed in the manifest.

Save only at a completed turn boundary after environment resolution. Never regenerate the map on load.

## 15.2 Campaign persistence

Preserve existing v0.2–v0.5 state:

- banked credits;
- secured specimens/materials;
- Survey/Characterization knowledge;
- recipes, discoveries and Notebook;
- laboratory equipment/protocols;
- owned modules and equipped loadout;
- mutations and conditioning;
- learned spells/attunements;
- weapons and HQ ammo stock;
- facility projects;
- Gym training focus;
- loadout presets;
- settings.

Add:

- expedition index;
- recent generation signatures (last 3 runs);
- current/last ExpeditionManifest as required by save state;
- selected/active Field Order for the current run;
- completed Expedition Archive summaries (last 10).

## 15.3 Death and extraction

Do not change the v0.2 persistence rules.

**On death:**
- stop enemy/environment turns;
- finalize debrief with death outcome;
- grant no Field Order extraction payout;
- preserve secured samples/research/permanent unlocks as already defined;
- lose unsecured run credits and expedition ammunition/consumables according to existing rules;
- restore HP at Headquarters;
- add the run summary to Expedition Archive.

**On successful extraction:**
- bank remaining run credits according to existing rules;
- return unused expedition ammunition to Headquarters stock according to existing rules;
- preserve secured samples/research;
- grant completed Field Order reward atomically;
- restore HP at Headquarters;
- add the run summary to Expedition Archive.

## 15.4 Save version migration

- Increment the save schema version.
- Add `expedition_index = 0` or the next safe value based on existing campaign run history.
- Initialize recent-generation history as empty for old saves.
- Initialize Expedition Archive as empty if no compatible run history exists.
- Preserve all existing v0.2–v0.5 inventory, unlocks, settings and current campaign data.
- Do not charge again for existing projects, modules, recipes or loadout preset features.
- A v0.5 active run, if supported, must continue from its saved room graph/room states; do not replace it with a generated v0.6 map.
- Back up the save before migration and add tests for each supported prior schema.

---

# 16. Implementation work packages

Implement in dependency order. Do not add all variation layers in one large pass.

## WP0 — Baseline, compatibility and telemetry audit

1. Inspect the current project and Godot version.
2. Run all v0.2–v0.5 tests and record failures.
3. Inspect graph generation, templates, encounter packs, room population, Field Requisition, RunState, Field Order/project architecture and save schema.
4. Confirm whether the v0.5 Expedition Briefing already exists; extend it rather than duplicating it.
5. Confirm current sample/drop guarantees and boss/extraction rules.
6. Create v0.6 branch/checkpoint.

**Exit:** existing v0.5 expedition and HQ progression still pass before replayability changes.

## WP1 — Deterministic seed streams and manifest

1. Add stable `run_seed` and generation version.
2. Add independent subsystem seed derivation.
3. Define `ExpeditionManifest` and serialization.
4. Add fixed-seed debug launch.
5. Add deterministic generation tests.

**Exit:** same seed + same content version produces identical manifest output.

## WP2 — Three topology variants and graph validation

1. Preserve the current route as Topology A.
2. Add Topology B and C from Section 5.
3. Validate mandatory anchors, room count, connectors, branch reachability, shop, boss and extraction.
4. Add anti-repeat topology selection.
5. Add fallback topology if all candidates fail.

**Exit:** each topology generates valid routes and never soft-locks the run.

## WP3 — Room template library and room composition

1. Inspect existing room scenes/templates and count meaningful variants.
2. Reuse current room assets and create at least 18 compatible room templates/arrangements.
3. Add template compatibility fields and marker validation.
4. Add prop arrangement variation.
5. Add anti-repeat template selection and geometry pacing constraints.

**Exit:** one run uses varied geometry and meaningful room layouts; no consecutive template duplication.

## WP4 — Encounter director and pack variety

1. Preserve existing encounter packs.
2. Add six variation packs from Section 7.
3. Add enemy threat-cost fields if not already present.
4. Implement room compatibility and threat budget selection.
5. Add spawn formation marker assignment.
6. Add recent-pack/dominant-role anti-repeat logic.
7. Verify the 16–22 placement target and first-run fairness.

**Exit:** mixed enemy groups are varied and valid without stat scaling.

## WP5 — Facility Incidents

1. Add `FacilityIncidentData` resources.
2. Implement the five incident definitions.
3. Add compatibility checks and two-room placement cap.
4. Apply effects only through v0.4 environment/device systems.
5. Add briefing cards and room-entry notifications.
6. Add incident fairness and countermeasure tests.

**Exit:** exactly one readable incident is generated per run (or routine fallback) and can be understood/countered.

## WP6 — Field Orders

1. Add six `FieldOrderData` definitions.
2. Implement three-offer selection plus No Order.
3. Verify room/marker compatibility before showing offers.
4. Implement objective progress from authoritative game events.
5. Add payout on successful extraction only.
6. Add tracker UI and debrief results.

**Exit:** all six Field Orders can be accepted, tracked and completed through normal gameplay without bespoke UI logic per objective.

## WP7 — Optional room/reward rotation

1. Add/validate optional room pool from Section 10.
2. Add compatible room template and encounter selection.
3. Add deterministic LootTableData resources.
4. Verify v0.3 sample/recipe availability guarantees.
5. Add optional-room map discovery and reward summary.

**Exit:** at least one optional room appears per run and meaningful reward/risk varies.

## WP8 — Boss arena variation

1. Add three compatible boss arena templates/arrangements.
2. Validate boss footprint and all existing telegraphs in every variant.
3. Place only permitted environmental features.
4. Preserve boss HP, attack definitions, rewards and AI priority.

**Exit:** boss encounters have environmental/layout variation without new boss mechanics or unfair starts.

## WP9 — Debrief, Expedition Archive and final polish

1. Build summary from RunState/event log.
2. Add accurate secured/lost resource categories.
3. Add last-10-run Expedition Archive.
4. Add briefing/map/order/incident UX.
5. Add save migration and deterministic mid-run load tests.
6. Run full regression and multi-run playtest.

**Exit:** players can complete three consecutive expeditions and see meaningful, recorded differences between them.

---

# 17. Acceptance tests

## 17.1 Determinism and manifest

- [ ] Same run seed and generation version produce identical topology, room templates, encounter packs, incident, Field Order offers and loot selection.
- [ ] Different subsystem random streams prevent an added loot entry from reshuffling topology.
- [ ] Run manifest stores all committed generation decisions.
- [ ] Saving/reloading mid-run restores the same manifest and current room state.
- [ ] Fixed-seed debug mode works and is not exposed as a normal player feature.
- [ ] Generation version is stored and old active runs are not regenerated.

## 17.2 Route topology

- [ ] All three topologies load and pass graph validation.
- [ ] Every topology preserves Entry, Research Hub, Field Requisition, Checkpoint/Containment, Boss and Extraction.
- [ ] Biological and mechanical resource sources remain obtainable in every topology over main/optional route availability.
- [ ] At least one optional room is reachable per run.
- [ ] Field Requisition is safe and reachable.
- [ ] Boss and extraction remain mandatory/reachable.
- [ ] No invalid connector, unreachable required console or spawn-marker collision occurs.
- [ ] A fallback topology loads if generated candidates fail.

## 17.3 Anti-repeat and room variation

- [ ] Consecutive runs avoid the same topology when alternatives exist.
- [ ] Consecutive runs avoid repeating the same incident when alternatives exist.
- [ ] Adjacent room nodes do not use the same template.
- [ ] No more than two consecutive rooms share one geometry family.
- [ ] At least three geometry families appear per complete run.
- [ ] Room variants differ in at least three gameplay-relevant criteria, not only decals/lighting.
- [ ] No repeated arrangement causes required content or connectors to become unreachable.

## 17.4 Encounter director

- [ ] Existing packs remain loadable.
- [ ] Six new packs load and validate.
- [ ] A selected pack fits room threat budget and available spawn markers.
- [ ] No identical pack appears in consecutive combat rooms.
- [ ] No exact composition repeats in three consecutive combat rooms.
- [ ] At least four enemy archetypes appear in a standard full expedition where routes allow.
- [ ] At least one mixed-role encounter appears on the mandatory route.
- [ ] Introductory room remains low threat.
- [ ] Safe rooms remain enemy-free.
- [ ] Population remains near 16–22 regular placements across a complete visited route.
- [ ] Enemy HP/damage do not scale with expedition count.

## 17.5 Facility Incidents

- [ ] Exactly one incident or routine fallback is committed per new run.
- [ ] Incident preview is visible before expedition launch.
- [ ] Incident affects at most two room nodes.
- [ ] Incident uses v0.4 environment/device systems.
- [ ] Incident has a readable countermeasure.
- [ ] Incident cannot damage the player before a fair opportunity to inspect/act.
- [ ] Incident cannot block the mandatory route, boss or extraction.
- [ ] Incident and Field Order modifiers cannot exceed the configured room threat budget.

## 17.6 Field Orders

- [ ] Three distinct compatible offers plus No Order appear at briefing.
- [ ] Player can decline all Field Orders.
- [ ] Exactly one order can be active per run.
- [ ] Objective progress counts only current-run events, not old inventory.
- [ ] Device/container objectives count unique IDs once.
- [ ] Incompatible orders are filtered before display.
- [ ] Completed order displays `Extract to receive payout`.
- [ ] Successful extraction grants correct reward exactly once.
- [ ] Death grants no extraction payout.
- [ ] Orders never gate the boss or main route.

## 17.7 Optional rooms and loot

- [ ] At least one optional room is present in every valid run.
- [ ] Optional room content rotates when alternatives exist.
- [ ] Optional rooms are not required for the main boss/extraction path.
- [ ] Loot selections are deterministic for the run seed.
- [ ] v0.3 research input sources remain obtainable; no recipe becomes impossible due to route selection.
- [ ] Archive Tablet and Core Specimen remain boss-linked.
- [ ] Unique progression items cannot be permanently lost due to an invalid random loot selection.

## 17.8 Boss arena

- [ ] All three boss arena variants can load.
- [ ] Existing Rooted Custodian telegraphs fit each layout.
- [ ] Player starts on a safe cell with multiple valid movement options.
- [ ] No arena hazard starts under the player.
- [ ] Boss HP, attacks and rewards remain unchanged.
- [ ] Environmental effects use v0.4 shared rules.

## 17.9 Debrief and archive

- [ ] Debrief records correct route topology, branch, incident and Field Order.
- [ ] Death/extraction resource summaries follow the actual persistence rules.
- [ ] Secured specimens are never displayed as lost.
- [ ] Ammunition, consumables and run credits are summarized accurately.
- [ ] Last 10 runs appear in Expedition Archive.
- [ ] Archive does not duplicate campaign inventory or project unlocks.
- [ ] The oldest summary is pruned when a new entry would exceed 10.

## 17.10 End-to-end replayability

- [ ] Complete at least three consecutive expeditions using the same campaign.
- [ ] At least two different topologies occur when valid alternatives exist.
- [ ] At least two different incidents occur when valid alternatives exist.
- [ ] Room geometry/encounters/optional rooms meaningfully differ.
- [ ] Player can choose a branch and accept/decline a Field Order.
- [ ] The player can use existing v0.3–v0.5 progression choices in preparation.
- [ ] The game remains fair and understandable without a new difficulty scaling system.

---

# 18. Playtest metrics and balance questions

Use local run summaries and debug logs only. Do not add remote analytics or external telemetry collection.

Track:

- run seed and generation version;
- topology ID and selected branch;
- room template sequence and geometry-family sequence;
- encounter pack IDs and enemy placements;
- incident ID and affected room nodes;
- Field Order offers/selected order/completion;
- rooms visited/skipped;
- optional rooms discovered/entered;
- enemy archetypes encountered/defeated;
- boss result;
- resource samples secured;
- credits earned/spent/lost/banked;
- ammo fired/reloaded/remaining;
- medicine/consumables used;
- environment reactions triggered;
- player death location/cause or extraction;
- time spent in combat vs. exploration vs. Headquarters (local debug only; no online analytics).

Playtest questions:

1. Do three consecutive runs feel meaningfully different without making the Annex unrecognizable?
2. Does the player understand the risk/resource identity of the biological and mechanical branches?
3. Are Field Orders optional objectives that add purpose, rather than chores that must be completed every run?
4. Are incident conditions interesting and counterable, rather than random punishment?
5. Does room geometry actually change combat decisions?
6. Do encounter packs create different tactical situations without increasing enemy counts excessively?
7. Are optional rooms worth exploring often enough?
8. Does the generator preserve guaranteed access to existing research samples?
9. Is the Field Requisition room still useful across different routes?
10. Does the Expedition Archive help the player notice and remember differences between runs?
11. Do the new variation systems create unfair combinations or inaccessible objectives?
12. Can the player prepare using v0.5 systems without spending too much time in the briefing UI?
13. Does replayability encourage the player to experiment with Laboratory, modules, Gym focus and magic?
14. Is the same boss still interesting across three arena layouts without adding new attack complexity?

If the player feels overwhelmed by too many modifiers, reduce the number of simultaneous run variation layers. The target is one topology, one incident, one optional order and one or two optional rooms per expedition—not a stack of six global mutators.

---

# 19. Explicitly out of scope for v0.6

Do not implement these in this pass:

- a second dungeon, overworld or additional major biome;
- a second boss or full boss phase system;
- new enemy species or a large enemy stat progression system;
- infinite procedural map generation or random maze construction;
- run-count-based enemy HP/damage scaling;
- a new difficulty currency, research currency or meta-progression currency;
- a large quest journal/faction reputation/branching narrative campaign;
- more than one active Field Order per run;
- multiple simultaneous Facility Incidents;
- daily/weekly/time-limited contracts;
- online leaderboards, cloud analytics or share codes as a player-facing feature;
- a new permanent skill tree or more HQ project categories;
- a new survival meter or combat resource;
- random destruction of unique progression items;
- new weapon/magic systems solely to create variety;
- procedural boss attacks that cannot be reliably telegraphed;
- permanent environmental changes to the Annex between separate expeditions.

---

# 20. Definition of done

v0.6 is complete when:

1. The existing Mycelium Annex has three validated route topology variants.
2. The room template library contains at least 18 meaningful geometry/layout templates using the existing art and room-role identity.
3. Room and prop arrangement selection is deterministic and constrained by role/marker compatibility.
4. Existing encounter packs remain and at least six new encounter pack definitions remix the existing enemy roster.
5. Encounter selection uses room compatibility and threat budgets, not run-count stat scaling.
6. A normal full expedition retains approximately 16–22 regular enemy placements across the visited route and contains mixed enemy roles.
7. Exactly one Facility Incident or routine fallback is selected per run, shown in the briefing, and counterable through existing systems.
8. The player can accept one of six Field Orders or decline; objectives are tracked through authoritative game events and pay out on successful extraction only.
9. At least one optional room is available in every valid run, with rotating risk/reward content.
10. Existing v0.3 sample/recipe availability and v0.2 boss progression cannot be broken by random generation.
11. The Rooted Custodian has three arena layout variants while retaining existing HP, attacks and rewards.
12. The Expedition Briefing, map, Field Order tracker, debrief and last-10-run Expedition Archive work.
13. Run generation is deterministic and its manifest is saved; reload never regenerates the current expedition.
14. Existing v0.2–v0.5 systems, saves, equipment, research and Headquarters projects remain intact.
15. A player can complete three consecutive expeditions that differ in route, room arrangement, encounter composition, incident or objective, while retaining fair and readable gameplay.

---

# 21. Final implementation guidance

**Do not confuse replayability with randomness.** Randomly shuffling enemies into rooms is not enough. The player should experience different route choices, room silhouettes, tactical sightlines, environmental states, optional objectives and rewards.

**Keep the Annex authored.** Build a handful of reliable graph topologies and room templates. A coherent facility with controlled variation is preferable to a random maze that loses its identity.

**Do not scale enemies to the player's expedition count.** Let difficulty emerge from encounter composition, geometry, incident context and the player's decisions. Preserve readable enemy stats and telegraphs.

**Keep optional objectives optional.** Field Orders reward a chosen challenge; they do not become mandatory chores or block the main route.

**Protect research progression.** Randomized routes and loot must not make v0.3 recipes or the first magic unlock impossible to obtain.

**Use existing systems.** v0.6 should make the player use the tools already built: firearms, active abilities, medicine, modules, mutations, magic, environmental properties, laboratory research and Headquarters preparation.

The intended result is that the player returns from an expedition thinking:

*“That run went through the maintenance wing, the next one might take me through the greenhouse. The facility power was unstable last time, and I took a Field Order to restore the relays. Maybe next time I'll prepare for the spore bloom and search the specimen vault.”*

That is the replayability goal for Specimen Zero v0.6.
