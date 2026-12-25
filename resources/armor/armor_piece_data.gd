class_name ArmorPieceData
extends Resource

@export var armor_id: String = ""
@export var display_name: String = ""
@export var slot: String = "chest" # head | chest | shoulders | legs
@export var defense: float = 5.0
@export var weight: float = 3.0
@export var primary_color: Color = Color(0.32, 0.34, 0.39, 1.0)
@export var accent_color: Color = Color(0.62, 0.18, 0.16, 1.0)
@export var scale_mult: float = 1.0


static func get_catalog() -> Dictionary:
	return {
		"starter_helm": {
			"display_name": "Elmo di Ferro",
			"slot": "head",
			"defense": 4.0,
			"weight": 2.5,
			"primary_color": Color(0.34, 0.36, 0.41, 1.0),
			"accent_color": Color(0.62, 0.18, 0.16, 1.0),
			"scale_mult": 1.0,
		},
		"starter_chest": {
			"display_name": "Corazza di Ferro",
			"slot": "chest",
			"defense": 9.0,
			"weight": 6.0,
			"primary_color": Color(0.32, 0.34, 0.39, 1.0),
			"accent_color": Color(0.62, 0.18, 0.16, 1.0),
			"scale_mult": 1.0,
		},
		"starter_shoulders": {
			"display_name": "Spallacci Cremisi",
			"slot": "shoulders",
			"defense": 5.0,
			"weight": 3.5,
			"primary_color": Color(0.62, 0.18, 0.16, 1.0),
			"accent_color": Color(0.34, 0.36, 0.41, 1.0),
			"scale_mult": 1.0,
		},
		"starter_legs": {
			"display_name": "Schinieri di Ferro",
			"slot": "legs",
			"defense": 6.0,
			"weight": 4.0,
			"primary_color": Color(0.30, 0.32, 0.37, 1.0),
			"accent_color": Color(0.55, 0.20, 0.16, 1.0),
			"scale_mult": 1.0,
		},
		"ashen_helm": {
			"display_name": "Cappuccio della Cenere",
			"slot": "head",
			"defense": 3.0,
			"weight": 1.5,
			"primary_color": Color(0.18, 0.17, 0.16, 1.0),
			"accent_color": Color(0.84, 0.66, 0.28, 1.0),
			"scale_mult": 0.94,
		},
		"ashen_chest": {
			"display_name": "Veste del Pellegrino",
			"slot": "chest",
			"defense": 6.0,
			"weight": 3.2,
			"primary_color": Color(0.18, 0.17, 0.16, 1.0),
			"accent_color": Color(0.84, 0.66, 0.28, 1.0),
			"scale_mult": 0.96,
		},
		"ashen_shoulders": {
			"display_name": "Mantello Dorato",
			"slot": "shoulders",
			"defense": 4.0,
			"weight": 1.8,
			"primary_color": Color(0.76, 0.58, 0.22, 1.0),
			"accent_color": Color(0.18, 0.17, 0.16, 1.0),
			"scale_mult": 1.06,
		},
		"ashen_legs": {
			"display_name": "Gambali della Cenere",
			"slot": "legs",
			"defense": 4.0,
			"weight": 2.2,
			"primary_color": Color(0.16, 0.16, 0.17, 1.0),
			"accent_color": Color(0.80, 0.62, 0.24, 1.0),
			"scale_mult": 0.95,
		},
		"knight_helm": {
			"display_name": "Elmo del Cavaliere Errante",
			"slot": "head",
			"defense": 8.0,
			"weight": 3.8,
			"primary_color": Color(0.46, 0.50, 0.58, 1.0),
			"accent_color": Color(0.24, 0.44, 0.82, 1.0),
			"scale_mult": 1.08,
		},
	}
