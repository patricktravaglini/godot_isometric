# Guida Pratica: Creare Mappe, NPC e Trigger nell'Editor Godot

Questa guida spiega come costruire nuove aree, posizionare NPC con dialoghi condizionali e configurare trigger/cancelli/portali **senza scrivere codice**, direttamente dall'Inspector di Godot.

---

## 1. Creare una nuova mappa in 1 minuto

1. Nel pannello **FileSystem**, duplica:
   - `res://scenes/world/level_template.tscn` → es. `res://scenes/world/crypt_hall.tscn`.
2. Apri la nuova scena. Troverai già pronti:
   - **`CoreSystems`** (`scenes/world/core_systems.tscn`): include luce, ambiente, `Player`, `IsometricCameraRig`, `GameHUD`, `DebugHUD`, `InventoryUI`, `BonfireUI` e `NPCInteractionUI`.
     - Seleziona `CoreSystems` e imposta nell'Inspector **`area_name`** e **`area_subtitle`** per il banner d'ingresso stile *Dark Souls*.
   - **`GridMap`**: già collegato a `res://resources/world/dungeon_meshlib.tres` (`cell_size = 2×1×2`).
     - Selezionalo per dipingere rapidamente con i 7 blocchi modulari (`FloorStone`, `FloorCobble`, `WallStone`, `WallLow`, `PillarStone`, `StairsBlock`, `ArchLintel`).
     - Puoi anche aggiungere normali `CSGBox3D` con `use_collision = true` per pavimenti ampi o rampe veloci.
   - **`SpawnPointDefault`**: segnaposto dove apparirà il giocatore (`spawn_tag = "default"`).
   - **`Bonfire`**: falò funzionante (ricarica HP/Stamina/Fiaschette, respawn nemici e punto di salvataggio/respawn).

---

## 2. Collegare due mappe (Portali + SpawnPoint)

1. Nella **mappa di destinazione** (es. `crypt_hall.tscn`), aggiungi un'istanza di `scenes/world/prefabs/spawn_point.tscn`:
   - Imposta `spawn_tag = "from_courtyard"`.
2. Nella **mappa di partenza**, aggiungi un'istanza di `scenes/world/prefabs/event_trigger.tscn` sulla soglia del passaggio:
   - `one_shot = false`
   - `trigger_size = Vector3(4, 3, 2)` (grande abbastanza per coprire la porta)
   - `change_scene_path = "res://scenes/world/crypt_hall.tscn"`
   - `target_spawn_tag = "from_courtyard"`
3. Fai lo stesso nella direzione opposta per tornare indietro!

*(Esempio già funzionante nel progetto: il passaggio Nord di `test_arena.tscn` porta a `ruined_courtyard.tscn` e viceversa.)*

---

## 3. Posizionare Cancelli e Leve (`InteractableGate` + `EventTrigger`)

1. Istanzia `scenes/world/prefabs/gate.tscn`:
   - Imposta `gate_id` univoco (es. `"crypt_main_gate"`): lo stato aperto resta salvato in `GameState.flags`.
   - Imposta `display_name` (es. `"Cancello della Cripta"`).
   - Imposta `required_flag` (es. `"crypt_lever_pulled"`): se il giocatore prova ad aprirlo prima, vede `locked_message`.
     - Usa `"__TRIGGER_ONLY__"` se il cancello si deve aprire solo tramite leva/trigger.
2. Istanzia `scenes/world/prefabs/event_trigger.tscn` dove vuoi mettere la leva/piedistallo:
   - `trigger_id = "crypt_lever"`
   - `one_shot = true`
   - `require_interact = true`
   - `show_pedestal = true`
   - `interact_prompt = "Aziona la Leva"`
   - `set_flag = "crypt_lever_pulled"`
   - `open_gate_path` → trascina il nodo `Gate` nell'Inspector
   - `banner_title = "CANCELLO APERTO"`, `banner_subtitle = "..."`

---

## 4. Creare un Trigger narrativo / Monolite / Imboscata

Con `scenes/world/prefabs/event_trigger.tscn` puoi fare:
- **Banner di zona o avviso:** lascia `require_interact = false`, imposta `banner_title` / `banner_subtitle`.
- **Monolite / Lapide Lore (con ricompensa):** imposta `require_interact = true`, `show_pedestal = true`, riempi `dialogue_speaker`, `dialogue_role`, `dialogue_lines`, e opzionalmente `grant_souls` / `grant_item_id`.
- **Attivare oggetti/nemici:** usa `activate_node_paths` (chiama `activate()` se presente, `open_gate()` sui cancelli, oppure rende visibile un `Node3D`).
- **Condizioni:** `required_flag` e `forbidden_flag` permettono trigger sequenziali legati alla storia o ai dialoghi NPC.

---

## 5. Creare un nuovo NPC con Dialoghi Condizionali (Quest)

1. Duplica un preset in `resources/npc/presets/` (es. `pilgrim_elena.tres` → `knight_sieg.tres`).
2. Nell'Inspector modifica:
   - **Identità:** `npc_id` (univoco!), `display_name`, `role_title`.
   - **Aspetto:** `robe_color`, `accent_color`.
   - **Dialoghi Semplici:** `greeting_lines` (prima volta), `repeat_lines` (dopo).
   - **Mercante (opzionale):** attiva `is_merchant = true` e aggiungi `ShopItemData` `.tres` in `shop_items`.
3. **Per dialoghi che cambiano con i flag / quest:**
   - Nella sezione **Dialoghi Condizionali / Quest**, aggiungi una o più risorse **`DialogueStage`** (`resources/npc/dialogue_stage.gd`) in `dialogue_stages`:
     - `required_flag`: il dialogo scatta solo se il giocatore ha questo flag (es. `"read_courtyard_monolith"`).
     - `forbidden_flag`: evita che il dialogo si ripeta (es. `"sieg_reward_given"`).
     - `lines`: battute in italiano.
     - `set_flag_after`: imposta automaticamente un flag a fine dialogo.
     - `reward_souls` / `reward_item_id` / `reward_item_count`: consegna anime o oggetti con banner automatico!
4. Istanzia `scenes/npc/npc.tscn` nella mappa e assegna il tuo `.tres` alla proprietà **`npc_data`**.

> [!TIP]
> I `DialogueStage` vengono controllati **dall'alto verso il basso**: il primo che soddisfa `required_flag` e `forbidden_flag` vince. Se nessuno corrisponde, l'NPC usa automaticamente `greeting_lines` / `repeat_lines`.
