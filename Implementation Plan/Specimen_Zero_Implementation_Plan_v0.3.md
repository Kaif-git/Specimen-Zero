# SPECIMEN ZERO
## Detailed Implementation Plan — v0.3: Research Revolution

**Document type:** Prototype implementation plan / engineering handoff  
**Project:** Specimen Zero  
**Target engine:** Godot 4.x — use the version already configured in the project  
**Game format:** Single-player, turn-based, top-down, grid-based science-fantasy roguelite  
**Primary dungeon:** The Mycelium Annex  
**Status:** Proposed implementation pass following v0.2  
**Companion documents:** `Specimen_Zero_Prototype_GDD_v0.1.docx`, `Specimen_Zero_Prototype_Implementation_Spec_v0.1.md`, and `Specimen_Zero_Implementation_Plan_v0.2.md`  
**Purpose:** Expand the Laboratory into a meaningful, data-driven analysis and experimentation system while preserving the combat, dungeon, economy, persistence and magic foundations from v0.2.

---

# 0. Executive brief

## 0.1 What v0.3 is meant to accomplish

v0.2 makes the Mycelium Annex a more complete expedition: the player has more combat choices, firearms and finite ammunition, active abilities, medicine, modular body equipment, varied enemies, branching rooms and a more interesting route. v0.3 should make the discoveries collected during those expeditions genuinely exciting to bring home.

The Laboratory is one of Specimen Zero's central identity pillars. It must become more than a menu containing two fixed recipes. It should let the player:

1. preserve specimens collected during expeditions;
2. inspect and analyze those specimens;
3. gradually learn their properties;
4. combine specimens using different laboratory methods;
5. discover deterministic, authored outcomes;
6. record successful and unsuccessful experiments in a research notebook;
7. unlock new laboratory equipment and experimental protocols;
8. unlock mutations, consumables, modules and manufacturing blueprints;
9. craft or install those discoveries at Headquarters;
10. use what they learned to prepare a meaningfully different next expedition.

The player should feel like a scientist investigating a strange world, not like a player checking a conventional crafting list.

## 0.2 Scope boundary

v0.3 expands research and experimentation. It does **not** attempt to simulate chemistry, biology or physics at laboratory-science fidelity. The system should be expressive enough to invite experimentation, but bounded enough to implement and test in Godot.

The core architecture is:

- sample definitions describe the real properties of specimens;
- player knowledge records which properties have been discovered;
- laboratory methods define the conditions under which inputs are tested;
- data-driven experiment rules match sample IDs, quantities, tags and methods;
- deterministic results unlock research, projects or blueprints;
- successful first discoveries consume their specified inputs only after confirmation;
- unsupported combinations return their samples and produce a useful observation rather than a random punishment.

**Guiding principle: authored outcomes, emergent clues.** The exact discoveries are designed and data-authored. The player's route to those discoveries is open to experimentation. Shared tags and protocols should support future combinations without writing one special-case function for every sample pair.

## 0.3 Preconditions

Before beginning v0.3:

1. Create a source-control branch or a full project backup from the completed v0.2 state.
2. Run the v0.2 test suite and record the result.
3. Confirm the v0.2 acceptance criteria that affect samples, persistent research, recipes, inventory, Headquarters, save/load and the Library.
4. Inspect the actual project source. Existing IDs, Resources, save fields and implemented outcomes take precedence over stale document examples.
5. Do not rewrite working v0.2 systems merely to match this document's suggested class names. Adapt existing architecture where it is sound.
6. Preserve existing save files through an explicit save-version migration.

If v0.2's full expedition loop is not yet stable, implement the v0.3 data model and test harness in isolation, but do not block critical combat/dungeon bug fixes on the research expansion.

## 0.4 v0.3 is not

Do not implement the following in this pass:

- a free-form chemical or biological simulator;
- arbitrary unlimited ingredient slots;
- random recipe outcomes or random specimen consumption;
- a large research skill tree with dozens of passive percentage bonuses;
- a second dungeon or new major boss;
- a full language translation puzzle system;
- detailed human-subject experimentation gameplay;
- faction reputation, quests or an NPC researcher schedule;
- new turn-based combat systems, Guard, Block, stamina or mana;
- full fluid, fire, temperature or gas simulation (those belong to the later world-simulation phase);
- a general procedural recipe generator that can invent untested results.

---

# 1. Design pillars and expected player loop

## 1.1 Research pillar

**Every specimen is an object of study, not merely a crafting ingredient.** Its family, known traits, hidden traits, source, materials and possible experimental uses should be represented in data.

## 1.2 Experimentation pillar

**Players should be able to try combinations without being punished for curiosity.** Exact recipes have deterministic results. Unsupported combinations do not consume rare samples. The notebook remembers what the player tried and what was observed.

## 1.3 Discovery pillar

**Analysis should create useful knowledge.** It should reveal real properties that also matter elsewhere in the game: material interactions, hazard compatibility, enemy traits, resistance, vulnerabilities and recipe clues.

## 1.4 Preparation pillar

**Research unlocks options; it does not automatically give every finished item.** A discovered blueprint may still require materials and credits to manufacture. A discovered mutation must still be accepted and installed. A discovered consumable formula must still be crafted or purchased.

## 1.5 Expected loop after v0.3

1. **Prepare:** select body modules, weapons, ammunition, abilities and field supplies at Headquarters.
2. **Expedition:** explore the Mycelium Annex, encounter varied enemies and collect secured specimens, salvage and texts.
3. **Return:** die or extract. Existing v0.2 persistence rules apply.
4. **Catalogue:** view newly acquired specimens in the Laboratory.
5. **Analyze:** inspect the specimen's source and basic traits; use available equipment to characterize deeper properties.
6. **Experiment:** place two inputs in the bench, choose an unlocked method and preview the likely result or observation.
7. **Discover:** confirm a valid first-time experiment; consume its specified inputs and unlock a research result.
8. **Develop:** accept a mutation, craft a module or consumable, or improve the Laboratory.
9. **Record:** notebook updates with sample knowledge, tested pairings, discoveries and clues.
10. **Prepare again:** use the new capability during the next expedition.

---

# 2. v0.2 continuity: systems and content that must remain intact

v0.3 is an additive pass. The following v0.2 systems remain authoritative unless the current project has a known implementation bug:

- turn-based, top-down, cardinal grid movement;
- bump-to-melee and separate firearm targeting;
- finite firearm magazines, reserve ammunition and reload turns;
- Repulsor Burst and Overclock Strike;
- Arcane Pulse unlocked through the Rooted Custodian's Archive Tablet and the Library;
- no Guard/Block/Brace action and no mana/stamina bar;
- Field Medkit and free full HP recovery at Headquarters after death/extraction;
- four conceptual module slots (Head, Torso, Arm, Legs), with only implemented modules available;
- secured research samples persist between runs;
- banked credits, unsecured run credits, ammunition and field consumables preserve their v0.2 death/extraction rules;
- 12–14 room route graph, biological/mechanical branches, Research Hub, Field Requisition room, optional reward room, boss chamber and extraction;
- seven regular enemy archetypes and the Rooted Custodian;
- data-driven property/capability interaction rules introduced in v0.2;
- current Research Notebook and bestiary persistence.

Do not change encounter difficulty, firearm values, room generation, active abilities or boss mechanics merely because v0.3 adds more research content. Any later balance change should be separately logged and tested.

## 2.1 Existing sample catalogue to preserve

The v0.2 sample list is the minimum catalogue for this pass:

| Sample / resource | Main source | v0.2 role | v0.3 research role |
|---|---|---|---|
| `fungal_tissue` — Fungal Tissue | Spore Crawler, Spore Stalker, Spore Lobber, incubation containers | Bioelectric Interface Study | Biological characterization; culture experiments |
| `drone_processor` — Drone Processor | Security Drone, mechanical containers | Conductive equipment blueprint / technology research | Electrical characterization; induction experiments |
| `mechanical_salvage` — Mechanical Salvage | Drone, Sentry, crates, armory lockers | Manufacturing resource | Remains a manufacturing material; not a biological specimen |
| `hybrid_sample` — Hybrid Sample | Grafted Sentinel, Specimen Vault | Conductive equipment blueprint | Hybrid-interface characterization and integration experiments |
| `dense_tissue` — Dense Tissue | Containment Brute | Future mutation research | Tissue matrix research and optional module blueprint |
| `spore_sac` — Spore Sac | Spore Lobber, greenhouse container | Future chemical/biological experiments | Culture protocol and spore-related consumable blueprint |
| `core_specimen` — Core Specimen | Rooted Custodian | Boss research record | Advanced optional resonance research |
| `archive_tablet` — Archive Tablet | Rooted Custodian | Library unlock for Arcane Pulse | Remains a Library/magic item; do not convert it into an ordinary lab reagent |

Mechanical Salvage is a resource/material and may be accepted by a manufacturing recipe, but it must not automatically be treated as a biological specimen. Archive Tablet is researched through the Library, not consumed in an ordinary lab experiment.

## 2.2 Existing v0.2 recipes to preserve

The v0.2 plan defines these two recipes. Keep the actual project IDs where already implemented. Do not silently change input quantities or results.

| Recipe | Inputs | Result | Method | Input consumption |
|---|---|---|---|---|
| Bioelectric Interface Study | 2 Fungal Tissue + 1 Drone Processor | Unlock Conductive Graft research / installation option | Standard Assay | Consume on confirmed first discovery |
| Conductive Equipment Blueprint | 1 Drone Processor + 1 Hybrid Sample | Unlock the v0.2 Conductive Equipment / Reinforced Armature blueprint outcome | Standard Assay | Consume on confirmed first discovery |

**Continuity note:** Earlier v0.1 material uses the name `Resonance Implement` for a related craftable outcome, while v0.2 describes the second recipe as a Conductive Equipment Blueprint and references Reinforced Armature. Before implementing this recipe, inspect the current project's actual Resource IDs and saved unlock IDs. Preserve them. If the project has one canonical output, keep that output and update only the display text if needed. Do not create duplicate unlocks or rename a saved ID during v0.3.

The v0.2 two-input matching rule remains order-independent. v0.3 extends the rule model to support method conditions and tag requirements without invalidating these existing recipes.

---

# 3. Research architecture overview

The research system is divided into six connected but separate responsibilities:

| System | Responsibility | Example |
|---|---|---|
| Specimen catalogue | Stores sample definitions and real properties | Fungal Tissue is organic and regenerative |
| Player knowledge | Stores what the scientist has learned | The player has characterized Fungal Tissue's conductive response |
| Laboratory equipment | Determines which analysis/experiment methods are available | Culture Incubator unlocks Culture Incubation |
| Experiment resolver | Matches inputs, quantities, protocol and requirements | Spore Sac + Fungal Tissue + Culture Incubation |
| Research results | Unlocks a project, mutation, module or blueprint | Spore Suppressant formula discovered |
| Research notebook | Presents discoveries, unknowns, history and clues | Records both tested pairings and successful results |

The Laboratory UI must not become the authoritative owner of these rules. It sends requests to the research services and displays their responses.

## 3.1 Important separation: real properties vs. discovered knowledge

Every specimen has its complete simulation properties in data from the moment it exists. The player does not automatically know all of those properties.

- **World truth:** used by combat, hazard, interaction and experiment systems. It contains all real tags/properties.
- **Player knowledge:** determines which properties appear as known in inspection, catalogue and notebook UI.
- **Experiment logic:** may use the real properties to produce a deterministic observation, but the UI only reveals the information the player has learned.

Do not remove an entity's real `conductive` tag just because the player has not discovered it. Unknown information is a presentation/knowledge state, not a change to simulation truth.

## 3.2 No research currency in v0.3

Do not add a new generic `Research Points`, `Science XP`, `Insight` or similar currency. Progress comes from acquiring and studying specimens, conducting experiments, and unlocking defined results. Existing credits remain the currency for purchases and manufacturing fees.

This avoids a second grind loop and keeps the resource economy understandable.

---

# 4. Specimen data and property catalogue

## 4.1 SpecimenData Resource

Use the project's existing sample/item Resource if it can represent the following fields. Otherwise extend it or create `SpecimenData.tres` definitions.

Required fields:

```gdscript
class_name SpecimenData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var family_id: StringName
@export var source_tags: Array[StringName] = []
@export var simulation_tags: Array[StringName] = []
@export var material_tags: Array[StringName] = []
@export var known_after_survey: Array[StringName] = []
@export var known_after_characterization: Array[StringName] = []
@export var analysis_text: String
@export var characterization_text: String
@export var icon: Texture2D
@export var stack_limit: int = 99
@export var is_unique: bool = false
@export var can_be_used_as_experiment_input: bool = true
```

Field names may follow existing naming conventions. Keep static definitions separate from inventory quantities and player knowledge.

## 4.2 Property vocabulary for the Annex

Use a controlled vocabulary of `StringName` tags. Tags are not prose strings and should be validated.

Initial v0.3 tags:

| Tag | Meaning | Possible use |
|---|---|---|
| `organic` | Biological material | Culture, medicine, biological compatibility |
| `mechanical` | Manufactured/mechanical material | Fabrication, machine compatibility |
| `hybrid` | Integrated biological/mechanical origin | Hybrid integration |
| `conductive` | Transmits an electrical effect | Induction methods and future hazards |
| `regenerative` | Associated with tissue recovery/growth | Biological research clue |
| `spore_bearing` | Carries or produces spores | Culture and spore research |
| `volatile` | Reacts strongly under certain conditions | Controlled culture/chemical study |
| `computational` | Stores or processes machine logic | Machine research |
| `power_storage` | Stores electrical energy | Induction research |
| `mechanical_interface` | Biological material interfaces with machinery | Hybrid integration |
| `dense` | High-density biological structure | Reinforcement research |
| `impact_resistant` | Resists blunt/impact effects | Material study |
| `anomalous` | Does not fit known biological/mechanical categories | Advanced research clue |
| `resonant` | Responds to a recurring energy/magical signature | Core research and later magic synergy |
| `arcane_text` | Contains a magical/linguistic inscription | Library-only text study |

Do not add dozens of speculative tags during v0.3. Add a new tag only when an implemented rule or a readable player-facing discovery needs it.

## 4.3 Initial specimen property definitions

The following are proposed v0.3 content definitions. Adjust names only if the current project already has canonical equivalents. The simulation tags are always present. The `Survey` and `Characterization` columns determine what the UI reveals as knowledge.

| Specimen | Family | Real properties | Revealed by Survey | Revealed by Characterization |
|---|---|---|---|---|
| Fungal Tissue | Biological | `organic`, `regenerative`, `conductive` | `organic`, `regenerative` | `conductive` |
| Drone Processor | Mechanical | `mechanical`, `computational`, `conductive`, `power_storage` | `mechanical`, `computational` | `conductive`, `power_storage` |
| Hybrid Sample | Hybrid | `organic`, `mechanical`, `hybrid`, `mechanical_interface`, `conductive` | `hybrid`, `mechanical_interface` | `conductive`, `organic`, `mechanical` |
| Dense Tissue | Biological | `organic`, `dense`, `impact_resistant`, `regenerative` | `organic`, `dense` | `impact_resistant`, `regenerative` |
| Spore Sac | Biological | `organic`, `spore_bearing`, `volatile` | `organic`, `spore_bearing` | `volatile` |
| Core Specimen | Anomalous/Hybrid | `hybrid`, `anomalous`, `resonant`, `conductive` | `anomalous`, `hybrid` | `resonant`, `conductive` |
| Mechanical Salvage | Material | `mechanical`, `conductive` (only when the actual salvage definition uses conductive material) | `mechanical` | `conductive` if characterized |
| Archive Tablet | Text/Artifact | `arcane_text`, `anomalous` | `arcane_text` after recovery/Library inspection | Library deciphering reveals the language/result |

Mechanical Salvage is not required to be characterized through the biological specimen workflow. It can remain a material with an inspectable definition. Archive Tablet must remain in the Library path; it is not inserted into lab experiment slots in this prototype.

## 4.4 Survey and Characterization states

Each specimen type in player knowledge has one of these states:

- `UNKNOWN`: specimen has not been collected or seen in the catalogue.
- `COLLECTED`: one or more copies are secured; identity and source family appear, but properties are not yet revealed.
- `SURVEYED`: first analysis has revealed the specimen's broad family, basic information and `known_after_survey` properties.
- `CHARACTERIZED`: deeper analysis has revealed all specimen properties and a detailed notebook entry.

Rules:

1. Collecting the first copy adds the specimen to the catalogue as `COLLECTED`.
2. Survey is free, outside the expedition, and consumes no sample.
3. Characterization is free once the required analyzer/protocol has been unlocked; it consumes no sample.
4. Survey and Characterization are each performed once per specimen type, not once per stack.
5. A sample can still be used as an experiment input regardless of whether it is characterized. Player knowledge is not a hard lock on experimentation.
6. A player who already knows a recipe from an external source can perform it when they have the inputs and the required method. Do not force the player to discover the hint in-game first.
7. Characterization can reveal experiment clues, but it should not reveal the output name of every unknown recipe.

Survey/Characterization are Headquarters operations and do not advance a dungeon turn.

## 4.5 Sample inventory rules

- Secured samples continue to persist immediately when collected, as established in v0.1/v0.2.
- Sample inventory is separate from expedition ammunition, medkits, run credits and ordinary temporary pickups.
- Samples stack by `specimen_id`.
- Each stack shows quantity and whether at least one analysis stage is incomplete.
- Experiment input selection reserves quantities in the UI but does not subtract them until a successful experiment is committed.
- A failed, unsupported or cancelled experiment returns all reserved quantities automatically.
- A successful experiment consumes only the exact quantity declared by its rule.
- Never allow sample quantities to become negative.

---

# 5. Laboratory equipment and protocols

## 5.1 Equipment model

The Laboratory begins with a Basic Analyzer and Standard Mixing Station. New apparatus is unlocked by studying particular specimen families. Apparatus unlocks are persistent and do not consume the specimen that revealed them.

| Equipment ID | Display name | Purpose | Unlock |
|---|---|---|---|
| `basic_analyzer` | Basic Analyzer | Survey and baseline characterization | Starting equipment |
| `standard_mixing_station` | Standard Mixing Station | Standard two-input experiments | Starting equipment |
| `culture_incubator` | Culture Incubator | Biological growth/culture protocol | Survey Spore Sac and Fungal Tissue |
| `electrical_induction_rig` | Electrical Induction Rig | Controlled electrical stimulation | Characterize Drone Processor |
| `hybrid_integration_bench` | Hybrid Integration Bench | Test organic/mechanical interfaces | Characterize Hybrid Sample |

Equipment is represented in the lab scene and in campaign unlock data. It does not need a separate upgrade level in v0.3.

## 5.2 Protocols

A protocol describes the method/condition applied to an experiment. Protocols are not consumable items and do not cost a world turn.

| Protocol ID | Display name | Equipment | Compatible input intent | Unlock |
|---|---|---|---|---|
| `standard_assay` | Standard Assay | Standard Mixing Station | General pairwise compatibility | Starting |
| `culture_incubation` | Culture Incubation | Culture Incubator | Primarily `organic`, `spore_bearing`, `regenerative` inputs | Spore Sac + Fungal Tissue survey |
| `electrical_induction` | Electrical Induction | Electrical Induction Rig | At least one `conductive` or `power_storage` input | Drone Processor characterization |
| `hybrid_integration` | Hybrid Integration | Hybrid Integration Bench | At least one `hybrid` or `mechanical_interface` input | Hybrid Sample characterization |

The compatibility list is a clue and validation aid, not a rigid rule that blocks every creative experiment. The experiment resolver checks whether a recipe requires a protocol. If no recipe matches, the notebook may still record a general observation based on the input tags.

## 5.3 Protocol availability UX

- Locked protocols appear as silhouettes only after their relevant specimen has been collected; otherwise keep them undisclosed.
- The locked state displays the required apparatus and a hint, e.g. `Study a spore-bearing specimen to understand culture conditions`.
- Once unlocked, protocol selection is a compact tab/dropdown in the Experiment Bench.
- Selecting a protocol shows its apparatus and a short explanation.
- If a protocol is incompatible with both inputs, do not prevent the experiment from being attempted. Show a warning such as `These samples may not respond to this method`; if no recipe matches, return inputs and record an observation.
- An exact known recipe with the wrong protocol must not accidentally resolve to a different recipe.

---

# 6. Experimentation system

## 6.1 Goals

The bench should be fast to use, easy to understand and generous toward experimentation. It should avoid both extremes:

- not a fixed list of recipes that removes the joy of discovery;
- not a limitless freeform chemistry simulator that requires thousands of special cases.

Use a data-driven rule set. Each authored rule defines an exact result. General property matching can generate a hint or observation when no exact rule matches.

## 6.2 Input model

For v0.3, an experiment uses:

- Input Slot A: one specimen/material stack and quantity;
- Input Slot B: one specimen/material stack and quantity;
- Protocol: one unlocked laboratory method.

The order of A and B does not matter unless a future recipe explicitly declares order sensitivity. v0.3 recipes are all order-independent.

Do not add a third ingredient slot in this pass. If a rule needs three units, its input quantity requirements can specify 2 units of A plus 1 of B. Do not make the player manage more UI slots than necessary.

## 6.3 Experiment flow

1. Player opens Laboratory → Experiment Bench.
2. Player selects an available input stack for Slot A.
3. Player sets a quantity, not exceeding the available secured amount.
4. Player selects Slot B and its quantity.
5. Player selects an unlocked protocol.
6. UI shows a neutral preview: input names/quantities, protocol, and whether the player has previously tested the combination.
7. Player presses `Run Analysis`.
8. Resolver searches all loaded `ExperimentRuleData` entries. It matches protocol, input IDs/quantities or tag predicates, and any additional required research conditions.
9. If a valid undiscovered result is found, show an outcome preview and exact consumption summary. Player must press `Confirm Experiment` to commit.
10. If the outcome is a non-consuming observation, display it and record it in the notebook.
11. If no rule matches, display a deterministic compatibility observation / `No stable result recorded. Samples returned.`; do not consume the inputs.
12. If the player cancels, closes the panel or lacks sufficient input quantity, nothing is consumed and no discovery is unlocked.
13. After a successful commit, update inventory, campaign unlocks, notebook, lab equipment, UI notifications and save state atomically.

The player must never lose rare samples because of an accidental click, an unsupported combination or a UI close.

## 6.4 Outcome types

Every experiment resolution must return one of the following typed outcomes:

| Outcome | Meaning | Consume inputs? | Persistent effect |
|---|---|---:|---|
| `DISCOVERY` | First-time valid rule result | Yes, exactly as rule specifies | Unlock project, mutation, blueprint, protocol or item recipe |
| `ALREADY_KNOWN` | Rule was previously completed | No | Show existing notebook result |
| `OBSERVATION` | No recipe, but the property combination yields a known clue | No | Add a journal observation once |
| `NO_STABLE_RESULT` | No meaningful interaction recognized | No | Record tested combination if new |
| `INVALID` | Missing inputs, locked apparatus, invalid quantities or malformed selection | No | No research record beyond optional UI error |
| `CANCELLED` | Player cancels preview | No | No change |

Never use random chance for discovery success/failure in v0.3.

## 6.5 Recipe matching

`ExperimentResolver` must not contain branches such as `if sample_a.id == &"fungal_tissue"`. It loads rule Resources from ContentRegistry and compares definitions.

Support these match predicates:

- exact item/specimen IDs;
- minimum quantities per input;
- family IDs;
- required tags;
- forbidden tags;
- required protocol ID;
- required lab equipment ID;
- optional prerequisite research ID;
- optional order sensitivity flag (unused by v0.3 rules).

Matching priority:

1. exact IDs + quantities + protocol;
2. exact IDs + quantities where the rule permits any protocol;
3. tag/family predicate rules;
4. generic observation/hint rules.

If two discovery rules match the same input set and protocol, ContentRegistry must report an ambiguity and block that content from shipping until resolved. Never choose a random result or silently pick the first array entry.

## 6.6 Input reservation and atomic commit

- Selecting inputs in the UI only creates a local reservation/preview; persistent inventory remains unchanged.
- On confirmation, ResearchSystem revalidates stack quantity, recipe status, protocol unlock and required equipment.
- The system creates a transaction record containing inputs to consume and outputs/unlocks to add.
- Validate the full transaction before applying any changes.
- Apply consumption and unlocks together.
- Save only after successful state update.
- If validation fails, apply none of the changes and show the reason.

This prevents a bug where an input is consumed but the result fails to unlock, or the same discovery is granted twice.

## 6.7 Unsupported combinations and clues

Unsupported combinations are not dead ends. The system may produce a hint from the specimens' real property tags, but it must not disclose a hidden property the player has not learned unless the experiment itself provides that observation.

Example observation rules:

| Condition | Observation shown |
|---|---|
| Both inputs share `conductive` | `A faint response is detected across both samples. An electrical method may reveal more.` |
| One input is `organic`, other is `mechanical` | `The samples do not combine cleanly, but the interface between them remains stable.` |
| One input is `spore_bearing` and protocol is not Culture Incubation | `The specimen releases dormant particles, but the current conditions do not sustain growth.` |
| One input is `resonant` and protocol is Standard Assay | `The sample produces a recurring signal that the standard apparatus cannot isolate.` |
| No compatible rule/pattern | `No stable result recorded. Samples returned.` |

Observations are deterministic and recorded once per normalized input/protocol key. Repeating the same unsupported experiment should show the previous note instead of spamming duplicate entries.

---

# 7. Exact v0.3 experiment content

The following content is the complete minimum set for v0.3: two existing v0.2 discoveries plus three new discoveries. Build exactly these first; don't add more content until the full flow is tested.

## 7.1 Recipe 01 — Bioelectric Interface Study (preserve v0.2)

| Field | Definition |
|---|---|
| ID | `recipe_bioelectric_interface` (preserve current project ID) |
| Inputs | 2 × `fungal_tissue` + 1 × `drone_processor` |
| Protocol | `standard_assay` |
| Equipment | `standard_mixing_station` |
| Order | Unimportant |
| Result type | Research / mutation unlock |
| Result ID | `conductive_graft_research` or existing canonical unlock ID |
| Consumes | 2 Fungal Tissue + 1 Drone Processor on confirmed first discovery |
| Repeat behaviour | `ALREADY_KNOWN`; consumes nothing |
| Player-facing result | Conductive Graft becomes available for acceptance/installation at the Laboratory |

Existing mutation effect from v0.1/v0.2 must remain: bump attacks apply `Charged` for 2 turns; electrical floor hazards deal +1 damage to the player while the mutation is installed. Do not change this effect as part of v0.3.

## 7.2 Recipe 02 — Conductive Equipment Blueprint (preserve v0.2)

| Field | Definition |
|---|---|
| ID | Preserve the current canonical recipe ID |
| Inputs | 1 × `drone_processor` + 1 × `hybrid_sample` |
| Protocol | `standard_assay` |
| Equipment | `standard_mixing_station` |
| Order | Unimportant |
| Result type | Blueprint unlock |
| Result | Existing v0.2 Reinforced Armature / Conductive Equipment outcome |
| Consumes | 1 Drone Processor + 1 Hybrid Sample on confirmed first discovery |
| Repeat behaviour | `ALREADY_KNOWN`; consumes nothing |
| Player-facing result | Unlock the current project's corresponding module/equipment crafting option |

Implementation note: inspect current data and save IDs to resolve the v0.1 `Resonance Implement` vs v0.2 `Reinforced Armature/Conductive Equipment` naming. Preserve the live project's IDs and current v0.2 effect/stat values. v0.3 must not produce duplicate items or unlocks.

## 7.3 Recipe 03 — Spore Filtration Study

| Field | Definition |
|---|---|
| ID | `recipe_spore_filtration` |
| Inputs | 1 × `spore_sac` + 1 × `fungal_tissue` |
| Protocol | `culture_incubation` |
| Equipment | `culture_incubator` |
| Order | Unimportant |
| Result type | Consumable blueprint unlock |
| Result ID | `blueprint_spore_suppressant` |
| Consumes | 1 Spore Sac + 1 Fungal Tissue on confirmed first discovery |
| Repeat behaviour | `ALREADY_KNOWN`; consumes nothing |
| Discovery text | `The spore sac's active compounds can be separated from the carrier tissue. A temporary filtration compound is possible.` |

### Spore Suppressant crafting recipe

| Field | Definition |
|---|---|
| Item ID | `spore_suppressant` |
| Output | 1 consumable |
| Crafting inputs | 1 × Mechanical Salvage |
| Credit fee | 6 banked credits |
| Crafting location | Laboratory Fabrication panel / existing HQ crafting panel |
| Turn cost | None; Headquarters operation |
| Stack limit | 3 |
| Use effect | Remove `spored` from the player and grant `spore_resistant` for 3 completed world turns |
| Use turn cost | 1 in an expedition |
| Persistence | Crafted item enters expedition inventory only when packed before a run; unused expedition consumables follow v0.2 death/extraction rules |

If the existing status ID is not `spored`, preserve the current canonical status ID. This item is an optional specialist countermeasure; it does not replace Field Medkits.

## 7.4 Recipe 04 — Dense Matrix Integration

| Field | Definition |
|---|---|
| ID | `recipe_dense_matrix_integration` |
| Inputs | 1 × `dense_tissue` + 1 × `hybrid_sample` |
| Protocol | `hybrid_integration` |
| Equipment | `hybrid_integration_bench` |
| Order | Unimportant |
| Result type | Module blueprint unlock |
| Result ID | `blueprint_dense_dermis` |
| Consumes | 1 Dense Tissue + 1 Hybrid Sample on confirmed first discovery |
| Repeat behaviour | `ALREADY_KNOWN`; consumes nothing |
| Discovery text | `The dense tissue maintains structural integrity when joined to the hybrid interface. A reinforced dermal module can be manufactured.` |

### Dense Dermis module

| Field | Definition |
|---|---|
| Module ID | `dense_dermis` |
| Slot | Torso |
| Effect | Reduce incoming physical melee damage by 1, minimum damage 1 |
| Drawback | Electrical damage received increases by 1 |
| Crafting inputs | 1 × Fungal Tissue + 2 × Mechanical Salvage |
| Credit fee | 20 banked credits |
| Crafting location | Laboratory Fabrication panel |
| Equip location | Headquarters module loadout |
| Persistence | Blueprint and owned module persist through death |

The effect must be expressed through generic damage modifier data, not a `dense_dermis` check in CombatResolver. Show the drawback in both the research result and equipment preview.

## 7.5 Recipe 05 — Core Resonance Study (optional post-boss discovery)

| Field | Definition |
|---|---|
| ID | `recipe_core_resonance` |
| Inputs | 1 × `core_specimen` + 1 × `drone_processor` |
| Protocol | `electrical_induction` |
| Equipment | `electrical_induction_rig` |
| Order | Unimportant |
| Prerequisite | Archive Tablet recovered; Core Specimen characterized |
| Result type | Head-module blueprint unlock |
| Result ID | `blueprint_core_resonator` |
| Consumes | 1 Core Specimen + 1 Drone Processor on confirmed first discovery |
| Repeat behaviour | `ALREADY_KNOWN`; consumes nothing |
| Discovery text | `The core specimen carries a repeatable resonance. The processor can isolate and focus it into a compact resonator.` |

### Core Resonator module

| Field | Definition |
|---|---|
| Module ID | `core_resonator` |
| Slot | Head |
| Effect | Arcane Pulse range +1, capped by its configured maximum range |
| Drawback | No additional drawback in v0.3 |
| Crafting inputs | 3 × Mechanical Salvage |
| Credit fee | 25 banked credits |
| Crafting location | Laboratory Fabrication panel |
| Equip location | Headquarters module loadout |
| Persistence | Blueprint and owned module persist through death |

This is optional. Do not make the Core Resonator necessary to finish the Annex or to use Arcane Pulse. It rewards a player who revisits the Laboratory after defeating the boss.

## 7.6 Content scope check

The five rules above are enough to prove:

- preservation of old recipes;
- multiple specimen families;
- property-aware experimental protocols;
- mutation unlocks;
- consumable blueprints;
- module blueprints;
- optional post-boss research;
- recipe-to-manufacturing flow.

Do not add extra recipes until these five are fully implemented and tested.

---

# 8. Manufacturing and unlock lifecycle

## 8.1 Discovery is not ownership

The following states must remain distinct:

1. **Unknown:** the player has not discovered the result.
2. **Discovered:** the research notebook records the result and the relevant blueprint/protocol is unlocked.
3. **Available to craft/install:** required apparatus, materials and credits are available.
4. **Crafted/owned:** the output item/module exists in the Headquarters inventory.
5. **Equipped/packed:** the owned module is installed or the consumable/ammunition is transferred to an expedition loadout.

A recipe discovery must not silently grant a finished module unless its result is explicitly a direct unlock with no manufacturing cost.

## 8.2 Crafting flow

1. Player opens Laboratory → Fabrication.
2. UI lists only discovered blueprints, with a secondary filter for unavailable/incomplete items.
3. Selecting an item shows required materials, banked-credit fee, current inventory, output quantity, slot and effect.
4. Craft button is disabled if requirements are missing.
5. Confirming craft revalidates inventory and credits.
6. Materials and credits are consumed atomically; output is added to persistent Headquarters inventory.
7. UI displays a success notification and updates module/item availability.
8. Crafting is a Headquarters action and does not advance a world turn.

## 8.3 Manufacturing recipe data

Use a data-driven `CraftingRecipeData` Resource. Suggested fields:

- `id`;
- `display_name`;
- `output_item_id`;
- `output_quantity`;
- array of `{item_id, quantity}` inputs;
- `credit_cost`;
- required `blueprint_id` or `research_id`;
- required station/equipment ID;
- optional item/slot tags;
- icon and description.

Do not hard-code individual crafting recipes inside the Laboratory UI or CampaignState.

## 8.4 Installation flow

Mutations and modules follow different ownership rules:

- Conductive Graft is a permanent body mutation accepted at the Laboratory after the Bioelectric Interface Study. It is not crafted from salvage.
- Dense Dermis and Core Resonator are modules. The blueprint unlocks the ability to craft them; crafting creates an owned module; equipping occurs at the Headquarters loadout screen.
- Spore Suppressant is a consumable blueprint. It must be crafted before it can be packed for an expedition.
- Existing Reinforced Armature / Conductive Equipment output must follow the live v0.2 implementation.

Every confirmation screen shows the exact effect, slot, cost, drawback and persistence.

---

# 9. Research Notebook

## 9.1 Notebook purpose

The Research Notebook is the permanent record of the scientist's discoveries. It should encourage curiosity and help the player remember what they have already tried.

It is not a wiki that reveals all recipes. It records the player's knowledge and provides clues without giving away undiscovered results.

## 9.2 Notebook sections

| Section | Contents |
|---|---|
| Specimen Catalogue | Collected specimens, source, family, survey/characterization state and known properties |
| Experiment Log | Tested input pairings, protocol used, date/run index, observation and result |
| Discoveries | Completed research IDs, mutations, blueprints, protocols and unlock notifications |
| Manufacturing | Discovered blueprints, required materials and craft status |
| Bestiary Links | Enemy entries and which specimen types they can drop |
| Texts & Anomalies | Archive Tablet and other special texts; links to the Library rather than lab recipe slots |

## 9.3 Experiment history rules

- Normalize an experiment key by sorting input IDs and combining quantities with protocol ID.
- Store one entry per unique key and outcome state.
- Repeating the same failed experiment does not create duplicate notebook rows.
- A result that changes after a later discovery may update the existing entry with a new note, but must preserve the original discovery history.
- The log records the actual protocol and quantities used.
- The player can filter by sample, protocol, result type and discovered/undiscovered status.

## 9.4 Clue presentation

Clues should be short, atmospheric and useful. Examples:

- `The fungal tissue's response changes under sustained culture conditions.`
- `The processor contains an electrical pathway that the basic analyzer cannot isolate.`
- `The hybrid sample contains an interface between organic and mechanical structures.`
- `The core specimen produces a repeating resonance beyond the standard assay's range.`

A clue may mention a discovered property. It should not reveal the full undiscovered recipe or output item name.

---

# 10. Laboratory UI / UX

## 10.1 Screen structure

Keep the Laboratory inside the existing Headquarters scene. Use a single station view with clear tabs/panels rather than a new minigame or several scene transitions.

Top bar:
- Laboratory title;
- banked credits;
- secured specimen count;
- number of new catalogue entries;
- close/back control.

Navigation tabs:
1. Specimen Catalogue
2. Analysis
3. Experiment Bench
4. Fabrication
5. Research Notebook

Use a panel-based layout that works at the project's current logical resolution. The map and dungeon HUD are not visible while in Headquarters.

## 10.2 Specimen Catalogue layout

Suggested three-column layout:

- **Left:** specimen family filters and collected specimen list;
- **Centre:** selected sample sprite, name, source and quantity;
- **Right:** known properties, unknown-property placeholders, survey/characterization state and relevant research clues.

Each property row has:
- icon;
- property name if known, otherwise `Unknown property`;
- one-line player-facing explanation;
- a known/unknown marker that does not rely on colour alone.

## 10.3 Analysis layout

Show current analyzer equipment and available actions:

- `Survey` if the specimen is `COLLECTED`;
- `Characterize` if the required equipment/protocol is unlocked and the specimen is only `SURVEYED`;
- `View Findings` when already characterized.

Before an action, explain whether it costs a sample. In v0.3 Survey and Characterization cost no samples and no credits.

After analysis, reveal properties progressively with a small visual animation and a concise log entry. Do not play a long mandatory cutscene.

## 10.4 Experiment Bench layout

Use four regions:

- **Input inventory:** left panel, grouped by sample family and searchable;
- **Input slots:** centre panel with Slot A and Slot B, quantities and remove controls;
- **Protocol selector:** compact row above/below slots, showing available method and apparatus;
- **Result/Notebook preview:** right panel showing a known result, likely observation, previous attempt or unknown result without spoilers.

Bottom action row:
- `Clear Inputs`;
- `Run Analysis`;
- after a valid discovery preview, `Confirm Experiment` and `Cancel`.

The screen must visibly distinguish:
- available quantity;
- quantity selected for this experiment;
- exact quantity that will be consumed;
- already-discovered result;
- unsupported combination with no consumption.

## 10.5 Fabrication layout

Use the blueprint list on the left and selected recipe on the right. Show output image, description, effect, slot, ingredients, credit cost, owned/crafted state and `Craft` button.

If a material is missing, show the missing quantity and an optional source hint such as `Commonly recovered from containment units`. Do not reveal unknown dungeon content or invent new drop sources.

## 10.6 Notebook layout

Use filterable lists and a detail panel. The player should be able to return to an old discovery and quickly remember what it did.

## 10.7 Feedback and error states

Required messages:

| Situation | Message |
|---|---|
| No input in a slot | `Select a specimen or material.` |
| Input quantity too low | `Not enough secured material.` |
| Protocol locked | `This laboratory method has not been developed.` |
| Valid undiscovered recipe | `A stable result is possible. Review inputs before confirming.` |
| Already discovered | `This result is already in the Research Notebook.` |
| Unsupported combo | `No stable result recorded. Samples returned.` |
| Observation discovered | Show the observation text and `Added to Research Notebook.` |
| Experiment cancelled | `Experiment cancelled. No samples consumed.` |
| Craft missing ingredients | `Insufficient materials.` |
| Craft missing credits | `Insufficient banked credits.` |
| Craft success | `Manufacturing complete.` |
| Mutation accepted | `Conductive Graft installed.` |

Do not use a generic red failure panel for all cases. Distinguish invalid input from a legitimate scientific negative result.

---

# 11. Library and Magic continuity

Magic remains rare and separate from ordinary lab manufacturing.

## 11.1 Arcane Pulse path stays intact

- Rooted Custodian drops the Archive Tablet.
- Player returns to Headquarters.
- Library displays the recovered text and its source.
- Player uses the existing v0.2 deciphering action.
- Arcane Pulse unlocks.

Do not make Arcane Pulse a normal laboratory experiment or craftable item. The Core Resonance Study in v0.3 is an optional technology/magic interface research result after the spell is already available or the tablet has been recovered.

## 11.2 Library data separation

Use separate data IDs for:

- recovered text item;
- language family or text type;
- decipher state;
- spell unlock result.

Do not insert `archive_tablet` into the generic two-sample lab slots. The Laboratory may show a read-only link to the Library entry for contextual awareness.

## 11.3 Future-proofing without implementing a full language game

v0.3 may use a `TextData` Resource with source, text family, decipher prerequisite and unlock result, but must not build partial-translation puzzles, vocabulary grids or a full linguistic simulation. Keep the current one-action Library unlock.

---

# 12. Godot implementation architecture

## 12.1 Responsibility split

Use existing classes if they already provide equivalent responsibilities. Suggested target split:

| Component | Responsibility | Must not own |
|---|---|---|
| `ContentRegistry` | Load/index/validate sample, protocol, equipment, recipe, project and crafting Resources | Run-time inventory quantities or UI presentation |
| `SpecimenInventory` or existing Inventory | Store secured sample quantities and perform atomic quantity changes | Recipe outcome logic |
| `ResearchKnowledge` | Store survey/characterization states and discovered properties | Static sample definitions |
| `LaboratoryService` | Execute survey/characterization requests, check unlocked apparatus | Rendering of UI panels |
| `ExperimentResolver` | Match inputs/protocol to deterministic rule data; produce preview result | Directly consuming samples or modifying UI |
| `ResearchSystem` | Validate/commit experiment transactions and persist discoveries | Drawing experiment UI |
| `NotebookService` | Normalize keys and store experiment log/discovery entries | Recalculate recipe logic |
| `CraftingService` | Validate blueprint/material/credit requirements and atomically craft output | Hard-coded per-item crafting branches |
| `CampaignState` | Persistent unlock IDs, inventory, knowledge, research history and owned modules | Every rule implementation |
| Laboratory UI | Select inputs, choose protocol, submit requests and display result | Directly mutate campaign data |
| `SaveManager` | Versioned save/load and migrations | Live UI selection state or uncommitted experiment preview |

## 12.2 Suggested Resources

### `SpecimenData`

- `id: StringName`
- `display_name: String`
- `description: String`
- `family_id: StringName`
- `simulation_tags: Array[StringName]`
- `material_tags: Array[StringName]`
- `known_after_survey: Array[StringName]`
- `known_after_characterization: Array[StringName]`
- `analysis_text: String`
- `characterization_text: String`
- `source_tags: Array[StringName]`
- `stack_limit: int`
- `is_unique: bool`
- `can_be_used_as_experiment_input: bool`

### `LaboratoryEquipmentData`

- `id`, `display_name`, `description`;
- `equipment_tags`;
- `unlocked_by_research_id` or `starting_unlocked`;
- supported protocol IDs;
- icon/scene reference.

### `ExperimentProtocolData`

- `id`, `display_name`, `description`;
- required equipment ID;
- compatible input tags (for preview/hints);
- optional forbidden tag combinations;
- default method text;
- icon.

### `ExperimentRuleData`

- `id`, `display_name`, discovery text;
- input A matcher;
- input B matcher;
- required quantities;
- required protocol ID;
- required equipment ID;
- prerequisite research IDs;
- result type;
- output research/project/blueprint/item ID;
- input consumption list;
- repeat behaviour;
- order sensitivity;
- priority;
- optional clue/observation references.

An input matcher should support exact IDs and tag/family requirements. v0.3's concrete discoveries can mostly use exact IDs; the property matcher proves the extensible framework.

### `ResearchProjectData`

- `id`, `display_name`, description;
- source specimen IDs;
- prerequisite research IDs;
- unlock result IDs;
- notebook text;
- optional icon.

### `CraftingRecipeData`

- `id`, `display_name`;
- output item/module ID and quantity;
- input item IDs and quantities;
- credit cost;
- required blueprint/research ID;
- required station/equipment ID;
- output description/icon.

### `ResearchObservationData`

- `id`;
- input matchers or tag predicate;
- protocol condition (optional);
- one-line observation text;
- notebook category;
- uniqueness key behaviour.

## 12.3 Runtime knowledge model

Store player knowledge by stable IDs, not copies of whole Resource objects.

Example conceptual save data:

```gdscript
{
    "specimen_knowledge": {
        "fungal_tissue": {
            "state": "characterized",
            "known_properties": ["organic", "regenerative", "conductive"]
        },
        "drone_processor": {
            "state": "surveyed",
            "known_properties": ["mechanical", "computational"]
        }
    },
    "unlocked_lab_equipment": [
        "basic_analyzer",
        "standard_mixing_station"
    ],
    "unlocked_protocols": ["standard_assay"],
    "discovered_research_ids": [],
    "discovered_blueprint_ids": [],
    "experiment_history": [],
    "manufactured_item_counts": {},
    "owned_module_ids": []
}
```

This is conceptual. Follow the project's existing naming and serialization conventions.

## 12.4 Signals/events

The research system should emit typed signals/events such as:

- `specimen_added(specimen_id, new_quantity)`;
- `specimen_surveyed(specimen_id)`;
- `specimen_characterized(specimen_id, revealed_properties)`;
- `lab_equipment_unlocked(equipment_id)`;
- `protocol_unlocked(protocol_id)`;
- `experiment_previewed(preview)`;
- `experiment_committed(result_id, consumed_inputs)`;
- `experiment_observed(observation_id)`;
- `research_discovered(research_id)`;
- `blueprint_unlocked(blueprint_id)`;
- `craft_completed(output_id, quantity)`;
- `notebook_entry_added(entry_id)`.

UI listens to these events and refreshes relevant panels. Do not create direct node-path dependencies between unrelated UI panels and CampaignState.

## 12.5 Startup validation

ContentRegistry must validate:

- duplicate specimen IDs;
- unknown property tags;
- analysis properties not present in the real property list;
- protocol with missing equipment;
- rule with unknown sample/material IDs;
- rule with missing protocol/equipment;
- ambiguous rule matches;
- unknown research/blueprint/result IDs;
- output blueprint with missing crafting recipe;
- crafting recipe with unknown input/output item IDs;
- module output with incompatible slot or modifier definition;
- observation with invalid predicate tags;
- impossible sample quantity or negative cost.

Report the Resource path and exact invalid field. Invalid research content should fail a content validation test rather than silently disappear.

---

# 13. Save, persistence and migration

## 13.1 Persistent data

Persist:

- secured specimen counts;
- specimen Survey/Characterization state;
- discovered property IDs;
- unlocked laboratory equipment;
- unlocked experiment protocols;
- completed experiment rule IDs;
- normalized experiment history and observations;
- unlocked research/project IDs;
- unlocked blueprint IDs;
- manufactured items/modules;
- owned/equipped modules;
- mutation unlock/installation state;
- existing Library text/Arcane Pulse state;
- existing v0.2 credits, ammunition stock, settings and campaign data.

## 13.2 Temporary data

The current experiment bench selection and uncommitted preview are temporary UI state. Do not save them. If the player closes the Laboratory or the game, the next opening begins with empty input slots.

No sample is removed from persistent inventory until an experiment is successfully committed.

## 13.3 Save version migration

- Increment the save schema version.
- Migrate v0.2 saves forward by adding empty defaults for specimen knowledge, lab equipment, protocols, experiment history, discovered research IDs and blueprints.
- Preserve all existing specimen quantities and existing recipe/mutation/module/weapon unlock IDs.
- Do not reset the campaign or require a new save.
- If the v0.2 save already contains experiment history, migrate it without duplication.
- If a legacy unlock ID is being mapped to a new canonical ID, keep a compatibility alias and test old save loading.
- Add a backup copy before applying migration to a user save.

---

# 14. Test plan and acceptance criteria

## 14.1 Specimen catalogue

- [ ] Collecting a new sample creates a catalogue entry and increments secured quantity.
- [ ] Duplicate samples increment quantity rather than creating duplicate catalogue entries.
- [ ] Survey reveals only `known_after_survey` properties.
- [ ] Characterization reveals `known_after_characterization` properties and sets state to `CHARACTERIZED`.
- [ ] Analysis does not consume the sample or credits.
- [ ] Analysis does not advance a dungeon turn.
- [ ] Unknown properties remain hidden in player-facing inspection until discovered.
- [ ] World simulation still uses real properties even when unknown to the player.

## 14.2 Equipment and protocols

- [ ] Basic Analyzer and Standard Mixing Station are unlocked from the start.
- [ ] Surveying the relevant biological specimens unlocks Culture Incubator / Culture Incubation.
- [ ] Characterizing Drone Processor unlocks Electrical Induction Rig / Electrical Induction.
- [ ] Characterizing Hybrid Sample unlocks Hybrid Integration Bench / Hybrid Integration.
- [ ] Locked protocols cannot execute a discovery rule.
- [ ] Player can freely try an incompatible protocol; no sample is consumed if no rule matches.

## 14.3 Experiment rules

- [ ] Existing Bioelectric Interface Study still matches 2 Fungal Tissue + 1 Drone Processor.
- [ ] Existing Conductive Equipment Blueprint still matches 1 Drone Processor + 1 Hybrid Sample and preserves current project unlock IDs.
- [ ] Spore Filtration Study matches 1 Spore Sac + 1 Fungal Tissue with Culture Incubation.
- [ ] Dense Matrix Integration matches 1 Dense Tissue + 1 Hybrid Sample with Hybrid Integration.
- [ ] Core Resonance Study matches 1 Core Specimen + 1 Drone Processor with Electrical Induction after its prerequisite.
- [ ] Input order is irrelevant for all v0.3 rules.
- [ ] Incorrect quantities do not match.
- [ ] Incorrect protocol does not match a protocol-specific recipe.
- [ ] Unsupported combinations do not consume samples.
- [ ] Cancelled previews do not consume samples.
- [ ] Already-discovered outcomes do not consume samples.
- [ ] Successful first-time outcomes consume exactly the rule's declared inputs.
- [ ] A double click or repeated signal cannot commit the same recipe twice.
- [ ] Two matching rules cause startup validation failure rather than an arbitrary result.

## 14.4 Notebook

- [ ] Every successful discovery creates one permanent entry.
- [ ] Every unique unsupported combination/protocol key can create at most one `NO_STABLE_RESULT` entry.
- [ ] Repeating an existing test displays its prior result without duplicating the history.
- [ ] Observations are consistent and deterministic.
- [ ] Unknown recipes remain undisclosed in the Notebook.
- [ ] Notebook filters work by specimen, protocol and result state.

## 14.5 Crafting and installation

- [ ] Spore Suppressant blueprint appears after Recipe 03.
- [ ] Spore Suppressant crafting validates one Mechanical Salvage and 6 banked credits.
- [ ] Spore Suppressant removes the current Spored status and applies its temporary resistance effect using the generic status system.
- [ ] Dense Dermis blueprint appears after Recipe 04.
- [ ] Dense Dermis crafting validates 1 Fungal Tissue, 2 Mechanical Salvage and 20 banked credits.
- [ ] Dense Dermis damage modifiers apply through generic modifier data, not module ID branches.
- [ ] Core Resonator blueprint appears only after Recipe 05 prerequisites.
- [ ] Core Resonator crafting validates 3 Mechanical Salvage and 25 banked credits; the unique Core Specimen is consumed only by the optional research experiment.
- [ ] Craft transactions are atomic: no partial material/credit loss on failure.
- [ ] Blueprint discovery does not automatically grant the crafted item/module.
- [ ] Crafted modules persist and can be equipped at Headquarters.

## 14.6 Magic continuity

- [ ] Archive Tablet remains a Library item.
- [ ] Arcane Pulse continues to unlock through the boss → return → Library decipher sequence.
- [ ] Lab experiment slots reject Archive Tablet as an ordinary specimen input.
- [ ] Core Resonator is optional and cannot gate first access to Arcane Pulse.

## 14.7 Persistence

- [ ] Survey/Characterization knowledge survives death and save/load.
- [ ] Experiment discoveries survive death and save/load.
- [ ] Unlocked apparatus/protocols survive death and save/load.
- [ ] Secured specimen quantities remain governed by the existing v0.2 persistence rules.
- [ ] Uncommitted bench selections are discarded on close/reload.
- [ ] v0.2 saves migrate to the new schema without loss of inventory, recipes, modules, ammo or Arcane Pulse.
- [ ] Legacy IDs remain valid or have tested compatibility aliases.

## 14.8 End-to-end research loop

- [ ] Player completes an Annex expedition and secures biological, mechanical and hybrid samples.
- [ ] Player surveys and characterizes at least three sample types.
- [ ] Player unlocks at least one new lab protocol.
- [ ] Player discovers at least one valid recipe.
- [ ] Player tests an unsupported combination without losing samples.
- [ ] Player crafts at least one new research result.
- [ ] Player equips or packs the result for a subsequent expedition.
- [ ] Player can explain why the new item/ability/module is useful based on the Notebook description.

---

# 15. Implementation work packages

Implement in dependency order. Each package must have tests before the next package adds more content.

## WP0 — Baseline and compatibility audit

1. Inspect project tree and current Godot version.
2. Run v0.2 tests.
3. Inspect existing `ItemData`, `RecipeData`, `ContentRegistry`, `CampaignState`, `ResearchSystem`, `SaveManager`, Laboratory UI and Library code.
4. Record actual IDs for both existing recipes and their outputs.
5. Record current save schema and add a backup.
6. Create a v0.3 branch/checkpoint.

**Exit:** current v0.2 baseline can be launched and tested; canonical IDs are documented.

## WP1 — Specimen catalogue and player knowledge

1. Extend/create `SpecimenData`.
2. Add the v0.3 property vocabulary.
3. Add definitions for the existing Annex sample set.
4. Implement `ResearchKnowledge` or equivalent to store `COLLECTED`, `SURVEYED`, `CHARACTERIZED` and known property IDs.
5. Ensure real simulation tags are not removed by unknown-property masking.
6. Connect pickup events to secured catalogue quantity.
7. Add catalogue tests and validation.

**Exit:** all current Annex samples appear in the catalogue and analysis state persists.

## WP2 — Laboratory equipment and protocol unlocks

1. Add Basic Analyzer and Standard Mixing Station as starting equipment.
2. Add Culture Incubator, Electrical Induction Rig and Hybrid Integration Bench Resources.
3. Add Standard Assay, Culture Incubation, Electrical Induction and Hybrid Integration protocol Resources.
4. Implement unlock rules from Survey/Characterization.
5. Add equipment/protocol status UI.

**Exit:** protocols unlock from data-driven specimen knowledge without hard-coded sample ID branches in the UI.

## WP3 — Experiment resolver and atomic transactions

1. Define `ExperimentRuleData` and `ResearchObservationData`.
2. Implement normalized input/protocol key.
3. Implement exact ID, quantity and tag/family matchers.
4. Implement deterministic rule priority and ambiguity validation.
5. Implement outcome types.
6. Implement preview, confirmation and cancel flow.
7. Implement atomic input consumption + research unlock commit.
8. Implement deterministic unsupported-combination observation hints.
9. Add tests for input order, quantities, duplicate discovery, cancellation and failures.

**Exit:** the resolver works without recipe-ID branches and no unsupported experiment can consume a specimen.

## WP4 — Author exact v0.3 research content

1. Recreate/retain the two v0.2 recipes with canonical live IDs.
2. Add Spore Filtration Study.
3. Add Dense Matrix Integration.
4. Add optional Core Resonance Study.
5. Add their research results, blueprints, descriptions and unlock notifications.
6. Add ContentRegistry validation for all result references.

**Exit:** all five recipes load and pass deterministic tests.

## WP5 — Fabrication and equipment outputs

1. Add data-driven `CraftingRecipeData`.
2. Add Spore Suppressant item and status effect.
3. Add Dense Dermis module and generic damage modifiers.
4. Add optional Core Resonator head module and Arcane Pulse range modifier.
5. Connect existing Conductive Graft acceptance and existing Reinforced Armature/Conductive Equipment crafting without replacing current project IDs.
6. Add atomic crafting transaction and UI previews.

**Exit:** blueprint → materials/cost → craft → owned output → equip/pack works.

## WP6 — Laboratory UI and Research Notebook

1. Add Catalogue and Analysis panels.
2. Add Experiment Bench with two slots and protocol selection.
3. Add result preview/confirmation/cancel.
4. Add Fabrication panel.
5. Add Notebook sections and filters.
6. Add concise success, error and observation feedback.
7. Ensure no research action consumes dungeon turns.

**Exit:** a player can complete the entire research loop without opening debug menus or editing save data.

## WP7 — Save migration, regression and balancing

1. Add the v0.3 save schema version.
2. Migrate existing v0.2 saves.
3. Verify old campaign state and unlock IDs.
4. Run all v0.2 tests.
5. Run all v0.3 research tests.
6. Play an end-to-end expedition → research → crafting → next expedition loop.
7. Tune sample quantities only if the Annex drop tables cannot support the intended recipes.
8. Review UI clarity and notebook usefulness.

**Exit:** current players can continue their existing save and use the expanded Laboratory.

---

# 16. Playtest questions and telemetry

Use local debug logs/run summaries only; do not add external analytics or telemetry collection.

Track:

- specimens collected by type;
- specimen quantity secured;
- sample catalogue survey/characterization rates;
- protocols unlocked;
- experiment attempts by normalized input key;
- successful discovery count;
- unsupported experiment count;
- observations discovered;
- samples consumed by experiments;
- blueprints unlocked;
- crafted outputs;
- credits spent on manufacturing;
- modules equipped after new research;
- subsequent expedition use of newly crafted/installed results.

Playtest questions:

1. Does the player understand the difference between a specimen, a material, a blueprint and a finished item?
2. Does Survey provide useful knowledge without becoming a chore?
3. Does Characterization feel like a meaningful second step?
4. Does the player understand why a particular laboratory protocol is unlocked?
5. Is the two-slot experiment bench expressive enough for the current content?
6. Can a player try an unknown combination without fearing that rare samples will be destroyed?
7. Does the Notebook help players remember what they tried?
8. Are clues useful without spoiling every undiscovered recipe?
9. Is each new recipe materially different in the next expedition?
10. Does the Lab feel like a place of discovery rather than an expanded vendor screen?
11. Are the crafting costs reasonable given the actual Annex drop quantities?
12. Is the distinction between discovering a blueprint and owning the output clear?

Do not solve a boring research loop by adding dozens of recipes. First improve the clarity, feedback and usefulness of the existing five discoveries.

---

# 17. Definition of done

v0.3 is complete when:

1. All v0.2 research and persistence behaviour still works.
2. Every Annex sample/resource has a validated data definition and relevant property tags.
3. Player knowledge separately stores Survey and Characterization state.
4. The Laboratory has an interactive specimen catalogue, analysis screen, experiment bench, fabrication panel and notebook.
5. Basic Assay, Culture Incubation, Electrical Induction and Hybrid Integration protocols work and unlock through research.
6. Both existing v0.2 recipes remain intact and use their canonical current IDs.
7. Three additional research discoveries work with the declared input quantities and protocols.
8. Experiment matching is data-driven, deterministic, order-independent for v0.3 recipes and ambiguity-validated.
9. Unsupported, cancelled and already-known experiments never consume inputs.
10. Successful experiments consume only their declared quantities and atomically unlock results.
11. The Notebook records specimen knowledge, observations, tests and discoveries without revealing unknown outputs.
12. Blueprint discovery, crafting, ownership, equipping and packing are separate, persistent steps.
13. Archive Tablet and Arcane Pulse remain in the Library progression path.
14. Existing v0.2 saves migrate without losing progress.
15. The player can complete one full expedition, return to Headquarters, investigate samples, discover/craft something, and start a subsequent expedition with the new capability.

---

# 18. Final implementation guidance

**Do not build a generic simulation framework for hypothetical future content.** Build only the property, protocol and rule capabilities required by these five experiments and the current specimen set, but make them data-driven and reusable.

**Do not hide recipes behind player knowledge.** If a player knows a valid combination from an external source, the game should accept it once the required inputs and method are available. In-game analysis supplies hints and context, not arbitrary permission gates.

**Do not punish curiosity.** Unsupported experiments return their inputs. Only a confirmed, first-time valid discovery consumes the specified samples.

**Do not conflate discovery and crafting.** The scientist may discover how to manufacture something without having the materials or credits to make it yet.

**Do not make magic ordinary technology.** The Archive Tablet remains a Library discovery. The Laboratory may study the resulting resonance after the boss, but it does not replace the language/text progression.

**Do not replace the v0.2 expedition.** v0.3 should make the existing Mycelium Annex more rewarding to investigate, not expand the dungeon count or alter the basic turn-based combat model.

The intended outcome is simple: after an expedition, the player should look at their specimens and think, *“I wonder what these things do together.”* The Laboratory should give them a safe, readable and repeatable way to find out.
