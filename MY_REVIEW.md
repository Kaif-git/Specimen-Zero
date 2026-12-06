# My Take on Specimen Zero

What it is

Turn-based science-fantasy dungeon roguelite in Godot 4.7, 16x16 grid. Scientist explores Mycelium Annex, secures specimens, returns to HQ to research / mutate / craft / decipher. Pitch in Specimen_Zero_Prototype_Implementation_Spec_v0.1 (1).md:46 is clear: observation and preparation over being a chosen hero.

What works
Core loop is tight and readable: 1 valid action = 1 world turn, bump-to-attack, separate ranged/ability targeting. TurnManager as sole turn authority is the right architecture.
Systemic world, not scripted props: property tags (conductive, glass, pushable), transparency vs collision split, pushable crate, charged floor + control panel, Charged -> Arcane Pulse combo. Those 5 emergent tests are actually testable design, not fluff.
Death penalty is well-judged: lose unbanked credits, keep secured samples / knowledge. Encourages investigating unknown things instead of save-scumming.
Boss design is fair: Rooted Custodian telegraphs Slam / Sweep / Spore Discharge, fixed marks, 1-turn recovery. No retargeting is correct for turn-based.
Art direction is grounded: catacombs tilemap guide with 4-layer stack, verified atlas coords, CATACOMBS_TILEMAP_GUIDE.md avoids black-hole tiles. That is production thinking, not placeholder art.
What worries me
Spec vs code drift. v0.1 spec says 8 fixed rooms, 3 regular enemies + boss, no firearms. v0.7 audit says 14 rooms, 23 enemies, service pistol / shotgun / medkits / abilities. v0.8 audit then rips firearms, abilities, gym, module build out again (v0.8_baseline_audit.md:4). That is 2 major pivots. The game is redesigning its combat identity mid-prototype.
Scope creep in docs. Implementation Plans v0.3-v0.6 + GDD + spec + audits + tilemap guide is a lot of paper for a prototype that should prove: HQ -> dungeon -> boss -> research -> second run feels different. The v0.7 audit itself lists 12 gaps (input hijack, targeting exit, no presentation layer, no remains system, menu-only HQ, no onboarding). Those are real, but fixing all of them before proving fun is risky.
HQ is still menu-only in v0.7 (v0.7_baseline_audit.md:89). For a game whose fantasy is walk around your lab, that hurts. Walkable HQ should come before more systems.
Encounter balance was broken then patched: 1-2 enemy packs, aggressive down-swapping to 1-enemy rooms (v0.7_baseline_audit.md:70). v0.8 claims generation fixes, but no new playtest numbers in the audits I read.
Verdict

Strong concept, stronger systems thinking than most solo roguelites. The danger is not the idea, it is churn: if you keep rewriting combat (firearms -> melee arts -> weapon families) you never get to balance the one loop that matters: lure Drone onto charged floor, push crate for cover, Charged + Pulse combo, survive boss telegraphs.

Recommendation: lock v0.8 combat (no firearms, weapon-family arts), ship the 8-room Annex + HQ walkable + onboarding, and playtest 20 runs before adding remains/capture, synthesis, or new dungeons.