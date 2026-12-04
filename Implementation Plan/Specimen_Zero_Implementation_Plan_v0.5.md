# SPECIMEN ZERO
## Detailed Implementation Plan — v0.5: Headquarters Progression

**Document type:** Prototype implementation plan / engineering handoff  
**Project:** Specimen Zero  
**Target engine:** Use the Godot version already configured in the project; do not upgrade the engine as part of this pass.  
**Game format:** Single-player, turn-based, top-down, grid-based science-fantasy roguelite  
**Primary dungeon:** The Mycelium Annex  
**Status:** Proposed implementation pass following v0.4  
**Companion documents:** `Specimen_Zero_Prototype_GDD_v0.1.docx`, `Specimen_Zero_Prototype_Implementation_Spec_v0.1.md`, and `Specimen_Zero_Implementation_Plan_v0.2.md` through `Specimen_Zero_Implementation_Plan_v0.4.md`  
**Purpose:** Turn Headquarters into a coherent long-term progression hub. Connect research, physical training, mutations, modular equipment, magic, weapon ownership, ammunition supply and expedition preparation into a clear, persistent player-development loop.

---

# 0. Executive brief

## 0.1 What v0.5 must accomplish

v0.2 made the Mycelium Annex a more complete expedition. v0.3 made specimens, analysis, experimentation and manufacturing meaningful. v0.4 expanded the dungeon into a bounded systemic environment where materials, liquids, gases, heat, fire, cold and electricity interact through shared rules.

v0.5 focuses on the place the player returns to between expeditions: **Headquarters**.

Headquarters should no longer feel like a set of disconnected menus that happen to share a background. It should be the scientist's persistent base of operations: a place where discoveries become permanent capabilities, where the player develops a preferred build, and where each expedition can be prepared deliberately.

The player should be able to:

1. understand their current character build at a glance;
2. see which research and discoveries have become available;
3. develop physical capabilities at the Gym;
4. accept permanent biological adaptations through the Laboratory;
5. manufacture and equip replaceable cybernetic/technological modules;
6. develop the first magical ability through the Library without making magic a normal shop item;
7. maintain weapons, ammunition stock and supply preparation through the Armory;
8. invest persistent credits and materials into useful Headquarters projects;
9. save and recall a small number of expedition loadout presets;
10. see the base visually reflect major upgrades and discoveries.

The central design goal is **meaningful preparation, not an endless upgrade treadmill**. Long-term progression should open new playstyles and choices. It should not simply inflate every statistic until earlier systems stop mattering.

## 0.2 What v0.5 adds

- A consolidated Headquarters overview and facility navigation flow.
- A persistent Character Profile / Build Summary.
- A unified Headquarters Project Board with prerequisites, costs and unlock states.
- A clear distinction between permanent conditioning, permanent mutations, replaceable modules, learned spells and owned equipment.
- A small Gym training-focus system that allows the player to choose a preparation bonus for the next expedition.
- A small number of additional permanent Headquarters projects for the Armory and Library.
- Ammunition fabrication from existing mechanical salvage after an Armory upgrade.
- Loadout presets that store weapons, modules, abilities and expedition supplies.
- A final expedition-readiness check that prevents accidental launches with an invalid or incomplete loadout.
- Visual/base-state upgrades tied to already-unlocked equipment and completed projects.
- Versioned save migration and acceptance tests.

## 0.3 What v0.5 does not add

Do not add a new dungeon, boss or major enemy roster. Do not make v0.5 another research-discovery phase; v0.3 owns the research system. Do not expand the world simulation; v0.4 owns the bounded environmental simulation. Do not create a large RPG skill tree, a new research currency, a hunger/fatigue loop, an injury simulator or a large base-building construction mode.

The intended outcome is a deeper and more satisfying return-to-base loop using systems already present in the project.

## 0.4 Preconditions and implementation-agent instructions

Before editing:

1. Create a source-control branch or complete project backup from the completed v0.4 state.
2. Run the full v0.2, v0.3 and v0.4 test suites and record the baseline.
3. Inspect the actual Headquarters, Laboratory, Gym, Library, Armory, Fabrication and Expedition Preparation scenes/scripts.
4. Inspect current persistent campaign fields, module ownership/equipment, mutations, abilities, spells, credits, ammunition stock, consumables, sample inventory and save version.
5. Preserve all canonical IDs already present in the project. Do not rename existing upgrades, modules, weapons, spells, recipes or saved unlocks to match this document.
6. Migrate existing saves; do not require a fresh campaign.
7. Do not rewrite v0.3's ExperimentResolver or v0.4's EnvironmentSystem as part of v0.5.
8. Do not add facility upgrades that make an already-unlocked v0.2–v0.4 feature unavailable. Existing facilities remain functional from the start.
9. Put new project costs, effects, prerequisites and facility requirements in Resources/configuration, not UI conditionals.
10. Treat all numerical costs and effects introduced here as provisional prototype defaults. Preserve earlier established values unless explicitly superseded after a documented balance decision.

---

# 1. Design pillars and locked continuity

## 1.1 Headquarters design pillars

### A. The base is a place, not just a menu

The player should navigate a compact top-down Headquarters space with visible stations and rooms. Each station opens a focused panel. The base does not need to be a large explorable dungeon; it should be small, legible and quick to use.

### B. Each facility has a distinct responsibility

| Facility | Primary responsibility | It should not become |
|---|---|---|
| Laboratory | Specimen analysis, experimentation, research results, biological adaptations and fabrication | A generic all-purpose upgrade shop |
| Gym | Permanent physical conditioning and one selectable training focus | A combat minigame or skill tree with dozens of nodes |
| Library | Recovered texts, language/knowledge progression and magic | A normal spell vendor |
| Armory | Firearms, weapon ownership, ammunition stock and ammunition fabrication | A random loot/gacha shop |
| Expedition Preparation | Final loadout, supply transfer, presets and readiness checks | A separate character progression system |
| Project Board | Overview of available Headquarters investments | A second currency or XP system |

### C. Progression systems remain distinct

- **Conditioning** changes baseline physical capabilities permanently.
- **Mutations** are permanent biological adaptations unlocked by research and accepted at the Laboratory.
- **Modules** are replaceable equipment occupying body slots.
- **Magic** is learned from recovered texts through the Library and is not purchased as ordinary equipment.
- **Weapons and consumables** are owned/purchased/fabricated items.
- **Facility projects** improve the Headquarters services or unlock a new preparation capability.
- **Training focus** is a selected temporary preparation bonus for the next expedition; it is not a permanent mutation or module.

Do not merge these categories into one generic skill tree.

## 1.2 What v0.5 inherits unchanged

| Area | Locked rule |
|---|---|
| Camera and map | Top-down 2D, cardinal grid, rooms and corridors. No side-scrolling or isometric conversion. |
| Time | Turn-based. One authoritative `TurnManager`. Headquarters interactions are outside dungeon turn simulation. |
| Combat | Bump-to-melee, separate firearm targeting, finite ammunition and active abilities. |
| Defense | No Guard, Block, Brace, parry stance or universal damage-reduction action. |
| Survival | Finite Field Medkits during expeditions; automatic full HP recovery at Headquarters after death/extraction. |
| Weapons | Existing Service Pistol and Breach Shotgun remain. Preserve their live values and ammo IDs. |
| Abilities | Repulsor Burst, Overclock Strike and Arcane Pulse retain their current definitions. |
| Body modules | Head, Torso, Arm and Legs slots; one module per slot; modules are swappable at Headquarters. |
| Mutation | Conductive Graft remains a permanent biological adaptation when accepted. Do not retrofit it into a removable equipment slot. |
| Research | v0.3 specimen catalogue, Survey/Characterization, protocols, experiments, notebook, blueprints and fabrication remain. |
| Environment | v0.4 materials, field states, liquids, gases, heat, fire, cold and electricity remain. |
| Persistence | Secured specimens, research, blueprints, owned modules, banked credits and HQ ammunition stock remain persistent under current save rules. |
| Dungeon | Mycelium Annex remains the only playable dungeon in this pass. |

## 1.3 v0.5 balance principle

Do not make every permanent upgrade mandatory. A player with only the basic Headquarters should still be able to enter and complete the Annex. Upgrades provide alternative builds, comfort, efficiency and specialization, not a hard stat wall.

Every upgrade must answer at least one of these questions:

- Does it give the player a new tactical option?
- Does it make an existing choice more interesting?
- Does it support a different build preference?
- Does it improve preparation or reduce unnecessary friction?
- Does it give a meaningful long-term target without demanding repetitive grinding?

If an upgrade only adds a tiny percentage bonus with no visible change in play, defer it.

---

# 2. Headquarters structure and navigation

## 2.1 Headquarters as a compact hub

Build one compact, top-down Headquarters scene. The layout can visually suggest an underground research station or retrofitted industrial bunker. Use a small number of connected rooms/areas rather than a large free-roaming base.

Recommended visible areas:

1. **Central Operations Room** — main arrival point, Project Board and expedition gate.
2. **Laboratory** — specimen catalogue, analyzer, experiment bench and fabrication.
3. **Gym** — conditioning and training-focus selection.
4. **Library** — Archive Tablet, recovered texts and magical study.
5. **Armory** — firearm locker, ammunition stock and fabrication press after unlock.
6. **Augmentation Rack** — visual station near Laboratory/Armory for module loadout and body profile.

The Expedition Preparation screen may be opened from the Operations Room. It does not need its own physical room.

## 2.2 Navigation requirements

- Use the existing project camera and grid scale.
- Each facility has a clear door/entrance marker and an interaction point.
- The player can reach all essential stations without navigating an unnecessarily large map.
- Interacting with a station opens its panel; closing the panel returns the player to the same hub location.
- Headquarters has no enemy phase, environmental hazard tick or world-turn consumption.
- Movement in Headquarters may use the same grid movement code as the dungeon, but HQ movement does not advance the dungeon turn manager.
- Add a quick-navigation shortcut from the hub map/overview to each facility panel. Keyboard and mouse paths must both work.
- Never trap the player in a facility panel. Escape/Back closes the current panel and returns to the hub overview or physical HQ scene.

## 2.3 Headquarters overview screen

The overview is the first screen shown after returning from an expedition or loading a campaign.

It must display:

| Region | Contents |
|---|---|
| Header | Campaign name, current expedition count, banked credits |
| Character card | HP/max HP, active mutation, module slots, training focus, equipped weapon |
| New discoveries | Recent specimens, completed research, new blueprints, texts and facility project unlocks |
| Facility navigation | Laboratory, Gym, Library, Armory, Augmentation Rack |
| Preparation status | Selected preset, firearm, ammunition to pack, medkits and readiness state |
| Main action | `Prepare Expedition` or `Continue Preparation` |
| Project Board summary | Count of available, affordable and completed projects |

The player should see what changed after the previous expedition without opening five different screens.

## 2.4 New discovery notification queue

When a persistent unlock occurs, create a notification entry. On return to Headquarters, show a compact queue:

- `New specimen catalogue entry`;
- `New protocol available`;
- `New blueprint discovered`;
- `New mutation research available`;
- `New Library text recovered`;
- `New Headquarters project available`.

Each notification links directly to the relevant facility panel. Do not interrupt combat with a full-screen discovery modal. During a dungeon run, only show a small toast/log event; detailed review happens at Headquarters.

---

# 3. Persistent progression model

## 3.1 No new universal progression currency

Do not add Research Points, Base XP, Facility XP, Training XP, Essence or another generic progression currency.

Use the existing resources:

| Resource | Role in v0.5 |
|---|---|
| Banked Credits | Buy facility projects, weapons, ammunition and selected training programs. |
| Mechanical Salvage | Fabrication and selected technology/Armory projects. |
| Secured specimens | Research and mutation/blueprint requirements. |
| Unlocked research/blueprints | Prerequisites for specific projects and outputs. |
| Existing weapons/ammo/medical stock | Expedition preparation. |

Credits are the main flexible cost. Specimens/materials provide a thematic prerequisite. Do not make the player farm a rare specimen repeatedly for a project already completed.

## 3.2 Campaign state categories

Campaign persistence should distinguish:

**Character state**
- base maximum HP and other permanent base stats;
- completed permanent conditioning upgrades;
- unlocked and installed mutations;
- owned modules and currently equipped module per slot;
- unlocked abilities/spells;
- selected Gym training focus.

**Facility state**
- completed HQ project IDs;
- unlocked facility apparatus and service tiers;
- completed visual/room upgrades;
- unlocked ammunition fabrication recipes;
- saved loadout preset definitions.

**Inventory/economy state**
- banked credits;
- secured specimens and mechanical salvage;
- owned weapons and equipment;
- HQ ammunition stock by ammo ID;
- stored Field Medkits and crafted consumables;
- crafted modules and consumables.

**Knowledge state**
- v0.3 specimen knowledge and discovered properties;
- protocol/equipment unlocks;
- experiment history and Notebook;
- recovered texts and Library state;
- bestiary and environmental discoveries.

Do not duplicate one fact in several separate save dictionaries. For example, a module blueprint is a research unlock; an owned module is an inventory object; an equipped module is a loadout reference.

## 3.3 Permanent vs. selectable vs. consumable progression

| Type | Example | Persistence / selection |
|---|---|---|
| Permanent stat upgrade | Conditioning I | Remains applied permanently. |
| Permanent mutation | Conductive Graft | Remains installed once accepted; not swappable in v0.5. |
| Replaceable module | Dense Dermis, Core Resonator | Owned permanently; one per slot; can be swapped at HQ. |
| Learned ability | Arcane Pulse | Unlocked permanently; available in its ability slot when learned. |
| Training focus | Endurance / Close Quarters / Field Medicine | One selected focus applies to the next expedition; can be changed at HQ. |
| Weapon ownership | Service Pistol, Breach Shotgun | Owned permanently once unlocked; one equipped primary firearm in v0.5. |
| Ammunition | Light rounds, shells | Finite stock; transferred to a run and governed by existing death/extraction rules. |
| Consumable | Field Medkit, Spore Suppressant | Finite; packed from HQ stock into expedition inventory. |
| Facility project | Ammunition Press | Completed permanently; unlocks a service/capability. |

---

# 4. Unified Headquarters Project Board

## 4.1 Purpose

The Project Board gives the player one place to see long-term goals across all facilities. It does not own the actual upgrade effects. It reads project data and sends a request to the appropriate facility system.

The board should answer:

- What can I unlock now?
- What am I missing?
- Which facility handles this project?
- What will it cost?
- What changes after completion?
- Is the result permanent, equipped, crafted or selectable?

## 4.2 Project states

Each project has exactly one derived UI state:

- `HIDDEN`: its prerequisite discovery has not been made; show nothing unless a prior clue explicitly warrants a silhouette.
- `LOCKED`: visible, but one or more prerequisites are missing.
- `AVAILABLE`: all prerequisites met and all costs can be paid.
- `AFFORDABLE_AFTER_FARMING`: prerequisites met but one or more costs are short; show exact shortfall.
- `COMPLETED`: permanent project already completed.
- `OBSOLETE`: invalidated by a different mutually exclusive project choice; show reason and do not allow purchase.

Do not store a redundant `AVAILABLE` boolean if it can be derived from prerequisites and costs. Store completed project IDs and derive the view state.

## 4.3 Project data contract

Use a data-driven Resource such as `HeadquartersProjectData`:

```gdscript
class_name HeadquartersProjectData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var facility_id: StringName
@export var prerequisite_project_ids: Array[StringName] = []
@export var prerequisite_research_ids: Array[StringName] = []
@export var prerequisite_recipe_ids: Array[StringName] = []
@export var prerequisite_item_ids: Array[StringName] = []
@export var credit_cost: int = 0
@export var material_costs: Array[Resource] = []
@export var result_effect_ids: Array[StringName] = []
@export var unlock_ids: Array[StringName] = []
@export var mutually_exclusive_group: StringName
@export var one_time: bool = true
@export var icon: Texture2D
```

Adapt to the project's established Resource conventions. Avoid a large nested Dictionary schema if typed resources already exist.

## 4.4 Purchase transaction

Every project purchase follows this order:

1. UI requests project details from the Project Board service.
2. Service derives current state and lists all missing prerequisites/costs.
3. Player opens a confirmation view showing exact costs and effects.
4. On confirmation, service revalidates all prerequisites, credit balance and material inventory.
5. It constructs one transaction containing required deductions and unlock/effect changes.
6. It validates the entire transaction before applying any change.
7. It deducts credits/materials and records the project completion atomically.
8. It applies or exposes the result effect through the owning system.
9. It emits a `headquarters_project_completed` event and saves.
10. If any validation fails, nothing is deducted and the UI shows the updated reason.

Double-clicks/repeated input must not purchase the same one-time project twice. A failed save/write must not leave costs deducted without the project completion record.

## 4.5 Project Board UI

Recommended layout:

- left: facility filter tabs;
- centre: project cards with state labels;
- right: selected project description, prerequisites, cost breakdown and effect preview;
- bottom: `Start Project` / `Complete Project` confirmation, close/back.

Show the effect as a before/after comparison wherever possible. Avoid progress bars for projects that have no multi-step work. Do not introduce timers or wait periods just to make the player return later.

---

# 5. Laboratory and biological progression

## 5.1 Preserve v0.3 Laboratory functionality

The Laboratory continues to own:

- Specimen Catalogue;
- Survey and Characterization;
- Experiment Bench and protocol selection;
- Research Notebook;
- Fabrication panel;
- Conductive Graft acceptance/installation;
- research-related apparatus and protocol unlocks.

v0.5 does not replace the v0.3 research model, add new generic research currency or change experiment input/consumption rules.

## 5.2 Mutation vs. module distinction

The Laboratory's Character/Adaptation tab must visually separate:

**Biological adaptations (mutations)**
- change the character's biology;
- are unlocked by research;
- require explicit acceptance;
- persist once installed;
- are not interchangeable equipment;
- do not occupy Head/Torso/Arm/Leg module slots in v0.5.

**Manufactured modules**
- are built from discovered blueprints and materials;
- are owned items;
- occupy a defined slot;
- can be swapped at Headquarters;
- do not alter the underlying permanent mutation record.

Conductive Graft remains a permanent adaptation, exactly as established in v0.2/v0.3. Do not add a mutation slot cap or removal mechanic in v0.5. A future mutation-capacity system would need its own design pass and save migration.

## 5.3 Adaptation acceptance UX

After a mutation research result is discovered:

1. Show a new adaptation card in Laboratory → Adaptations.
2. Display the mutation name, narrative context, exact gameplay benefit, drawback and persistence.
3. Show `Accept Modification` and `Decide Later`.
4. `Decide Later` keeps the research unlocked and does not consume further resources.
5. `Accept Modification` revalidates that the player has not already installed it, marks it installed and applies its modifiers through the existing effect system.
6. Confirm the character profile and HUD reflect the new state.

For this pass, mutation installation is abstract game progression. Do not add detailed human-subject experimentation, anatomical procedure simulation or graphic depictions. The v0.1 prototype scope explicitly kept this out of implementation.

## 5.4 Fabrication continuity

Preserve the v0.3 blueprint-to-craft lifecycle:

1. research/blueprint discovered;
2. costs and required station visible;
3. player crafts output;
4. output enters persistent HQ inventory;
5. module can be equipped or consumable packed;
6. effect is applied by generic data-driven rules.

Do not have project purchases silently grant a crafted module if the v0.3 recipe requires fabrication.

---

# 6. Gym: permanent conditioning and selectable training focus

## 6.1 Gym purpose

The Gym develops the scientist's physical baseline and offers one selected training focus for the next expedition. It should not become a separate action minigame. Training is a clear menu choice with an explicit mechanical outcome.

## 6.2 Existing permanent upgrade — Conditioning I

Preserve the v0.1/v0.2 established Gym upgrade if already implemented:

| Field | Value |
|---|---|
| Project ID | Preserve live canonical ID; suggested label `conditioning_i` |
| Name | Conditioning I |
| Cost | 25 banked credits |
| Effect | +4 maximum HP |
| Limit | One-time |
| Persistence | Permanent |
| Prerequisite | None beyond access to Gym |

If an existing save has already purchased it, migration must mark the project completed and must not grant another +4 HP.

## 6.3 New permanent upgrade — Conditioning II

| Field | Value |
|---|---|
| Project ID | `conditioning_ii` unless a live ID exists |
| Cost | 40 banked credits + 2 Dense Tissue |
| Prerequisite | Conditioning I completed; Dense Matrix Integration discovered |
| Effect | +4 maximum HP |
| One-time | Yes |
| Persistence | Permanent |

With both Conditioning I and II, the base prototype maximum HP rises from 24 to 32 before module modifiers. This is the v0.5 recommended cap from Gym conditioning; do not add further HP ranks in this pass.

## 6.4 Training focus system

A training focus is a selectable pre-expedition specialization. The player can have several focus programs unlocked but only one active at a time. It applies to the next expedition and can be changed freely at Headquarters before launch. It does not consume credits to switch.

Initial focus programs:

| Focus ID | Display name | Effect | Unlock / cost |
|---|---|---|---|
| `focus_endurance` | Endurance Conditioning | +2 maximum HP for the next expedition only | Unlocked by default; no cost |
| `focus_close_quarters` | Close-Quarters Drills | +1 base bump-melee damage for the next expedition | 25 credits; requires at least one expedition completed |
| `focus_field_medicine` | Field Medicine Practice | Field Medkits restore +2 HP for the next expedition | 25 credits; requires at least one Field Medkit used or a Field Medkit blueprint/item discovered |

Rules:

- Only one training focus can be active.
- Focus selection is stored persistently and applied when starting an expedition.
- Switching focus at Headquarters is free.
- Focus bonuses do not stack with the same focus.
- Endurance Conditioning is additive with permanent Conditioning I/II, but its +2 applies only for that expedition.
- Close-Quarters Drills modifies the base bump-attack damage through a generic character modifier. It does not change Overclock Strike unless that ability's data explicitly reads the same modifier category.
- Field Medicine Practice modifies the healing amount of Field Medkits only. It does not affect Spore Suppressant or other consumables.
- If a focus is locked, show its effect and exact unlock requirement only after the player has encountered the relevant system.

The purpose is to add a light build decision without adding a skill tree or grind currency.

## 6.5 Gym UI

Show three distinct sections:

1. **Permanent Conditioning:** current max HP, completed ranks, available next rank and project cost.
2. **Training Focus:** cards for unlocked focus programs; one selected; show exact next-run effect.
3. **Training Record:** concise history of completed programs and permanent conditioning.

No timers, training sessions, repeatable XP gains or manual exercise actions.

---

# 7. Augmentation Rack: module and character build management

## 7.1 Purpose

The Augmentation Rack provides one clear location to view and equip the player's modular equipment. It can be a station/panel connected to the Laboratory/Armory rather than a new gameplay subsystem.

## 7.2 Slots

Preserve the v0.2 body module slots:

| Slot | Example modules from earlier versions |
|---|---|
| Head | Targeting Optic, Core Resonator |
| Torso | Biofilter Torso, Dense Dermis |
| Arm | Reinforced Armature / current canonical Conductive Equipment output |
| Legs | Available slot; do not fill with an arbitrary placeholder if no real module exists |

One module per slot. A module can only occupy its defined slot. Existing module IDs, stats and trade-offs remain canonical.

## 7.3 Module ownership and equipment rules

- Blueprint discovery does not grant ownership.
- Fabrication creates an owned module.
- Owned modules persist after death/extraction.
- Equipping/swapping modules at Headquarters is free and does not advance a world turn.
- Modules are not destroyed by actor damage in v0.5.
- There is no module durability or part HP.
- One item cannot be equipped in two slots simultaneously.
- If a save refers to a module that is no longer owned due to legacy data, load the rest of the campaign and report/fix the invalid reference safely; do not crash.
- Module modifiers are collected from equipped module Resources and applied via shared stat/effect pipelines, not `if module_id == ...` branches.

## 7.4 Character build summary

The Profile panel must calculate and display final effective values after all applicable sources:

- base stats;
- permanent conditioning;
- selected Gym focus;
- installed mutation effects;
- equipped module modifiers;
- current expedition-independent unlocks.

For each stat, provide a breakdown tooltip: `Base 24 + Conditioning 8 + Endurance Focus 2 = 34 max HP` rather than showing only the final number.

Do not show transient dungeon statuses in the Headquarters build summary except as a short note that they are cleared on return.

## 7.5 Build preview

When hovering/selecting a module, show:

- current slot occupant;
- new module effect;
- drawback/resistance changes;
- relevant derived stat changes;
- whether it changes an ability, weapon or environmental interaction;
- `Equip` / `Keep Current` actions.

Use before/after stat comparison. Do not hide negative effects behind flavour text.

---

# 8. Armory: weapon ownership, supply stock and ammunition fabrication

## 8.1 Preserve existing Armory function

Armory remains responsible for:

- firearm ownership and unlock state;
- equipped primary firearm;
- HQ ammunition stock by ammo ID;
- transferring ammo to/from the expedition pack;
- purchasing ammunition and Field Medkits;
- displaying available weapon stats and ammo compatibility.

Service Pistol and Breach Shotgun retain v0.2 values. No new gun is required for v0.5.

## 8.2 Ammunition Press project

The v0.2 economy allows the player to buy ammunition, but mechanical salvage is abundant in the Annex. v0.5 adds an optional way to convert some salvage into ammunition at Headquarters.

| Field | Value |
|---|---|
| Project ID | `armory_ammunition_press` |
| Facility | Armory |
| Cost | 35 banked credits + 3 Mechanical Salvage |
| Prerequisite | One completed expedition and at least one Drone Processor or mechanical characterization record |
| Effect | Unlocks light-round and shotgun-shell fabrication at Headquarters |
| One-time | Yes |

Fabrication outputs:

| Recipe | Inputs | Output | Credit fee |
|---|---|---|---:|
| `ammo_press_light_rounds` | 1 Mechanical Salvage | 6 Light Rounds | 4 |
| `ammo_press_shotgun_shells` | 1 Mechanical Salvage | 2 Shotgun Shells | 5 |

Rules:

- This is Headquarters fabrication, not a new combat action.
- Inputs and credits are deducted atomically.
- Output is added to HQ stock, not directly to an active expedition.
- Ammo fabrication does not replace direct purchases; it gives an alternative use for salvage.
- If the player has not unlocked the shotgun, shotgun shell fabrication remains hidden/locked.
- The system must not create unlimited free ammunition: Mechanical Salvage and banked credits are both required.
- No ammo crafting during an expedition in v0.5; the Field Requisition Terminal retains its existing stock.

## 8.3 Armory Loadout Rack project

| Field | Value |
|---|---|
| Project ID | `armory_loadout_rack` |
| Cost | 20 banked credits + 1 Mechanical Salvage |
| Prerequisite | One unlocked secondary firearm OR two owned module items |
| Effect | Unlocks two saved expedition loadout presets |
| One-time | Yes |

If two presets are already supported by the live project, do not charge for them; migrate the project as completed.

## 8.4 Weapon preparation UI

Show:

- owned firearms;
- selected firearm;
- damage, range, magazine size, ammo type and role;
- HQ ammunition stock;
- loaded and reserve ammo requested for next expedition;
- quantity transfer controls;
- affordability and capacity limits;
- purchase/fabricate actions;
- warning if equipped firearm has no ammunition available.

Do not silently auto-purchase or transfer ammunition. The player chooses what to pack.

---

# 9. Library: magic as knowledge and disciplined specialization

## 9.1 Preserve the magical discovery path

Magic remains rare and learned, not bought as ordinary equipment.

The first path remains:

1. defeat Rooted Custodian;
2. recover Archive Tablet;
3. return to Headquarters;
4. study/decipher the tablet through the Library;
5. unlock Arcane Pulse in the third active ability slot.

Do not let the Laboratory or Armory bypass this sequence. The Archive Tablet is not an ordinary laboratory reagent.

## 9.2 Library role in v0.5

The Library becomes the place where the player reviews known texts, learned script/knowledge, and the current state of magical abilities. It should not generate spells from credits or ordinary salvage.

Library panels:

- Recovered Texts;
- Script/Language Notes;
- Known Spells;
- Arcane Study;
- Archive/Notebook cross-reference.

In v0.5, the Archive Tablet remains the only mandatory magical text. Do not create a full procedural language puzzle or add several new spells just to fill the UI.

## 9.3 New Library project — Arcane Annotation

| Field | Value |
|---|---|
| Project ID | `library_arcane_annotation` |
| Cost | 30 banked credits |
| Prerequisites | Archive Tablet deciphered; Arcane Pulse unlocked; Core Resonance Study recorded in the Research Notebook OR Core Resonator blueprint unlocked |
| Effect | Unlocks one Arcane Pulse tuning choice, `Harmonic Focus` |
| One-time | Yes |

### Harmonic Focus

- Effect: Arcane Pulse's Charged synergy bonus increases by +1 damage. The base damage remains unchanged. With the v0.2 defaults, an uncharged target still receives 5 arcane damage; a Charged target receives 9 total damage before other applicable modifiers, then Charged is consumed.
- Scope: only the Charged synergy interaction; no change to range, cooldown or target mode.
- Application: a persistent Library attunement; it is not a new ability and does not occupy another slot.
- Persistence: permanent after the project is completed.

This is a small specialization of a spell the player has already learned. It is not a general spell-upgrade tree.

## 9.4 Future magic content boundary

Additional spells require additional recovered texts or other explicit world discoveries in a future content pass. Do not create spells that can be purchased from the Library with credits alone. The Library should communicate that further script families/texts remain unknown without offering fake locked spells with invented effects.

---

# 10. Expedition Preparation and loadout presets

## 10.1 Preparation screen purpose

Expedition Preparation is where all persistent progression choices become one valid run loadout. It must be impossible to accidentally take an empty gun, equip two modules in one slot, pack more consumables than capacity permits or select a locked ability.

## 10.2 Required loadout fields

| Category | Data |
|---|---|
| Weapon | One owned/unlocked primary firearm |
| Melee | Current equipped close-range implement |
| Modules | One owned module per slot |
| Mutation | Installed permanent mutation state; not selected per run |
| Training focus | One unlocked Gym focus |
| Abilities | Repulsor Burst, Overclock Strike, and Arcane Pulse if unlocked; ability availability remains data-driven |
| Ammunition | Loaded magazine and reserve quantities by ammo ID |
| Medicine | Field Medkit count and other crafted consumables |
| Run supplies | Existing v0.2 field items and any v0.3/v0.4 craftable consumables |

Do not allow a preset to store transient enemy, room or current expedition data.

## 10.3 Loadout presets

- Default: one built-in `Current Loadout` always exists.
- After Armory Loadout Rack is purchased, allow two named presets in addition to the current live loadout.
- Presets store item/module/weapon IDs and desired supply quantities, not copies of inventory.
- Applying a preset validates ownership, unlocks, slot compatibility, HQ ammo stock and supply availability.
- Missing items are shown in a clear warning; do not silently substitute a different module or firearm.
- Presets never create ammunition or consumables. Applying a preset only transfers what the player actually owns and has in stock.
- The player may edit/rename/delete presets at Headquarters.
- No preset changes are permitted during an expedition.

## 10.4 Pre-expedition readiness validation

The `Begin Expedition` action runs a readiness check:

Hard errors (block launch):
- no valid primary firearm if the project design requires one;
- equipped weapon ID is missing/locked;
- invalid module reference or slot mismatch;
- ammo quantity is negative or exceeds HQ stock;
- consumable quantity exceeds inventory/stack constraints;
- selected ability is locked or missing from the active set;
- invalid save/loadout state.

Warnings (allow launch after acknowledgement):
- firearm has zero reserve ammo;
- firearm magazine is not full;
- no Field Medkit packed;
- no optional environmental countermeasure packed;
- loadout preset has missing optional content;
- selected training focus is not the player's most recently used one.

The player sees a summary and may return to preparation. Do not use a long warning sequence; show one clear checklist.

## 10.5 Expedition supply transfer

- HQ stock is persistent.
- Expedition quantities are deducted when the player confirms launch, not when they merely adjust sliders.
- On successful extraction, unused ammunition returns to HQ stock according to v0.2 rules.
- On death, expedition ammunition and consumables are lost according to existing rules; unissued HQ stock remains safe.
- If launch fails, no stock is deducted.
- All transfers are atomic and save only after a confirmed expedition start.

---

# 11. Facility development and visual feedback

## 11.1 Facility project overview

The base should visibly change as projects are completed. Use a small number of visual state changes rather than building a general room-construction system.

Examples:

- Ammunition Press appears on the Armory workbench after unlock.
- Loadout Rack appears as a physical weapon/module locker after purchase.
- Conditioning II adds equipment/weights to the Gym.
- Arcane Annotation adds a marked research surface or annotated tablet station to the Library.
- Fabrication blueprints appear as physical schematics or terminal entries in the Laboratory.

Visual upgrades are reflections of data state. Do not make them separate save flags if they can be derived from completed project IDs.

## 11.2 Facility status

Each facility should expose:

- operational/unavailable state (all core facilities remain operational in the prototype);
- available actions;
- new/unread discovery count;
- active project count;
- completed upgrade state;
- next known progression opportunity if a prerequisite has been discovered.

Do not make the player pay rent, electricity, upkeep, wages or daily maintenance in v0.5.

## 11.3 No base-building placement mode

The player does not place furniture on a freeform grid or rotate rooms in v0.5. Station appearance changes are authored visual variants based on unlocked projects. This keeps Headquarters readable and prevents a separate construction game from stealing scope.

---

# 12. Economy and cost rules

## 12.1 Existing economy remains authoritative

- Banked credits are persistent.
- Run credits are temporary and follow v0.2 death/extraction rules.
- Secured specimens persist according to the existing research inventory rules.
- Mechanical Salvage remains the material used in relevant fabrication/Armory projects.
- No generic Research Points or Base XP.

## 12.2 Proposed v0.5 project cost table

These are provisional balance defaults. Preserve an already-purchased/owned equivalent from a prior save without charging again.

| Project | Credits | Materials | Prerequisite | Result |
|---|---:|---|---|---|
| Conditioning I | 25 | None | Gym access | +4 permanent max HP; preserve existing project |
| Conditioning II | 40 | 2 Dense Tissue | Conditioning I + Dense Matrix Integration | +4 permanent max HP; max Gym bonus +8 |
| Close-Quarters Drills | 25 | None | One expedition completed | Unlock Gym focus: +1 bump damage for next run |
| Field Medicine Practice | 25 | None | Medkit used or discovered | Unlock Gym focus: +2 Field Medkit healing for next run |
| Ammunition Press | 35 | 3 Mechanical Salvage | One expedition + mechanical research clue | Fabricate light rounds/shells at HQ |
| Loadout Rack | 20 | 1 Mechanical Salvage | Secondary firearm unlocked or 2 modules owned | Save two additional loadout presets |
| Arcane Annotation | 30 | None | Archive Tablet deciphered + Core Resonance research | +1 Charged synergy damage for Arcane Pulse |

Endurance Conditioning focus is available by default and costs nothing. It adds +2 max HP for one expedition only. It is not a permanent conditioning rank.

## 12.3 Cost and progression guardrails

- A first-time player should be able to buy at least one useful optional HQ project after completing the first boss/expedition, assuming ordinary exploration and salvage collection.
- Conditioning I remains the early, predictable permanent upgrade.
- Conditioning II requires Dense Tissue and the related research, so it rewards deeper study rather than only credit grinding.
- Ammunition Press should not be mandatory; direct ammunition purchases remain viable.
- Loadout Rack is convenience and organizational value, not combat power.
- Arcane Annotation is optional specialization, not required to use Arcane Pulse.
- No project should require consuming a unique Archive Tablet or Core Specimen if that item is already used by the v0.3 research flow. Check canonical item counts and recipe consumption before assigning costs.

## 12.4 No negative-cost loops

The Ammunition Press recipe must have an explicit material and credit cost. A crafted output must not be sellable for more value than the cost of producing it unless the player has invested additional scarce inputs. v0.5 does not need a sell/merchant arbitrage system; do not add sellback for these outputs.

---

# 13. UI / UX specification

## 13.1 Main Headquarters overview

The overview should use a compact, three-panel layout:

- **Left:** Character Profile and current build.
- **Centre:** facility navigation / physical base scene.
- **Right:** new discoveries and Project Board summary.

At low logical resolutions, panels may become tabs/overlays. The core information must remain accessible without scrolling through an oversized dashboard.

## 13.2 Character Profile

Display:

- portrait/sprite;
- HP and effective max HP;
- permanent conditioning ranks;
- selected Gym focus;
- mutation list and installed state;
- Head/Torso/Arm/Leg module slots;
- melee implement and firearm;
- learned abilities/magic;
- compact derived combat summary.

For complex stats, show a tooltip with the sources of each value. Use labels and icons as well as colours.

## 13.3 Facility panel common layout

Every facility panel should have:

- facility name and short purpose;
- navigation tabs specific to that facility;
- persistent credits/material count visible;
- available projects and current status;
- close/back button;
- compact notification area.

Do not make the player reopen the main hub to move from Laboratory to Fabrication; use local tabs where appropriate.

## 13.4 Gym interaction

1. Show permanent Conditioning rank card.
2. Show available Gym projects.
3. Show training-focus cards with current selection clearly marked.
4. Show next-expedition stat preview.
5. Confirm a permanent purchase once; changing focus is immediate and free.

## 13.5 Armory interaction

Tabs:
- Weapon Locker;
- Ammunition Stock;
- Fabrication (only after Ammunition Press unlock);
- Loadout Presets (only after Loadout Rack unlock).

Ammunition view shows ammo type, current stock, magazine compatibility and quantity transfer controls.

## 13.6 Library interaction

Tabs:
- Recovered Texts;
- Known Spells;
- Arcane Study.

The first view should direct the player to the Archive Tablet/Arcane Pulse sequence when available. Arcane Annotation appears only after its prerequisites are met.

## 13.7 Project Board interaction

Project cards must show:
- facility icon/name;
- project title;
- one-line mechanical effect;
- cost and missing materials;
- prerequisite completion;
- completed/available/locked state.

The Project Board should never reveal undiscovered research outputs before the associated discovery has occurred, except for a clearly identified silhouette if the game has already given the player a clue.

## 13.8 Expedition Preparation UI

Show one summary before launch:

| Section | Required preview |
|---|---|
| Weapon | Name, loaded/reserve ammo, ammo compatibility |
| Melee | Current implement and damage |
| Modules | Four slot occupants and effects |
| Mutation | Installed permanent adaptation(s) |
| Gym focus | One selected focus and next-run effect |
| Abilities | Unlocked active abilities |
| Medicine | Field Medkit count and special consumables |
| Resources | HQ stock before launch and quantity transferred |
| Readiness | Errors/warnings list |

The player must be able to return to the relevant station directly from a warning (e.g. `Go to Armory`).

## 13.9 Feedback and readability

- Every permanent project purchase produces a concise confirmation and visible state change.
- Every loadout change shows the resulting stat/equipment summary.
- Disabled actions show why they are disabled.
- No action silently spends credits or materials.
- No pop-up should interrupt the player repeatedly after every minor sample pickup; group new discovery notifications on return.
- Keep the established dark pixel-art style, but make interface panels high contrast and readable.

---

# 14. Godot architecture and data contracts

Use existing systems where possible. This is a responsibility map, not a mandatory rewrite or naming exercise.

## 14.1 Core services

| Component | Responsibility |
|---|---|
| `HeadquartersController` | Hub navigation, station entry/exit, overview presentation |
| `CampaignState` | Persistent credits, ownership, projects, training focus and character progression |
| `HeadquartersProjectService` | Project prerequisites, availability and atomic purchase transactions |
| `CharacterBuildService` | Collect permanent, selectable and equipment modifiers; calculate effective stats |
| `ModuleLoadoutService` | Validate and equip modules in compatible slots |
| `MutationService` | Validate and record accepted permanent adaptations |
| `TrainingFocusService` | Unlock/select one Gym focus and create expedition modifier snapshot |
| `ArmoryService` | Weapon ownership/equipment, ammunition stock and transfer requests |
| `AmmunitionFabricationService` | Convert valid materials/credits into ammo stock |
| `LoadoutPresetService` | Save/apply/validate presets against current ownership and stock |
| `LibraryService` | Recovered text, spell unlock and Arcane Annotation state |
| `SaveManager` | Versioned serialization and migration |
| UI scenes | Display state and submit requests only; never mutate campaign state directly |

## 14.2 Suggested Resource definitions

### `HeadquartersFacilityData`

- `id`;
- `display_name`;
- `description`;
- `scene_path` or station interaction data;
- `available_tabs`;
- `visual_state_map` keyed by project IDs;
- icon.

### `HeadquartersProjectData`

Fields from Section 4.3 plus optional:
- project category;
- display order;
- hidden-until-clue flag;
- one-time/repeatable flag (all v0.5 projects listed here are one-time);
- UI result summary.

### `TrainingFocusData`

- `id`, display name, description, icon;
- modifier definitions;
- unlock prerequisites;
- whether selectable;
- no direct stat mutation during unlock; effect applies only when selected for a run.

### `LoadoutPresetData`

- preset ID/name;
- weapon ID;
- melee item ID;
- module IDs keyed by slot;
- training focus ID;
- ability IDs;
- desired ammo quantities by ammo ID;
- desired consumables by item ID;
- schema version.

Presets store references, never duplicate item quantities or create stock.

### `CharacterModifierData` (or equivalent existing modifier contract)

- source ID;
- stat ID;
- additive/multiplicative/override mode;
- value;
- scope (`permanent`, `selected_run`, `equipment`, `mutation`);
- applicable tags/conditions;
- priority/order if modifier stacking requires it.

Keep the stacking order explicit and tested.

## 14.3 Effective-stat calculation order

Use one calculation service. Suggested order:

1. base character definition;
2. permanent Conditioning upgrades;
3. selected Gym focus snapshot;
4. installed permanent mutation modifiers;
5. equipped module modifiers;
6. temporary expedition-start modifiers, if any.

For flat modifiers, sum in a deterministic order. For multiplicative modifiers, apply after additive modifiers unless a stat explicitly defines another order. Do not allow UI to calculate stats independently from combat systems.

The same final values must be used by the player HUD, Character Profile and CombatResolver.

## 14.4 Project transaction contract

Conceptual request:

```gdscript
{
    "project_id": &"armory_ammunition_press",
    "confirmed": true
}
```

The service returns a typed result:

- `SUCCESS`;
- `ALREADY_COMPLETED`;
- `MISSING_PREREQUISITE`;
- `INSUFFICIENT_CREDITS`;
- `INSUFFICIENT_MATERIALS`;
- `INVALID_PROJECT`;
- `TRANSACTION_FAILED`.

The UI formats the result; it does not decide which cost/effect to apply.

## 14.5 Loadout preset validation

A preset validator checks:

- firearm exists and is owned/unlocked;
- module IDs are owned and compatible with the keyed slot;
- no module appears more than once;
- training focus is unlocked;
- ability IDs are unlocked and valid;
- requested ammunition does not exceed stock;
- requested consumables do not exceed owned quantity/carry rules;
- the preset has no obsolete/missing references.

On invalid preset application, apply none of it; show a list of issues and let the player edit the preset.

## 14.6 Signals/events

Suggested signals (adapt names to current code):

- `headquarters_project_unlocked(project_id)`;
- `headquarters_project_completed(project_id)`;
- `character_build_changed(summary)`;
- `training_focus_changed(focus_id)`;
- `module_equipped(slot_id, module_id)`;
- `mutation_installed(mutation_id)`;
- `weapon_equipped(weapon_id)`;
- `ammo_stock_changed(ammo_id, new_quantity)`;
- `loadout_preset_saved(preset_id)`;
- `loadout_preset_applied(preset_id)`;
- `expedition_readiness_changed(result)`.

Signals notify UI and dependent services. They do not themselves advance turns.

---

# 15. Save, migration and persistence

## 15.1 Persistent v0.5 state

Persist:

- completed HQ project IDs;
- permanent conditioning ranks;
- unlocked Gym training-focus IDs;
- currently selected Gym training focus;
- installed mutation IDs;
- owned modules and equipped module slots;
- owned/unlocked weapons and equipped weapon;
- HQ ammunition stock;
- HQ consumable stock / owned crafted consumables;
- Library spell unlocks and Arcane Annotation state;
- loadout preset definitions;
- all v0.3 research knowledge and notebook state;
- all v0.4 world knowledge and existing campaign fields;
- visual facility state only if not derivable from completed project IDs.

## 15.2 Temporary expedition snapshot

At confirmed expedition launch, create a snapshot containing:

- selected training focus and its exact modifier values;
- equipped modules;
- equipped weapon;
- ability availability;
- packed ammunition and consumables;
- selected melee implement;
- campaign/project version needed for debug summary.

Do not serialize live HQ UI tabs or unconfirmed loadout edit state.

## 15.3 v0.4 to v0.5 save migration

- Increment save schema version.
- Add empty `completed_headquarters_projects` collection.
- Add `unlocked_training_focuses` with the default Endurance focus.
- Add `selected_training_focus = focus_endurance` if no selection exists.
- Preserve existing Conditioning I purchase by recognizing its live canonical ID or by checking the established max HP base/modifier state. Do not grant Conditioning I again.
- Preserve current equipped module slots and validate ownership after migration.
- Preserve mutations, recipes, spells, modules, weapons, ammo stock, banked credits, secured specimens, notebook and environmental knowledge.
- Initialize no v0.5 optional projects as completed except those already represented by equivalent existing functionality.
- If the current project already supports loadout presets, migrate them; otherwise start with the current loadout only.
- Preserve current maximum HP calculation without adding a second permanent Conditioning I modifier.
- Back up the save before migration and test with at least one pre-v0.3 save, one v0.3 save and one v0.4 save if those formats exist.

## 15.4 Death and extraction continuity

v0.5 must not change expedition persistence rules:

- secured research and completed projects persist;
- banked credits persist;
- unbanked run credits follow v0.2 death/extraction rules;
- expedition ammunition/consumables follow current death/extraction rules;
- HP returns to maximum at Headquarters;
- temporary statuses are cleared;
- training focus selection remains set for the next run unless the player changes it;
- module and weapon ownership/equipment remain intact.

---

# 16. Implementation work packages

Implement in dependency order. Do not build all facility panels before the campaign state and transaction services are tested.

## WP0 — Baseline and compatibility audit

1. Inspect actual project tree and current Godot version.
2. Run v0.2/v0.3/v0.4 tests and record failures.
3. Inspect Headquarters, Character/Profile, Laboratory, Gym, Library, Armory, Project Board if present, Expedition Preparation and SaveManager.
4. Record canonical IDs and current save fields for Conditioning I, Conductive Graft, modules, weapons, Arcane Pulse, credits and ammo stock.
5. Create a v0.5 branch/checkpoint.

**Exit:** current build and save schema documented; no baseline regression hidden by v0.5 changes.

## WP1 — Campaign state and Character Build Service

1. Add completed project IDs, training focus unlock/selection, and any missing HQ ownership fields.
2. Implement a single effective-stat calculation service.
3. Add tests for Conditioning I, current modules, mutation modifiers and selected focus stacking.
4. Connect Character Profile and existing HUD to the same stat summary.
5. Ensure no existing stat modifier is applied twice.

**Exit:** effective stats are calculated once and displayed consistently across UI and combat.

## WP2 — Headquarters Project Board

1. Define `HeadquartersProjectData` Resources.
2. Implement prerequisite/state derivation.
3. Implement cost display and missing-resource calculation.
4. Implement atomic project transactions.
5. Add duplicate-purchase protection and save event.
6. Add project tests for success, insufficient funds, missing prerequisites and repeated confirmation.

**Exit:** a project can be purchased reliably through data without project-ID branches in the UI.

## WP3 — Gym progression and training focus

1. Preserve/migrate Conditioning I.
2. Add Conditioning II.
3. Add Close-Quarters Drills and Field Medicine Practice unlock projects.
4. Add the three selectable training focuses.
5. Snapshot the selected focus on expedition launch.
6. Apply focus modifier through Character Build Service.
7. Add Gym UI and before/after previews.

**Exit:** permanent conditioning and one selectable focus work without stacking or save duplication.

## WP4 — Augmentation Rack and biological adaptation management

1. Consolidate module display/equip UI.
2. Preserve four slot constraints and live module IDs.
3. Add module before/after stat comparison.
4. Show permanent Conductive Graft separately from modules.
5. Ensure module ownership/equipment persistence.
6. Add tests for incompatible slots, duplicate module references and modifier stacking.

**Exit:** player can understand and change a build without confusing mutation with equipment.

## WP5 — Armory projects and ammunition fabrication

1. Add Ammunition Press project Resource and prerequisites.
2. Add light-round and shotgun-shell fabrication recipes.
3. Add atomic material/credit/output transaction.
4. Add Loadout Rack project and preset service.
5. Build Weapon Locker, Ammo Stock and Fabrication UI tabs.
6. Test that stock transfer does not deduct until expedition launch is confirmed.

**Exit:** a player can invest in the Armory, manufacture ammo from salvage and store/apply two loadout presets.

## WP6 — Library progression

1. Preserve Archive Tablet / Arcane Pulse unlock sequence.
2. Add Recovered Texts and Known Spells panels.
3. Add Arcane Annotation project data and prerequisite checks.
4. Add Harmonic Focus as a generic data-driven status/damage synergy modifier.
5. Verify Arcane Pulse remains useful without this optional project.

**Exit:** magic remains knowledge-gated and the optional attunement works without a new spell or mana system.

## WP7 — Headquarters overview and Expedition Preparation

1. Build compact Headquarters overview.
2. Add Character Profile card and new-discovery queue.
3. Add facility navigation and Project Board summary.
4. Build Expedition Preparation screen.
5. Add readiness validation and direct navigation to fix warnings.
6. Add current loadout and preset controls.

**Exit:** player can return from a run, understand their progression, prepare a valid expedition and launch without debug menus.

## WP8 — Visual base state, regression and balancing

1. Add visual changes for completed projects.
2. Add station markers and navigation hints.
3. Test all death/extraction flows.
4. Test save migration from previous versions.
5. Run all earlier acceptance tests.
6. Tune project costs based on actual credit and salvage income from the Annex.
7. Playtest at least three consecutive expeditions, changing the build between runs.

**Exit:** Headquarters progression creates visible, meaningful choices and does not damage the expedition/research/environment systems.

---

# 17. Acceptance tests

## 17.1 Headquarters navigation

- [ ] Player returns to the same Headquarters scene after death/extraction.
- [ ] All existing facilities remain accessible.
- [ ] Facility panels can be opened and closed with keyboard/mouse.
- [ ] Headquarters actions do not advance dungeon turns or environmental fields.
- [ ] Character Profile and overview show current campaign values.
- [ ] New discoveries navigate to the correct facility.

## 17.2 Project Board

- [ ] Projects load from Resources.
- [ ] Locked/available/completed states are derived correctly.
- [ ] Missing prerequisite and missing resource reasons are displayed.
- [ ] Project purchase revalidates all requirements.
- [ ] Successful purchase deducts exact costs and records completion once.
- [ ] Invalid/failed purchase deducts nothing.
- [ ] Repeated click cannot purchase a one-time project twice.
- [ ] Facility visual state updates from the completed project ID.

## 17.3 Gym

- [ ] Existing Conditioning I remains 25 credits / +4 HP if not already purchased; saved owners receive no duplicate benefit.
- [ ] Conditioning II requires Conditioning I and Dense Matrix Integration; costs 40 credits + 2 Dense Tissue; grants +4 HP.
- [ ] Conditioning II cannot be purchased twice.
- [ ] Close-Quarters Drills unlocks its focus for the configured cost/prerequisite.
- [ ] Field Medicine Practice unlocks its focus for the configured cost/prerequisite.
- [ ] Only one training focus can be selected.
- [ ] Changing focus at HQ is free and does not advance a turn.
- [ ] Training focus effect is applied only to the next expedition snapshot.
- [ ] Training focus does not stack with itself or persist as a permanent stat.
- [ ] The player HUD, Character Profile and CombatResolver use the same effective values.

## 17.4 Augmentation and mutation

- [ ] One module per slot.
- [ ] Module must be owned and slot-compatible before equipping.
- [ ] Same module cannot be equipped in multiple slots.
- [ ] Module swaps are free at HQ and unavailable in the dungeon.
- [ ] Equipped module effects are applied through generic modifiers.
- [ ] Conductive Graft remains a permanent mutation and is shown separately from equipment.
- [ ] Mutation acceptance cannot occur twice.
- [ ] Existing module/mutation save IDs continue to load.

## 17.5 Armory

- [ ] Service Pistol and Breach Shotgun preserve their current values and unlock rules.
- [ ] HQ ammo stock displays exact quantities by ammo ID.
- [ ] Ammo transfer cannot exceed stock or configured pack limits.
- [ ] Ammunition Press requires 35 credits + 3 Mechanical Salvage and its prerequisites.
- [ ] Light-round fabrication consumes 1 Salvage + 4 credits and produces 6 rounds.
- [ ] Shell fabrication consumes 1 Salvage + 5 credits and produces 2 shells.
- [ ] Ammunition outputs go to HQ stock, not directly into an active run.
- [ ] Loadout Rack unlocks two presets; if equivalent functionality already exists, no duplicate charge is taken.
- [ ] Fabrication/transactions are atomic.

## 17.6 Library

- [ ] Archive Tablet still unlocks Arcane Pulse through the existing Library sequence.
- [ ] Arcane Pulse is not purchasable with credits alone.
- [ ] Arcane Annotation is unavailable before its prerequisites.
- [ ] Harmonic Focus adds exactly +1 to the Charged synergy result, producing 9 total damage from the v0.2 defaults before other modifiers.
- [ ] Uncharged Arcane Pulse damage remains unchanged.
- [ ] Arcane Pulse range/cooldown remain unchanged by Harmonic Focus.
- [ ] Existing Charged status consumption still works through generic effect data.

## 17.7 Expedition preparation and presets

- [ ] Current Loadout always exists.
- [ ] Two additional presets are available only after Loadout Rack unlock unless already supported.
- [ ] Presets store IDs and desired quantities, not duplicate items.
- [ ] Applying a preset validates all ownership/stock/slot requirements.
- [ ] Invalid preset applies none of its content.
- [ ] Readiness check blocks hard errors and warns for optional omissions.
- [ ] No ammunition/consumable stock is deducted before launch confirmation.
- [ ] Failed launch transaction deducts nothing.
- [ ] Confirmed launch creates a stable run snapshot.

## 17.8 Persistence and regression

- [ ] v0.4 saves migrate without loss of credits, samples, recipes, modules, mutations, weapons, ammo, spells or environmental knowledge.
- [ ] Conditioning I is not double-applied during migration.
- [ ] Project completion, training focus, presets and facility state survive save/load.
- [ ] Death/extraction rules remain unchanged.
- [ ] v0.2, v0.3 and v0.4 acceptance tests continue to pass.
- [ ] A player can complete at least three consecutive expeditions while changing training focus/modules/weapons and using HQ projects.

---

# 18. Playtest questions and telemetry

Use local debug logs/run summaries only. Do not add external analytics or telemetry collection.

Track:

- banked credits earned/spent per expedition;
- mechanical salvage acquired/spent;
- projects completed;
- project purchase refusals by reason;
- training focuses unlocked/selected;
- modules owned/equipped by slot;
- mutations accepted;
- weapons owned/equipped;
- HQ ammunition stock before/after runs;
- ammunition fabricated vs. purchased;
- loadout preset usage;
- readiness warnings/errors;
- Arcane Annotation use;
- expedition completion/death after a build change.

Playtest questions:

1. Does Headquarters feel like a coherent research base rather than a row of menus?
2. Can the player understand the difference between a mutation, module, training focus and learned spell?
3. Does Conditioning II provide a satisfying long-term target without making HP too high?
4. Do Gym focus options create meaningful build choices?
5. Is the Armory Ammunition Press useful without making ammo purchases pointless?
6. Do loadout presets reduce preparation friction without hiding the actual inventory?
7. Does the Library remain mysterious and knowledge-driven?
8. Is Harmonic Focus a noticeable but optional Arcane Pulse specialization?
9. Does a player see clear next steps after returning from an expedition?
10. Does the Project Board avoid overwhelming the player with too many locked upgrades?
11. Are project costs appropriate for actual Annex income, including deaths and partial runs?
12. Does Headquarters progression encourage another expedition rather than encourage endless menu optimization?

If the player spends more time comparing tiny stat increments than preparing to explore, simplify the system.

---

# 19. Explicitly out of scope for v0.5

Do not implement these in this pass:

- a freeform base-building placement/rotation system;
- base upkeep, rent, wages, power bills or hunger/fatigue between runs;
- a new generic progression currency;
- a full RPG skill tree with dozens of nodes;
- a mutation capacity/strain system or mutation removal clinic;
- detailed human-subject experimentation gameplay;
- limb damage, part HP, module durability or random part destruction;
- more than one Gym training focus active at once;
- a large collection of new weapons or spells;
- a full language decoding minigame;
- a new dungeon or boss;
- player housing, decorations as a collectible economy or furniture placement;
- companion recruitment and NPC schedules;
- multiplayer, online services or cloud save changes;
- a general vendor economy with dynamic prices;
- repeated daily login bonuses or time-gated construction;
- automatic ammo purchasing or automatic loadout replenishment;
- changing v0.2 combat damage/cooldowns without a separate balance proposal.

---

# 20. Definition of done

v0.5 is complete when:

1. Headquarters is a compact, navigable and visually coherent hub with clear access to Laboratory, Gym, Library, Armory, Augmentation Rack and Expedition Preparation.
2. The overview shows current character build, resources, new discoveries and available projects.
3. The Project Board loads data-driven projects, derives states/prerequisites and commits purchases atomically.
4. Existing v0.3 Laboratory and v0.4 environmental systems remain intact.
5. Conditioning I is preserved; Conditioning II and the Gym training-focus choices work.
6. Only one training focus is active per expedition and its modifier snapshot is deterministic.
7. Mutations remain distinct from replaceable modules; Conductive Graft remains permanent once accepted.
8. Modules can be viewed, compared and equipped by compatible slot at Headquarters.
9. Armory supports ammunition fabrication after the Ammunition Press project and continues direct purchase/stock transfer.
10. Loadout Rack provides saved presets without duplicating inventory or bypassing costs.
11. Archive Tablet/Arcane Pulse progression remains Library-gated; Arcane Annotation provides optional specialization.
12. Expedition Preparation validates and snapshots the chosen loadout before deducting supplies.
13. Completed projects and all existing player progress persist through death/extraction and save/load.
14. Old saves migrate without duplicated conditioning, missing unlocks or lost inventory.
15. A player can return from at least three consecutive expeditions, use Headquarters progression to change their build, and launch again with a clear understanding of what changed.

---

# 21. Final implementation guidance

**Headquarters progression should connect existing systems, not multiply them.** The Laboratory discovers and fabricates. The Gym develops physical capability. The Library preserves the rarity and knowledge-gated nature of magic. The Armory manages weapons and ammunition. The Augmentation Rack manages replaceable modules. Expedition Preparation turns those choices into one valid run.

**Do not make every progression choice permanent.** Permanent conditioning and accepted mutations should feel consequential; modules and training focus should let the player experiment with different builds between expeditions.

**Do not make every progression choice a stat increase.** Ammunition fabrication, loadout presets, new preparation options and Library attunement are useful because they change what the player can do or how they prepare.

**Do not make new unlocks mandatory.** The player must still be able to enjoy the Mycelium Annex with a basic build. Headquarters development rewards exploration and curiosity rather than demanding repetitive farming.

**Do not blur mutation, module, training and magic.** They have different fictional meanings, persistence rules and UI treatments. Keep them separate in code and in the player's mental model.

The intended result is that returning to Headquarters feels like the beginning of the next expedition's strategy: *What did I learn? What can I build? What should I install? Which training focus suits the next route? How much ammunition should I bring? Which unknown should I investigate next?*

That is the long-term progression loop for Specimen Zero.
