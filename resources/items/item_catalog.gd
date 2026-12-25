class_name ItemCatalog
extends RefCounted

const ArmorPieceDataScript = preload("res://resources/armor/armor_piece_data.gd")


static func get_all() -> Dictionary:
	var items: Dictionary = {
		# --- Armi & Scudi ---
		"longsword": {
			"id": "longsword",
			"name": "Spada Lunga",
			"short_name": "Spada Lunga",
			"tab": "weapons",
			"equip_type": "weapon",
			"can_equip_right": true,
			"can_equip_left": true,
			"icon_kind": "sword",
			"primary_color": Color(0.76, 0.80, 0.86),
			"accent_color": Color(0.68, 0.22, 0.18),
			"stats": "Danno: 20–48  |  Scaling: Qualità (STR/DEX)\nMano DX / SX  |  Stamina: 15–32  |  Peso: 4.0",
			"description": "Spada dritta ben bilanciata. Utilizzabile a una mano, due mani o in doppia impugnatura.",
			"weight": 4.0,
			"defense": 0.0,
			"damage": 20.0,
		},
		"short_sword": {
			"id": "short_sword",
			"name": "Spada Corta",
			"short_name": "Spada Corta",
			"tab": "weapons",
			"equip_type": "weapon",
			"can_equip_right": true,
			"can_equip_left": true,
			"icon_kind": "shortsword",
			"primary_color": Color(0.82, 0.85, 0.90),
			"accent_color": Color(0.28, 0.50, 0.68),
			"stats": "Danno: 17–38  |  Scaling: Destrezza (DEX)\nMano DX / SX  |  Stamina: 12–24  |  Peso: 2.8",
			"description": "Lama agile e leggera, perfetta nella mano sinistra per combo rapide (LB) e parry (LT).",
			"weight": 2.8,
			"defense": 0.0,
			"damage": 17.0,
		},
		"greatsword": {
			"id": "greatsword",
			"name": "Spadone d'Acciaio",
			"short_name": "Spadone",
			"tab": "weapons",
			"equip_type": "rh_weapon",
			"can_equip_right": true,
			"can_equip_left": false,
			"icon_kind": "greatsword",
			"primary_color": Color(0.56, 0.58, 0.64),
			"accent_color": Color(0.82, 0.62, 0.24),
			"stats": "Danno: 38–74  |  Scaling: Forza (STR)\nSolo Mano DX  |  Stamina: 24–44  |  Peso: 9.5",
			"description": "Lama pesante e imponente capace di spazzate ampie e colpi devastanti. Troppo pesante per la mano SX.",
			"weight": 9.5,
			"defense": 0.0,
			"damage": 38.0,
		},
		"bow": {
			"id": "bow",
			"name": "Arco del Cacciatore",
			"short_name": "Arco",
			"tab": "weapons",
			"equip_type": "rh_weapon",
			"can_equip_right": true,
			"can_equip_left": false,
			"icon_kind": "bow",
			"primary_color": Color(0.58, 0.40, 0.22),
			"accent_color": Color(0.88, 0.82, 0.64),
			"stats": "Danno: 24–46  |  Scaling: Destrezza (DEX)\nSolo Mano DX  |  Stamina: 14–28  |  Peso: 3.0",
			"description": "Arco ricurvo a tiro rapido e teso. Scocca frecce precise anche senza Lock-On.",
			"weight": 3.0,
			"defense": 0.0,
			"damage": 24.0,
		},
		"knight_shield": {
			"id": "knight_shield",
			"name": "Scudo del Cavaliere",
			"short_name": "Scudo Cav.",
			"tab": "weapons",
			"equip_type": "lh_shield",
			"can_equip_right": false,
			"can_equip_left": true,
			"icon_kind": "shield",
			"primary_color": Color(0.32, 0.42, 0.56),
			"accent_color": Color(0.76, 0.58, 0.26),
			"stats": "Parata Fisica: 100%  |  Stabilità: Alta\nSolo Mano SX  |  Parry (LT)  |  Peso: 3.5",
			"description": "Scudo medio in acciaio temprato, assorbe completamente i colpi frontali.",
			"weight": 3.5,
			"defense": 4.0,
			"damage": 0.0,
		},
		"buckler_shield": {
			"id": "buckler_shield",
			"name": "Broccolo Leggero",
			"short_name": "Broccolo",
			"tab": "weapons",
			"equip_type": "lh_shield",
			"can_equip_right": false,
			"can_equip_left": true,
			"icon_kind": "buckler",
			"primary_color": Color(0.54, 0.46, 0.34),
			"accent_color": Color(0.88, 0.72, 0.36),
			"stats": "Parata Fisica: 85%  |  Stabilità: Media\nSolo Mano SX  |  Parry (LT)  |  Peso: 1.8",
			"description": "Piccolo scudo agile da duellante, ideale per mantenere un peso contenuto.",
			"weight": 1.8,
			"defense": 2.0,
			"damage": 0.0,
		},
		# --- Oggetti & Consumabili ---
		"flask": {
			"id": "flask",
			"name": "Fiaschetta Curativa",
			"short_name": "Fiaschetta",
			"tab": "items",
			"equip_type": "consumable",
			"icon_kind": "flask",
			"primary_color": Color(0.95, 0.68, 0.16),
			"accent_color": Color(1.0, 0.90, 0.45),
			"stats": "Effetto: +40 HP  |  Ricarica: al Falò\nSlot: Richiamo Rapido (D-Pad Giù)",
			"description": "Ampolla dorata che racchiude il tepore del falò. Cura le ferite in battaglia.",
			"weight": 0.0,
			"defense": 0.0,
			"damage": 0.0,
		},
		"firebomb": {
			"id": "firebomb",
			"name": "Bomba Incendiaria",
			"short_name": "Bomba",
			"tab": "items",
			"equip_type": "consumable",
			"icon_kind": "firebomb",
			"primary_color": Color(0.28, 0.24, 0.24),
			"accent_color": Color(1.0, 0.46, 0.12),
			"stats": "Danno Fuoco: 55 AoE  |  Raggio: 3.2 m\nSlot: Richiamo Rapido (D-Pad Giù)",
			"description": "Fiala riempita di cenere ardente che esplode all'impatto.",
			"weight": 0.0,
			"defense": 0.0,
			"damage": 55.0,
		},
		"green_blossom": {
			"id": "green_blossom",
			"name": "Muschio del Vigore",
			"short_name": "Muschio",
			"tab": "items",
			"equip_type": "consumable",
			"icon_kind": "herb",
			"primary_color": Color(0.24, 0.68, 0.34),
			"accent_color": Color(0.62, 0.95, 0.56),
			"stats": "Effetto: Ripristina 100% Stamina\nSlot: Richiamo Rapido (D-Pad Giù)",
			"description": "Erba amara dalle proprietà rinvigorenti. Scaccia subito la fatica.",
			"weight": 0.0,
			"defense": 0.0,
			"damage": 0.0,
		},
		"flask_shard": {
			"id": "flask_shard",
			"name": "Frammento di Fiaschetta",
			"short_name": "Frammento",
			"tab": "items",
			"equip_type": "material",
			"icon_kind": "gem",
			"primary_color": Color(0.95, 0.78, 0.32),
			"accent_color": Color(1.0, 0.95, 0.72),
			"stats": "Potenziamento: +1 Carica Max Fiaschetta\nStato: Già assorbito all'acquisto",
			"description": "Scheggia di vetro intrisa di brace. Aumenta le cariche della Fiaschetta.",
			"weight": 0.0,
			"defense": 0.0,
			"damage": 0.0,
		},
		"vitality_stone": {
			"id": "vitality_stone",
			"name": "Pietra della Vitalità",
			"short_name": "Pietra Vit.",
			"tab": "items",
			"equip_type": "material",
			"icon_kind": "gem",
			"primary_color": Color(0.78, 0.22, 0.24),
			"accent_color": Color(1.0, 0.55, 0.52),
			"stats": "Potenziamento: +20 HP Max permanenti\nStato: Già assorbito all'acquisto",
			"description": "Pietra cremisi che pulsa di forza vitale.",
			"weight": 0.0,
			"defense": 0.0,
			"damage": 0.0,
		},
	}

	var armor_catalog: Dictionary = ArmorPieceDataScript.get_catalog()
	var slot_desc: Dictionary = {
		"head": "Protezione per il capo.",
		"chest": "Corazza principale per il busto.",
		"shoulders": "Spallacci e mantello da guerra.",
		"legs": "Gambali e schinieri rinforzati.",
	}
	var slot_icon: Dictionary = {
		"head": "helm",
		"chest": "chest",
		"shoulders": "shoulders",
		"legs": "legs",
	}
	var armor_short_names: Dictionary = {
		"starter_helm": "Elmo Ferro",
		"starter_chest": "Corazza F.",
		"starter_shoulders": "Spalle F.",
		"starter_legs": "Gambali F.",
		"ashen_helm": "Cappuccio",
		"ashen_chest": "Mantello C.",
		"ashen_shoulders": "Spalle C.",
		"ashen_legs": "Stivali C.",
		"knight_helm": "Elmo Cav.",
	}
	for aid: String in armor_catalog.keys():
		var info: Dictionary = armor_catalog[aid]
		var sl: String = str(info["slot"])
		var def_v: float = float(info["defense"])
		var w_v: float = float(info["weight"])
		var full_name: String = str(info["display_name"])
		items[aid] = {
			"id": aid,
			"name": full_name,
			"short_name": str(armor_short_names.get(aid, full_name.split(" ")[0])),
			"tab": "armor",
			"equip_type": sl,
			"icon_kind": str(slot_icon.get(sl, "chest")),
			"primary_color": info["primary_color"] as Color,
			"accent_color": info["accent_color"] as Color,
			"stats": "Slot: %s  |  Difesa: %.0f  |  Peso: %.1f" % [_slot_label(sl), def_v, w_v],
			"description": str(slot_desc.get(sl, "Pezzo di armatura.")),
			"weight": w_v,
			"defense": def_v,
			"damage": 0.0,
		}

	return items


static func get_item(item_id: String) -> Dictionary:
	var all: Dictionary = get_all()
	if all.has(item_id):
		return all[item_id]
	return {}


static func can_equip_in_slot(item_id: String, slot_kind: String) -> bool:
	var info: Dictionary = get_item(item_id)
	if info.is_empty():
		return false
	match slot_kind:
		"rh":
			return bool(info.get("can_equip_right", false))
		"lh":
			return bool(info.get("can_equip_left", false))
		"quick":
			return str(info.get("equip_type", "")) == "consumable"
		"head", "chest", "shoulders", "legs":
			return str(info.get("equip_type", "")) == slot_kind
	return false


static func _slot_label(slot: String) -> String:
	match slot:
		"head": return "Testa"
		"chest": return "Busto"
		"shoulders": return "Spallacci"
		"legs": return "Gambali"
	return slot
