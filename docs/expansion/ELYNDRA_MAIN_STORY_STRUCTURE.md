# ELYNDRA — Main Storyline Structure (`ELYNDRA_MAIN_STORY_STRUCTURE.md`)

**Title:** *ELYNDRA — Echoes of the Forgotten Realm*  
**Developer:** Ralph Emerson Almarez

---

## Central Narrative
Long before Sunfall Hamlet was built beside Whispering Brook, the **Ancient Wardens** sealed the realm's Aether conduits inside subterranean sanctums to contain a spreading corruption rising from the eastern Ashen border. As the Forgotten Shrine grows dormant, scouts vanish along the trails and the **Infernal Demon Lord** stirs beyond the eastern ridge. The protagonist (**Kaelen** or **Lyra**) awakens dormant Ancient Powers to restore the seals, uncover the fate of the Wardens, and decide the future of the realm.

---

## Chapter Structure
### Chapter I — *Awakening of the Verdant Seal* (`main_ch1_verdant_seal`)
- **Region:** The Verdant Wilds → The Forgotten Kingdom
- **Objectives:**
  1. Speak with **Elder Rowan** in Sunfall Hamlet (`talk_npc`: `elder_rowan`).
  2. Awaken the **Forgotten Shrine Seal** on the northern terrace (`activate_mechanism`: `shrine_seal`).
  3. Return to **Elder Rowan** to unlock the path to the subterranean sanctum (`talk_npc`: `elder_rowan`).
- **Reward:** `+80 EXP`, unlocks **Chapter II (`main_ch2_hollowlight`)**, sets world flag `chapter1_complete`.

### Chapter II — *Echoes of the Hollowlight* (`main_ch2_hollowlight`)
- **Region:** The Forgotten Kingdom → **The Hollowlight Sanctum**
- **Objectives:**
  1. Enter **The Hollowlight Sanctum** (`discover_landmark`: `hollowlight_sanctum`).
  2. Overcome the Resonance Array, Seal Alignment, and Stone Sentinel Guardian to claim the **Heart of Hollowlight** (`complete_dungeon`: `hollowlight_sanctum`).
- **Reward:** `+140 EXP`, *Hollowlight Sovereign Crest*, sets world flag `hollowlight_restored`.

### Interconnected Side, Shrine, Escort & Hidden Arcs
- **Branching Side Quest (`side_branch_sunleaf`)**: *The Sunleaf Verdict* — Recover the **Sunleaf Sigil** from Mossy Hollow, then choose whether to bless Sunfall Hamlet (`return_to_hamlet`) or empower the Ancient Sanctum (`keep_for_sanctum`), producing distinct persistent world consequences and distinct relic rewards.
- **Hunting Side Quest (`side_watchpost_hunt`)**: *Sentinel of the Sunken Watchpost* — Defeat the eastern Forest Scout to secure the trade trail.
- **Shrine Trial (`shrine_sunbeam_trial`)**: *Trial of the Sunbeam Mirror* — Solve the geometric Sunbeam Mirror Sanctum.
- **Hidden Discovery Quest (`hidden_grotto_oath`)**: *Echoes of the Whispering Grotto* — Discovered organically only upon finding Whispering Grotto or reading the Brook Wardens' Oath.
- **Escort Side Quest (`side_escort_rowan`)**: *Safe Passage to the Shrine Trail* — Escort **Scout Mara** from Sunfall Hamlet to the northern trailhead.
