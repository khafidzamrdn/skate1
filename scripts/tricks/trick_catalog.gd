class_name TrickCatalog
extends RefCounted

## Katalog trik bawaan Stage 4.
##
## Katalog ini adalah titik ekstensi: Stage 5+ bisa memuat `TrickDefinition`
## dari resource, lalu mendaftarkannya ke `TrickController` tanpa mengubah
## state machine atau input.

const OLLIE := &"ollie"
const KICKFLIP := &"kickflip"
const HEELFLIP := &"heelflip"
const POP_SHOVE_IT := &"pop_shove_it"
const FRONTSIDE_180 := &"frontside_180"
const BACKSIDE_180 := &"backside_180"

const ALL_IDS: Array[StringName] = [
	OLLIE,
	KICKFLIP,
	HEELFLIP,
	POP_SHOVE_IT,
	FRONTSIDE_180,
	BACKSIDE_180,
]


static func create_default() -> Array[TrickDefinition]:
	var tricks: Array[TrickDefinition] = []
	tricks.append(TrickDefinition.make_ollie())
	tricks.append(TrickDefinition.make_kickflip())
	tricks.append(TrickDefinition.make_heelflip())
	tricks.append(TrickDefinition.make_pop_shove_it())
	tricks.append(TrickDefinition.make_frontside_180())
	tricks.append(TrickDefinition.make_backside_180())
	return tricks


static func create_lookup() -> Dictionary:
	var lookup := {}
	for trick in create_default():
		lookup[trick.id] = trick
	return lookup


static func get_display_name(trick_id: StringName) -> String:
	for trick in create_default():
		if trick.id == trick_id:
			return trick.display_name
	return String(trick_id)
