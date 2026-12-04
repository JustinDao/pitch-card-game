class_name DeckStore
extends RefCounted

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://custom_decks.json"

static var _custom_decks: Array[Dictionary] = []
static var _loaded: bool = false


static func get_preset_decks() -> Array[Dictionary]:
	CardCatalog.ensure_initialized()
	var presets: Array[Dictionary] = []
	for h: HeroDef in CardCatalog.get_all_heroes():
		var card_ids: Array[StringName] = []
		for cid: StringName in h.starter_card_ids:
			for _i: int in range(DuelTypes.COPY_LIMIT):
				card_ids.append(cid)
		presets.append({
			"id": "preset_%s" % String(h.id),
			"name": "%s — Starter" % h.display_name,
			"hero_id": h.id,
			"card_ids": card_ids,
			"is_preset": true,
		})
	return presets


static func clone_preset_card_ids(hero_id: StringName) -> Array[StringName]:
	CardCatalog.ensure_initialized()
	var h: HeroDef = CardCatalog.get_hero_def(hero_id)
	var out: Array[StringName] = []
	if h == null:
		return out
	for cid: StringName in h.starter_card_ids:
		for _i: int in range(DuelTypes.COPY_LIMIT):
			out.append(cid)
	return out


static func ensure_loaded(path: String = DEFAULT_SAVE_PATH) -> void:
	if _loaded:
		return
	_loaded = true
	_custom_decks = _load_from_disk(path)


static func reload_from_disk(path: String = DEFAULT_SAVE_PATH) -> void:
	_loaded = true
	_custom_decks = _load_from_disk(path)


static func get_custom_decks(path: String = DEFAULT_SAVE_PATH) -> Array[Dictionary]:
	ensure_loaded(path)
	var copy_list: Array[Dictionary] = []
	for d: Dictionary in _custom_decks:
		copy_list.append(_clone_deck_dict(d))
	return copy_list


static func get_all_decks(path: String = DEFAULT_SAVE_PATH) -> Array[Dictionary]:
	var all_list: Array[Dictionary] = get_preset_decks()
	all_list.append_array(get_custom_decks(path))
	return all_list


static func get_deck_by_id(deck_id: String, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	for d: Dictionary in get_all_decks(path):
		if String(d.get("id", "")) == deck_id:
			return d
	return {}


static func validate_deck(hero_id: StringName, card_ids: Array[StringName]) -> Dictionary:
	CardCatalog.ensure_initialized()
	var hero: HeroDef = CardCatalog.get_hero_def(hero_id)
	var errors: Array[String] = []
	if hero == null:
		errors.append("Unknown Hero: %s" % String(hero_id))
		return {"valid": false, "errors": errors}
	if card_ids.size() != DuelTypes.DECK_SIZE:
		errors.append("Deck must have exactly %d cards (currently %d)." % [DuelTypes.DECK_SIZE, card_ids.size()])
	var counts: Dictionary = {}
	for cid: StringName in card_ids:
		var cdef: CardDef = CardCatalog.get_card_def(cid)
		if cdef == null:
			errors.append("Unknown card: %s" % String(cid))
			continue
		if not CardCatalog.is_card_legal_for_hero(hero, cdef):
			errors.append("%s is not legal for %s." % [cdef.display_name, hero.display_name])
		counts[cid] = int(counts.get(cid, 0)) + 1
		if int(counts[cid]) > DuelTypes.COPY_LIMIT:
			errors.append("%s exceeds copy limit (%d)." % [cdef.display_name, DuelTypes.COPY_LIMIT])
	return {"valid": errors.is_empty(), "errors": errors}


static func save_custom_deck(
	deck_id: String,
	deck_name: String,
	hero_id: StringName,
	card_ids: Array[StringName],
	path: String = DEFAULT_SAVE_PATH
) -> Dictionary:
	ensure_loaded(path)
	var clean_name: String = deck_name.strip_edges()
	if clean_name.is_empty():
		var h: HeroDef = CardCatalog.get_hero_def(hero_id)
		clean_name = "%s Custom" % (h.display_name if h != null else "Custom")
	var final_id: String = deck_id
	if final_id.is_empty() or final_id.begins_with("preset_"):
		final_id = "custom_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]

	var entry: Dictionary = {
		"id": final_id,
		"name": clean_name,
		"hero_id": hero_id,
		"card_ids": card_ids.duplicate(),
		"is_preset": false,
	}

	var replaced: bool = false
	for i: int in range(_custom_decks.size()):
		if String(_custom_decks[i].get("id", "")) == final_id:
			_custom_decks[i] = entry
			replaced = true
			break
	if not replaced:
		_custom_decks.append(entry)

	_save_to_disk(path, _custom_decks)
	return _clone_deck_dict(entry)


static func delete_custom_deck(deck_id: String, path: String = DEFAULT_SAVE_PATH) -> bool:
	ensure_loaded(path)
	if deck_id.begins_with("preset_"):
		return false
	for i: int in range(_custom_decks.size()):
		if String(_custom_decks[i].get("id", "")) == deck_id:
			_custom_decks.remove_at(i)
			_save_to_disk(path, _custom_decks)
			return true
	return false


static func summarize_curve(card_ids: Array[StringName]) -> Dictionary:
	CardCatalog.ensure_initialized()
	var costs: Array[int] = [0, 0, 0, 0] # 0, 1, 2, 3+
	var pitches: Array[int] = [0, 0, 0] # +1, +2, +3
	var attacks: int = 0
	var techs: int = 0
	for cid: StringName in card_ids:
		var cdef: CardDef = CardCatalog.get_card_def(cid)
		if cdef == null:
			continue
		costs[mini(3, maxi(0, cdef.cost))] += 1
		pitches[mini(2, maxi(0, cdef.charge - 1))] += 1
		if cdef.card_type == DuelTypes.CardType.ATTACK:
			attacks += 1
		else:
			techs += 1
	return {"costs": costs, "pitches": pitches, "attacks": attacks, "techs": techs}


static func _clone_deck_dict(d: Dictionary) -> Dictionary:
	var cids: Array[StringName] = []
	for v: Variant in d.get("card_ids", []):
		cids.append(StringName(String(v)))
	return {
		"id": String(d.get("id", "")),
		"name": String(d.get("name", "")),
		"hero_id": StringName(String(d.get("hero_id", "sera"))),
		"card_ids": cids,
		"is_preset": bool(d.get("is_preset", false)),
	}


static func _save_to_disk(path: String, decks: Array[Dictionary]) -> Error:
	var serialized: Array[Dictionary] = []
	for d: Dictionary in decks:
		var str_ids: Array[String] = []
		for cid: StringName in d.get("card_ids", []):
			str_ids.append(String(cid))
		serialized.append({
			"id": String(d.get("id", "")),
			"name": String(d.get("name", "")),
			"hero_id": String(d.get("hero_id", "sera")),
			"card_ids": str_ids,
		})
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"decks": serialized,
	}
	var abs_path: String = ProjectSettings.globalize_path(path)
	var tmp_path: String = abs_path + ".tmp"
	var bak_path: String = abs_path + ".bak"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	var write_err: Error = f.get_error()
	f.close()
	if write_err != OK:
		return write_err
	if FileAccess.file_exists(abs_path):
		DirAccess.rename_absolute(abs_path, bak_path)
	return DirAccess.rename_absolute(tmp_path, abs_path)


static func _load_from_disk(path: String) -> Array[Dictionary]:
	CardCatalog.ensure_initialized()
	var abs_path: String = ProjectSettings.globalize_path(path)
	for candidate: String in [abs_path, abs_path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var raw: String = FileAccess.get_file_as_string(candidate)
		var parsed: Variant = JSON.parse_string(raw)
		if not (parsed is Dictionary):
			continue
		var data: Dictionary = parsed as Dictionary
		var ver: int = int(data.get("version", 0))
		if ver <= 0 or ver > SAVE_VERSION:
			continue
		var loaded: Array[Dictionary] = []
		for item_v: Variant in data.get("decks", []):
			if not (item_v is Dictionary):
				continue
			var item: Dictionary = item_v as Dictionary
			var h_id: StringName = StringName(String(item.get("hero_id", "")))
			if CardCatalog.get_hero_def(h_id) == null:
				continue
			var cids: Array[StringName] = []
			for cid_v: Variant in item.get("card_ids", []):
				var sn: StringName = StringName(String(cid_v))
				if CardCatalog.get_card_def(sn) != null:
					cids.append(sn)
			loaded.append({
				"id": String(item.get("id", "")),
				"name": String(item.get("name", "Custom Deck")),
				"hero_id": h_id,
				"card_ids": cids,
				"is_preset": false,
			})
		return loaded
	return []
