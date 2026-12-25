# Game Design Document (GDD) — Progetto Soulslike 3D

> **Documento vivo** — aggiornato man mano che definiamo meccaniche, contenuti e architettura tecnica.

| Campo | Valore |
| :--- | :--- |
| **Versione** | `1.5` |
| **Ultimo aggiornamento** | `2026-12-23` |
| **Engine** | Godot `4.8` (`4.8.stable.official.6b1d9928d`) |
| **Genere** | Action RPG / Soulslike 3D |
| **Stato** | Prototipo Greybox Completo (Core Gameplay + Architettura Modulare) |

---

## 1. Visione e Atmosfera

- **Ispirazione principale:** *Dark Souls* (con mobilità e salto in stile *Elden Ring*).
- **Camera (confermata):** **3D isometrica / visuale dall'alto inclinata** (stile *Diablo* / *Path of Exile*), con **rotazione libera** (yaw/pitch) tramite **Stick DX** (o tasto centrale mouse) in esplorazione; **in Lock-On la camera si blocca dietro le spalle** verso il bersaglio agganciato così lo **Stick DX** (o rotellina mouse) cambia bersaglio in modo pulito, con switch Prospettiva 34° / Ortografica (`Back` / `F1`).
- **Stile grafico (rimandato):** logica e presentazione sono separate in modo da passare a *low-poly* o *PBR* in seguito senza riscrivere il gameplay.

---

## 2. Controlli (Controller Xbox primario + Tastiera/Mouse)

| Azione | Controller Xbox | Tastiera + Mouse |
| :--- | :--- | :--- |
| **Movimento / Mira** | Stick SX | `WASD` / Puntatore Mouse |
| **Ruota Camera / Cambia Target Lock** | Stick DX | Mouse Mid (drag) |
| **Lock-On** | `R3` (click Stick DX) | `V` |
| **Salto** | `A` | `Spazio` |
| **Roll (tap) / Scatto (hold)** | `B` | `Shift` |
| **Parata (hold) / Attacco Leggero Mano SX** | `LB` | `Q` |
| **Parry (deviazione attiva)** | `LT` | `F` |
| **Usa Oggetto Selezionato** | `X` | `R` |
| **Impugnatura 1M / 2M** | `Y` *(fuori da NPC/Falò)* | `T` |
| **Interagisci (NPC / Falò)** | `Y` *(vicino a NPC/Falò)* | `E` |
| **Attacco Leggero / Pesante** | `RB` / `RT` | `Click SX` / `Click DX` |
| **Quick-Slot Mano SX (Scudo / Libera)** | `D-Pad Sinistra` | `1` |
| **Quick-Slot Mano DX (Armi)** | `D-Pad Destra` | `2` |
| **Quick-Slot Consumabile** | `D-Pad Giù` | `3` |
| **Quick-Slot Magie *(riservato)*** | `D-Pad Su` | `4` |
| **Inventario & Armatura** | `Start` / `Menu` *(LB/RB schede, LT/RT sottoschede, X disequipaggia slot, B chiudi)* | `I` / `Tab` *( [ / ] sottoschede, R/Canc/Click DX disequipaggia, Esc chiudi)* |
| **Debug: Camera / Onda Dummy / Log / Stile** | `Back` / `L3` / — / — | `F1` / `F2` / `F3` / `F4` |

---

## 3. Architettura Modulare delle Cartelle

```text
scripts/
├── autoload/
│   ├── input_setup.gd          # Mappatura InputMap Controller + KBM
│   └── game_state.gd           # Anime, stats, level-up, inventario, armature, flag, respawn falò
├── camera/
│   └── isometric_camera_rig.gd # Camera isometrica + rotazione + bias Lock-On
├── combat/
│   ├── arrow_projectile.gd     # Freccia fisica con gravità per Arco
│   └── firebomb_projectile.gd  # Bomba Incendiaria ad arco + esplosione AoE
├── player/
│   ├── player_controller.gd    # Coordinatore snello: movimento, stati, roll, lock-on, input
│   └── components/
│       ├── player_vitals.gd    # HP, Stamina, rigenerazione, Guard Break, fiaschette, difesa armatura
│       ├── player_equipment.gd # Slot Mano DX/SX (incl. armi leggere off-hand), armature e mesh
│       ├── player_combat.gd    # Risoluzione moveset DX/SX, danni scalati, proiettili e pose arma
│       └── player_visuals.gd   # Visuals greybox isolati, pivot arme/scudo, reticle lock-on e guide mira
├── enemies/
│   ├── training_dummy.gd       # Manichino test onda/parry/riposte (lockable)
│   └── enemy_ai.gd             # Nemico melee IA modulare (aggro, telegraph, parry, riposte, respawn)
├── npc/
│   └── npc_controller.gd       # NPC riutilizzabile (dialoghi e/o mercante)
├── world/
│   ├── level_manager.gd        # SpawnPoint matching e banner ingresso area
│   ├── spawn_point.gd          # Segnaposto spawn riutilizzabile (spawn_tag)
│   ├── bonfire.gd              # Prefab Falò riutilizzabile (respawn locale + menu)
│   ├── interactable_gate.gd    # Cancello persistente legato a flag o trigger
│   ├── event_trigger.gd        # Trigger Area3D / piedistallo (flag, banner, lore, porte, portali)
│   └── soul_drop.gd            # Macchia di Anime lasciata alla morte
└── visuals/
    ├── visual_style_profile.gd # Contratto Resource per pacchetti stile visivo plug-and-play
    ├── visual_style_manager.gd # Autoload VisualStyle: applica stili su slot semantici/entita'/env (F4 hot-swap)
    ├── character_rig_base.gd   # Contratto astratto scheletro/animazioni (pronto per futuro Skeleton3D/.glb)
    └── procedural_humanoid_rig.gd # Rig low-poly articolato condiviso (Giocatore, Cavaliere Vuoto, NPC)
└── ui/
    ├── ui_theme.gd             # Palette e helper UI condivisi (pannelli, bottoni, label, barre)
    ├── game_hud.gd             # HUD stile Dark Souls scalata a 1080p
    ├── debug_overlay.gd        # Log/stato debug separato in alto a destra (F3 toggle)
    ├── npc_interaction_ui.gd   # Dialoghi & negozio mercanzia
    ├── inventory_ui.gd         # Equipaggiamento & Inventario a griglia (LB/RB, LT/RT, B disequipaggia)
    ├── item_icon_factory.gd    # Generazione icone procedurali 64×64 (incl. Spada Corta)
    └── bonfire_ui.gd           # Menu Falò: Riposa + Level-Up caratteristiche

resources/
├── weapons/                    # AttackData, WeaponData (Spada Lunga, Spadone, Arco)
├── armor/                      # ArmorPieceData (Set Ferro, Set Cenere, Elmo Cavaliere Errante)
├── enemies/presets/            # EnemyData .tres (hollow_knight.tres)
├── items/                      # ShopItemData .tres (flask_shard, vitality_stone, firebomb, knight_helm)
└── npc/presets/                # NPCData .tres (merchant_aldric, pilgrim_elena)
```

---

## 4. Feature Implementate (`v0.8`)

- **UI stile *Dark Souls*:**
  - Alto SX: solo barre **HP** e **Stamina**.
  - Basso SX: **Croce Quick-Slot** (`SX` Scudo/Libera, `DX` Arma, `Giù` Consumabile `[X]`/`[R]`, `Su` riservato magie).
  - Basso DX: contatore **Anime** con delta animato.
  - Alto DX: pannello **Debug / Log** isolato (disattivabile con `F3`).
- **Armi Multiple & Arco:** **Spada Lunga** (`Spada Dritta`), **Spadone d'Acciaio** (`Spadone`, scaling `STR`, colpi ampi/pesanti) e **Arco del Cacciatore** (`Arco`, scaling `DEX`, frecce fisiche a traiettoria tesa, arco centrato, piano mira ad altezza torace e guida visiva in mira libera). Scudi: **Scudo del Cavaliere** (`100%` parata) e **Broccolo Leggero** (`85%`, leggero da Parry).
- **Consumabili lanciabili/usabili:** **Fiaschetta Curativa** (`+40 HP`), **Bomba Incendiaria** (`FirebombProjectile`, AoE `55` dmg) e **Muschio del Vigore** (ripristina `100%` Stamina).
- **Menu Equipaggiamento & Inventario a Griglia (`Start` / `I` / `Tab`, schede `LB`/`RB`):**
  - **Scheda `EQUIPAGGIAMENTO`:** 2 slot **Mano Destra**, 2 slot **Mano Sinistra/Scudi**, 4 slot **Armatura** (`Testa / Busto / Spallacci / Gambali`) e **5 slot Richiamo Rapido** (ciclati con `D-Pad Giù` e usati con `X`/`R`).
  - **Scheda `INVENTARIO`:** griglia ad icone procedurali divisa in **Armi & Scudi**, **Armature** e **Oggetti**, con bollino dorato sugli oggetti equipaggiati, scheda dettagli laterale live (nome, immagine, stats, descrizione) e comandi **Equipaggia / Rimuovi / Esamina**.
- **Equip Load sul Roll (legato a Tempra):** il carico massimo è `48.0 + (END - 10) × 3.0`:
  - **Fast Roll (≤ 30%):** durata `0.38 s`, velocità `11.4`, i-frames `0.02–0.32 s`, stamina `15`.
  - **Medium Roll (30–70%):** durata `0.46 s`, velocità `9.8`, i-frames `0.04–0.33 s`, stamina `18`.
  - **Fat Roll (70–100%):** durata `0.64 s`, velocità `6.8`, i-frames `0.07–0.28 s`, stamina `24`.
  - **Sovraccarico (> 100%):** roll e scatto disabilitati, camminata al `55%`.
- **Inventario & Armatura Modulare (`Start` / `I` / `Tab`):** equipaggia **Testa / Busto / Spallacci / Gambali** (Set Ferro, Set Cenere e *Elmo del Cavaliere Errante* acquistabile da Aldric) con cambio mesh/colori live sul personaggio, calcolo difesa e peso totale.
- **Lock-On (`R3` / `V`):** reticolo 3D sul bersaglio, cambio target con Stick DX, tracking automatico per movimento/parata/attacchi/arco/bombe.
- **Nemico IA Modulare (`Cavaliere Vuoto`):** stati `IDLE → CHASE → TELEGRAPH → ATTACK → RECOVERY → STAGGERED → DEAD`, parabile con scudo, **parryabile (`LT`)** per Riposte `2.5×`, rilascia **`+90` Anime** e respawna riposando al falò.
- **Recupero Anime alla Morte (Macchia di Anime):** quando muori lasci tutte le tue Anime in un pilastro luminoso (`scenes/world/soul_drop.tscn`) sul punto esatto della morte, compare il banner **`SEI MORTO`**, respawni al **Falò** e i nemici vengono ripristinati. Tornando sul posto e premendo **`Y`** / **`E`** recuperi tutte le Anime (`ANIME RECUPERATE`); se muori di nuovo prima di recuperarle, vanno **perdute per sempre** come in *Dark Souls*.
- **Falò & Level-Up (`Y` / `E` vicino al falò):** menu con **Riposa** (ricarica HP/Stamina/Fiaschette + respawn nemici) e **Aumenta Livello** (`VIG`, `END`, `STR`, `DEX` con anteprima live e costo Anime progressivo `100 + (lv - 1) * 50`).
- **Motore NPC Data-Driven:** dialoghi e mercanzia completamente configurabili via `.tres` (`Aldric il Mercante`, `Elena la Pellegrina`).

---

- **Guida rapida Editor Mappe / NPC / Trigger:** vedi [MAP_EDITOR_GUIDE.md](file:///c:/Users/trava/progetti/godot_isometric/docs/MAP_EDITOR_GUIDE.md).
- **World-Building Modulare:** `scenes/world/core_systems.tscn` (sistemi completi), `resources/world/dungeon_meshlib.tres` (7 tile `2×2m` per `GridMap`), `scenes/world/level_template.tscn`, prefab (`bonfire.tscn`, `spawn_point.tscn`, `gate.tscn`, `event_trigger.tscn`) e seconda mappa giocabile `scenes/world/ruined_courtyard.tscn`.

## 5. Prossimi Passi Consigliati
- [ ] **Scegliere lo stile artistico** (*low-poly* vs *PBR*) e sostituire le mesh placeholder con modelli `.glb` / animazioni Mixamo.
- [x] **Equip Load sul Roll** (`Fast / Medium / Fat / Sovraccarico`) scalato con Tempra e visibile in Inventario, Falò e Debug Overlay.
- [ ] **Rifinire bilanciamento Level-Up** e curve di scaling delle armi.
- [x] **Morte & macchia di anime (recupero Anime)** con respawn al Falò e perdita definitiva alla seconda morte.
- [ ] **Checkpoint multipli** e teletrasporto tra falò.
- [ ] **Slot `D-Pad Su` (Magie / Miracoli / Piromanzie)** e nuovi tipi di nemici/boss arena.

---

## 6. Storico Revisioni

| Versione | Data | Modifiche |
| :--- | :--- | :--- |
| `0.1`–`0.3` | `2026-12-22` | Concept, camera isometrica, `project.godot`, prototipo greybox (movimento, scatto, salto, roll con i-frames, Spada Lunga, manichino). |
| `0.4` | `2026-12-22` | Fix `PlatformBridge`, rotazione libera camera (Stick DX), attacchi leggeri/pesanti separati (scatto/roll/salto), parata direzionale e Fiaschetta. |
| `0.5` | `2026-12-22` | Parry (`LT`/`F`) con stagger/riposte `2.5×`, impugnatura 1M/2M (`Y`/`T`, scudo sulla schiena, `+35%` danno). |
| `0.6` | `2026-12-22` | Sistema Stamina stile *Dark Souls* (attacchi, scatto, roll, parata su impatto, regen rallentata in guardia, Guard Break). |
| `0.7` | `2026-12-22` | Economia Anime (`GameState`) e motore NPC modulare data-driven (`Aldric il Mercante`, `Elena la Pellegrina`). |
| `0.8` | `2026-12-23` | Refactoring modulare (`PlayerVitals`, `PlayerEquipment`, `PlayerCombat`), nuova HUD stile *Dark Souls* + Debug Overlay separato (`F3`), Quick-Slot D-Pad, Spadone + Arco con frecce fisiche, Bomba Incendiaria lanciabile, Inventario/Armature modulari, Lock-On (`R3`/`V`), nemico IA (`Cavaliere Vuoto`) con respawn e menu Falò con Level-Up (`VIG`/`END`/`STR`/`DEX`). |
| `0.9` | `2026-12-23` | Implementato recupero Anime alla morte (`SoulDrop` con pilastro luminoso, respawn al Falò e respawn nemici, perdita definitiva su seconda morte) e banner **`SEI MORTO` / `ANIME RECUPERATE`** nella HUD. |
| `1.0` | `2026-12-23` | Implementato **Equip Load sul Roll** (`Fast / Medium / Fat / Sovraccarico`) legato a peso equipaggiato e Tempra (`+3.0` carico max per livello), visibile in Inventario, anteprima Level-Up al Falò e Debug Overlay. |
| `1.1` | `2026-12-23` | Rifinita precisione tiro libero Arco (traiettoria tesa, arco centrato, guida visiva, raycast altezza torace), rotazione camera libera anche con Lock-On attivo e nuovo menu a 2 schede **Equipaggiamento & Inventario a Griglia** (icone procedurali, bollino equipaggiato, scheda dettagli, 2 slot DX, 2 slot SX, 4 Armatura, 5 Richiamo Rapido + *Broccolo Leggero* e *Muschio del Vigore*). |
| `1.2` | `2026-12-23` | Risoluzione aggiornata a **1920×1080** con tutte le UI riproporzionate; **sottoschede `LT`/`RT`** in `INVENTARIO` e **disequipaggiamento istantaneo con `B`** (o Click DX / Canc) in `EQUIPAGGIAMENTO`; **Dual-Wield / armi leggere nella Mano Sinistra** (aggiunta **Spada Corta**, regole `can_equip_right`/`can_equip_left` che bloccano Spadone/Arco in SX, `LB` attacco leggero SX e `LT` parry con lama off-hand); refactoring modulare con nuovi componenti `PlayerVisuals` e `UITheme`. |
| `1.3` | `2026-12-23` | **`X`** sposta il disequipaggiamento istantaneo (`B` chiude/annulla picker); **`short_name`** distinti nelle griglie (`Spada Lunga`, `Spada Corta`, `Scudo Cav.`, ecc.); **`max_equip_load`** base bilanciato a `48.0` (**Medium Roll** col loadout iniziale `61%`); kit modulare completo per mappe, trigger e quest (`LevelManager`, `CoreSystems`, `SpawnPoint`, `Bonfire`, `InteractableGate`, `EventTrigger`, `DialogueStage`, `dungeon_meshlib.tres`, `level_template.tscn`, seconda mappa `ruined_courtyard.tscn` collegata con cancello, leva e monolite lore) + [MAP_EDITOR_GUIDE.md](file:///c:/Users/trava/progetti/godot_isometric/docs/MAP_EDITOR_GUIDE.md). |
| `1.4` | `2026-12-23` | **Sistema Stili Visivi Disaccoppiato (`VisualStyle`):** separato lo scheletro di gioco (10 slot materiali semantici in `resources/materials/slots/` e hook entita') dai pacchetti stile isolati in `styles/`; creato primo stile **`Neo-PSX Dark Fantasy`** (`styles/psx_dark_fantasy/`: 11 texture pixel-art seamless `128×128`/`64×64`, shader Triplanar anti-tiling con micro-bump e grime alla base, Rim-Light leggibilità e post-process Bayer Dither su `CanvasLayer 1` sotto la HUD 1080p) con cambio stile live a caldo tramite **`F4`** (`Neo-PSX Dark Fantasy` ↔ `Prototipo Greybox`). |
| `1.5` | `2026-12-23` | **Rig Articolato Modulare (`CharacterRigBase` + `ProceduralHumanoidRig`):** sostituiti i placeholder rigidi su **Giocatore**, **Cavaliere Vuoto** e **NPC** (`Aldric`, `Elena`) con scheletro low-poly articolato (bacino, spina dorsale, collo/testa, spalle, gomiti, socket mani/schiena, anche e ginocchia — incluse gambe sotto la veste NPC), moveset distinti (`slash`, `sweep`, `thrust`, `slam`, `bow` con corda elastica e freccia incoccata, senza linea guida), parata scudo frontale verticale, parata spada 2M di traverso, parry stile *Dark Souls* (basso-interno → alto-esterno), morte animata, posa + VFX smeraldo recupero Anime e **camera Lock-On alle spalle con cambio bersaglio Stick DX / rotellina**. |
