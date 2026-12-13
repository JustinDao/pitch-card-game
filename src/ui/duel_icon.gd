class_name DuelIcon
extends Control
## Crisp vector iconography for Syndicate Styles (Hex, Brawl, Shadow, Chem, Common)
## and Card Types / Combat Roles (Attack, Technique, Chamber Counter, Guard, Signature).
## Also provides cached anti-aliased ImageTextures for native Godot Button.icon slots.

enum Kind {
	STYLE_COMMON,
	STYLE_HEX,
	STYLE_BRAWL,
	STYLE_SHADOW,
	STYLE_CHEM,
	STYLE_NULL,
	STYLE_FORGE,
	STYLE_PULSE,
	STYLE_WILD,
	TYPE_ATTACK,
	TYPE_TECHNIQUE,
	TYPE_COUNTER,
	TYPE_SIGNATURE,
	STAT_GUARD,
}

static var _tex_cache: Dictionary = {}

var kind: Kind = Kind.STYLE_COMMON
var primary_color: Color = Color("#8d99ae")


static func kind_for_style(style: DuelTypes.Style) -> Kind:
	match style:
		DuelTypes.Style.HEX:
			return Kind.STYLE_HEX
		DuelTypes.Style.BRAWL:
			return Kind.STYLE_BRAWL
		DuelTypes.Style.SHADOW:
			return Kind.STYLE_SHADOW
		DuelTypes.Style.CHEM:
			return Kind.STYLE_CHEM
		DuelTypes.Style.NULL_STYLE:
			return Kind.STYLE_NULL
		DuelTypes.Style.FORGE:
			return Kind.STYLE_FORGE
		DuelTypes.Style.PULSE:
			return Kind.STYLE_PULSE
		DuelTypes.Style.WILD:
			return Kind.STYLE_WILD
		_:
			return Kind.STYLE_COMMON


static func kind_for_card_type(card_type: DuelTypes.CardType) -> Kind:
	return Kind.TYPE_ATTACK if card_type == DuelTypes.CardType.ATTACK else Kind.TYPE_TECHNIQUE


static func color_for_card_type(card_type: DuelTypes.CardType) -> Color:
	return Color("#fb923c") if card_type == DuelTypes.CardType.ATTACK else Color("#f0abfc")


static func make_style(style: DuelTypes.Style, px: float = 16.0) -> DuelIcon:
	var ic := DuelIcon.new()
	ic.setup(kind_for_style(style), DuelTypes.style_color(style), px)
	return ic


static func make_card_type(card_type: DuelTypes.CardType, px: float = 15.0) -> DuelIcon:
	var ic := DuelIcon.new()
	ic.setup(kind_for_card_type(card_type), color_for_card_type(card_type), px)
	return ic


static func make_kind(p_kind: Kind, p_color: Color, px: float = 16.0) -> DuelIcon:
	var ic := DuelIcon.new()
	ic.setup(p_kind, p_color, px)
	return ic


static func make_style_pill(style: DuelTypes.Style, label_text: String = "", font_size: int = DuelTheme.FONT_BADGE, icon_px: float = 16.0) -> PanelContainer:
	var scol: Color = DuelTypes.style_color(style)
	var txt: String = label_text if label_text != "" else DuelTypes.style_name(style).to_upper()
	var safe_fs: int = maxi(DuelTheme.FONT_BADGE, font_size)
	var safe_ico: float = maxf(15.0, icon_px)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(scol.darkened(0.56), scol, 1, 6, 9, 3))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)

	row.add_child(make_style(style, safe_ico))

	var lbl := Label.new()
	lbl.text = txt
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	lbl.add_theme_font_size_override("font_size", safe_fs)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	return pill


static func style_icon_res_path(style: DuelTypes.Style) -> String:
	match style:
		DuelTypes.Style.HEX:
			return "res://assets/art/icons/style_hex.png"
		DuelTypes.Style.BRAWL:
			return "res://assets/art/icons/style_brawl.png"
		DuelTypes.Style.SHADOW:
			return "res://assets/art/icons/style_shadow.png"
		DuelTypes.Style.CHEM:
			return "res://assets/art/icons/style_chem.png"
		DuelTypes.Style.NULL_STYLE:
			return "res://assets/art/icons/style_null.png"
		DuelTypes.Style.FORGE:
			return "res://assets/art/icons/style_forge.png"
		DuelTypes.Style.PULSE:
			return "res://assets/art/icons/style_pulse.png"
		_:
			return "res://assets/art/icons/style_common.png"


static func format_syndicate_bbcode(raw_text: String, icon_px: int = 13, break_before_keywords: bool = false) -> String:
	var out: String = raw_text

	# 0. Optionally start mid-text keywords on their own clean line on cards
	if break_before_keywords:
		for kw_lead: String in [
			"Overclock:",
			"On-Hit:",
			"Counter:",
			"Chamber Counter:",
			"Chambered:",
			"Spell-Weave:",
			"Revenge:",
			"Salvage ",
			"Momentum ",
			"Sync [",
		]:
			var mid_tok: String = ". " + kw_lead
			if out.contains(mid_tok):
				out = out.replace(mid_tok, ".\n" + kw_lead)

	# 1. Subtle keyword callout tints for instant visual scanning on cards & HUD
	var keyword_tints: Array[Array] = [
		["Chamber Counter:", "fde68a"],
		["Counter:", "fde68a"],
		["Chambered:", "fde68a"],
		["Overclock:", "fcd34d"],
		["On-Hit:", "fdba74"],
		["Spell-Weave:", "67e8f9"],
		["Revenge:", "fda4af"],
		["Salvage 4:", "fde047"],
		["Salvage 5:", "fde047"],
		["Salvage 6:", "fde047"],
		["Salvage 7:", "fde047"],
		["Salvage 8:", "fde047"],
		["Momentum 1:", "f472b6"],
		["Momentum 2:", "f472b6"],
		["Momentum 3:", "f472b6"],
		["Reforge", "fde047"],
		["Ephemeral:", "cbd5e1"],
		["Ignores Shield", "fca5a5"],
	]
	for kw: Array in keyword_tints:
		var tok: String = String(kw[0])
		var col_h: String = String(kw[1])
		if out.contains(tok) and not out.contains("[color=#%s]%s[/color]" % [col_h, tok]):
			if break_before_keywords:
				out = out.replace(tok, "[b][color=#%s]%s[/color][/b]" % [col_h, tok])
			else:
				out = out.replace(tok, "[color=#%s]%s[/color]" % [col_h, tok])
	if out.contains("Sync ["):
		if break_before_keywords:
			out = out.replace("Sync [", "[b][color=#93c5fd]Sync[/color][/b] [")
		else:
			out = out.replace("Sync [", "[color=#93c5fd]Sync[/color] [")

	# 2. Inline Syndicate Style symbols + matching color tint
	var specs: Array[Dictionary] = [
		{"name": "Hex", "style": DuelTypes.Style.HEX, "hex_col": "60a5fa"},
		{"name": "Brawl", "style": DuelTypes.Style.BRAWL, "hex_col": "fb923c"},
		{"name": "Shadow", "style": DuelTypes.Style.SHADOW, "hex_col": "c084fc"},
		{"name": "Chem", "style": DuelTypes.Style.CHEM, "hex_col": "5eead4"},
		{"name": "Null", "style": DuelTypes.Style.NULL_STYLE, "hex_col": "f87171"},
		{"name": "Forge", "style": DuelTypes.Style.FORGE, "hex_col": "facc15"},
		{"name": "Pulse", "style": DuelTypes.Style.PULSE, "hex_col": "f472b6"},
		{"name": "Common", "style": DuelTypes.Style.COMMON, "hex_col": "cbd5e1"},
	]
	for sp: Dictionary in specs:
		var nm: String = String(sp["name"])
		var col_hex: String = String(sp["hex_col"])
		var path: String = style_icon_res_path(sp["style"] as DuelTypes.Style)
		var inline_tag: String = "[img=%dx%d]%s[/img] [color=#%s]%s[/color]" % [icon_px, icon_px, path, col_hex, nm]

		var bracket_tok: String = "[%s]" % nm
		if out.contains(bracket_tok):
			out = out.replace(bracket_tok, "[%s]" % inline_tag)

		var charge_tok: String = "%s Charge" % nm
		if out.contains(charge_tok):
			out = out.replace(charge_tok, "%s Charge" % inline_tag)

		var bonus_tok: String = "bonus %s dmg" % nm
		if out.contains(bonus_tok):
			out = out.replace(bonus_tok, "bonus %s dmg" % inline_tag)

		var chan_tok: String = "Channel %s " % nm
		if out.contains(chan_tok):
			out = out.replace(chan_tok, "Channel %s " % inline_tag)
	return out


static func get_card_keyword_reminders(def: CardDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	var txt: String = def.rules_text
	if def.grants_action or def.sync_grants_action:
		out.append({
			"title": "Chain",
			"color": Color("#6ee7b7"),
			"body": "Gain +1 Action after this card resolves.",
		})
	if def.sync_style != DuelTypes.Style.COMMON:
		var sname: String = DuelTypes.style_name(def.sync_style)
		out.append({
			"title": "Sync [%s]" % sname,
			"color": Color("#93c5fd"),
			"body": "Active if you spent or Channeled [%s] Charge this turn." % sname,
		})
	if def.has_overclock() or txt.contains("Overclock:"):
		out.append({
			"title": "Overclock",
			"color": Color("#fcd34d"),
			"body": "Permanently upgrades when Channeled to your Deck (max 2×).",
		})
	if txt.contains("On-Hit:"):
		out.append({
			"title": "On-Hit",
			"color": Color("#fdba74"),
			"body": "Triggers when this Attack deals 1+ unblocked HP damage.",
		})
	if def.has_chamber_counter() or txt.contains("Counter:"):
		out.append({
			"title": "Counter",
			"color": Color("#fde68a"),
			"body": "Triggers when flipped from Chamber to Guard an Attack.",
		})
	if txt.contains("Chambered:"):
		out.append({
			"title": "Chambered",
			"color": Color("#fde68a"),
			"body": "Active when played directly from your Chamber.",
		})
	if def.bonus_power_if_technique_played > 0 or txt.contains("Spell-Weave:"):
		out.append({
			"title": "Spell-Weave",
			"color": Color("#67e8f9"),
			"body": "Active if you played a Technique earlier this turn.",
		})
	if def.bonus_power_if_damaged_last_turn > 0 or txt.contains("Revenge:"):
		out.append({
			"title": "Revenge",
			"color": Color("#fda4af"),
			"body": "Active if you lost HP on your rival's last turn.",
		})
	if def.sync_unpreventable or txt.contains("Ignores Shield"):
		out.append({
			"title": "Ignores Shield",
			"color": Color("#fca5a5"),
			"body": "Unblocked damage bypasses Shield (Guard still blocks).",
		})
	if txt.contains("Gain Shield") or txt.contains("gain Shield"):
		out.append({
			"title": "Shield",
			"color": Color("#38bdf8"),
			"body": "Absorbs incoming damage before HP (expires at your next turn).",
		})
	if txt.contains("Flush") or txt.contains("flush"):
		out.append({
			"title": "Flush",
			"color": Color("#cbd5e1"),
			"body": "Moves a Chambered card to the bottom of its Deck (no Overclock).",
		})
	if txt.contains("Reclaim"):
		out.append({
			"title": "Reclaim",
			"color": Color("#fca5a5"),
			"body": "Moves the top card of your Scrap back to the bottom of your Deck (no Overclock).",
		})
	if def.salvage_threshold > 0 or txt.contains("Salvage "):
		out.append({
			"title": "Salvage N",
			"color": Color("#fde047"),
			"body": "Active when you have at least N cards in your Scrap pile.",
		})
	if txt.contains("Reforge"):
		out.append({
			"title": "Reforge",
			"color": Color("#fde047"),
			"body": "Moves a card from your Scrap to the bottom of your Deck and grants it +1 Overclock.",
		})
	if def.momentum_threshold > 0 or txt.contains("Momentum "):
		out.append({
			"title": "Momentum N",
			"color": Color("#f472b6"),
			"body": "Active if you have already played at least N cards earlier this turn.",
		})
	if def.is_ephemeral:
		out.append({
			"title": "Ephemeral",
			"color": Color("#cbd5e1"),
			"body": "Vanishes after use. Cannot be set in Chamber.",
		})
	return out


static func get_hero_signature_keyword_reminders(h: HeroDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if h == null:
		return out
	var txt: String = h.signature_text
	if h.signature_grants_action or txt.contains("Chain"):
		out.append({
			"title": "⚡ Chain",
			"color": Color("#6ee7b7"),
			"body": "Gain +1 Action after this Signature resolves.",
		})
	if txt.contains("On-Hit:"):
		out.append({
			"title": "On-Hit",
			"color": Color("#fdba74"),
			"body": "Triggers if this Attack deals at least 1 unblocked damage to the rival Hero.",
		})
	if txt.contains("Revenge:"):
		out.append({
			"title": "Revenge",
			"color": Color("#fda4af"),
			"body": "Active if you lost HP on your rival's last turn.",
		})
	if txt.contains("Salvage "):
		out.append({
			"title": "Salvage N",
			"color": Color("#fde047"),
			"body": "Active when you have at least N cards in your Scrap pile.",
		})
	if txt.contains("Momentum "):
		out.append({
			"title": "Momentum N",
			"color": Color("#f472b6"),
			"body": "Active if you have already played at least N cards earlier this turn.",
		})
	if txt.contains("Channeled"):
		out.append({
			"title": "Channel",
			"color": Color("#38bdf8"),
			"body": "Spend a card from hand for its Charge pips; Channeled cards cycle to the bottom of your Deck at end of turn.",
		})
	return out


static func build_hero_signature_reminder_panel(h: HeroDef) -> PanelContainer:
	if h == null:
		return null
	return _build_reminders_panel_from_list(get_hero_signature_keyword_reminders(h))


static func build_keyword_reminder_panel(def: CardDef) -> PanelContainer:
	if def == null:
		return null
	return _build_reminders_panel_from_list(get_card_keyword_reminders(def))


static func _build_reminders_panel_from_list(reminders: Array[Dictionary]) -> PanelContainer:
	if reminders.is_empty():
		return null

	var card_p := PanelContainer.new()
	card_p.custom_minimum_size = Vector2(248.0, 0.0)
	card_p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_sb: StyleBoxFlat = DuelTheme.make_pill_box(Color(0.055, 0.075, 0.13, 0.97), Color("#3b4a6b"), 1, 10, 12, 10)
	tip_sb.shadow_size = 10
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	tip_sb.shadow_offset = Vector2(0.0, 4.0)
	card_p.add_theme_stylebox_override("panel", tip_sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_p.add_child(vb)

	for r_idx: int in range(reminders.size()):
		if r_idx > 0:
			var div := ColorRect.new()
			div.custom_minimum_size = Vector2(0.0, 1.0)
			div.color = Color(0.24, 0.30, 0.44, 0.55)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(div)

		var rem: Dictionary = reminders[r_idx]
		var col: Color = rem["color"] as Color
		var entry_vb := VBoxContainer.new()
		entry_vb.add_theme_constant_override("separation", 2)
		entry_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(entry_vb)

		var title_rtl := RichTextLabel.new()
		title_rtl.bbcode_enabled = true
		title_rtl.fit_content = true
		title_rtl.scroll_active = false
		title_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_rtl.custom_minimum_size = Vector2(224.0, 0.0)
		title_rtl.add_theme_font_size_override("normal_font_size", 15)
		title_rtl.add_theme_color_override("default_color", col)
		title_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_rtl.text = format_syndicate_bbcode(String(rem["title"]), 14)
		entry_vb.add_child(title_rtl)

		var body_rtl := RichTextLabel.new()
		body_rtl.bbcode_enabled = true
		body_rtl.fit_content = true
		body_rtl.scroll_active = false
		body_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_rtl.custom_minimum_size = Vector2(224.0, 0.0)
		body_rtl.add_theme_font_size_override("normal_font_size", 15)
		body_rtl.add_theme_color_override("default_color", Color("#cbd5e1"))
		body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_rtl.text = format_syndicate_bbcode(String(rem["body"]), 13)
		entry_vb.add_child(body_rtl)

	return card_p


static func get_style_texture(style: DuelTypes.Style, px: int = 16) -> ImageTexture:
	return get_kind_texture(kind_for_style(style), DuelTypes.style_color(style), px)


static func get_kind_texture(p_kind: Kind, col: Color, px: int = 16) -> ImageTexture:
	var key: String = "%d_%s_%d" % [int(p_kind), col.to_html(false), px]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c := Vector2(float(px) * 0.5, float(px) * 0.5)
	var r: float = float(px) * 0.42
	var hi: Color = col.lightened(0.38)
	var white := Color(0.97, 0.99, 1.0, 0.96)
	var segs: Array[Dictionary] = _build_glyph_primitives(p_kind, c, r, col, hi, white)

	for y: int in range(px):
		for x: int in range(px):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var out_col := Color(0.0, 0.0, 0.0, 0.0)
			for prim: Dictionary in segs:
				var d: float = 999.0
				var ptype: String = String(prim["t"])
				if ptype == "seg":
					d = _dist_to_segment(p, prim["a"] as Vector2, prim["b"] as Vector2) - float(prim["w"]) * 0.5
				elif ptype == "ring":
					d = absf(p.distance_to(prim["c"] as Vector2) - float(prim["r"])) - float(prim["w"]) * 0.5
				elif ptype == "disc":
					d = p.distance_to(prim["c"] as Vector2) - float(prim["r"])
				if d < 0.75:
					var cov: float = clampf(0.75 - d, 0.0, 1.0)
					var sc: Color = prim["col"] as Color
					var src_a: float = sc.a * cov
					out_col = _alpha_over(out_col, Color(sc.r, sc.g, sc.b, src_a))
			if out_col.a > 0.004:
				img.set_pixel(x, y, out_col)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _alpha_over(dst: Color, src: Color) -> Color:
	var out_a: float = src.a + dst.a * (1.0 - src.a)
	if out_a <= 0.0001:
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(
		(src.r * src.a + dst.r * dst.a * (1.0 - src.a)) / out_a,
		(src.g * src.a + dst.g * dst.a * (1.0 - src.a)) / out_a,
		(src.b * src.a + dst.b * dst.a * (1.0 - src.a)) / out_a,
		out_a
	)


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _build_glyph_primitives(p_kind: Kind, c: Vector2, r: float, col: Color, hi: Color, white: Color) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	match p_kind:
		Kind.STYLE_HEX:
			for i: int in range(6):
				var a1: float = float(i) * PI / 3.0 - PI / 6.0
				var a2: float = float(i + 1) * PI / 3.0 - PI / 6.0
				list.append({"t": "seg", "a": c + Vector2(cos(a1), sin(a1)) * r, "b": c + Vector2(cos(a2), sin(a2)) * r, "w": 1.6, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(r * 0.16, -r * 0.58), "b": c + Vector2(-r * 0.22, 0.04), "w": 1.7, "col": white})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.22, 0.04), "b": c + Vector2(r * 0.22, -0.04), "w": 1.7, "col": white})
			list.append({"t": "seg", "a": c + Vector2(r * 0.22, -0.04), "b": c + Vector2(-r * 0.16, r * 0.58), "w": 1.7, "col": white})
		Kind.STYLE_BRAWL:
			var pts: Array[Vector2] = [
				c + Vector2(-r * 0.78, -r * 0.22),
				c + Vector2(-r * 0.42, -r * 0.78),
				c + Vector2(r * 0.48, -r * 0.78),
				c + Vector2(r * 0.82, -r * 0.12),
				c + Vector2(r * 0.48, r * 0.76),
				c + Vector2(-r * 0.52, r * 0.76),
			]
			list.append({"t": "disc", "c": c, "r": r * 0.58, "col": col.darkened(0.3)})
			for i: int in range(pts.size()):
				list.append({"t": "seg", "a": pts[i], "b": pts[(i + 1) % pts.size()], "w": 1.7, "col": hi})
			for k: int in [-1, 0, 1]:
				list.append({"t": "disc", "c": c + Vector2(float(k) * r * 0.34, -r * 0.20), "r": 1.2, "col": white})
		Kind.STYLE_SHADOW:
			list.append({"t": "ring", "c": c + Vector2(-r * 0.10, 0.0), "r": r * 0.78, "w": 1.6, "col": col})
			list.append({"t": "disc", "c": c + Vector2(r * 0.24, -r * 0.10), "r": r * 0.62, "col": Color(0.08, 0.10, 0.18, 0.92)})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.86, r * 0.76), "b": c + Vector2(r * 0.88, -r * 0.82), "w": 1.9, "col": white})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.86, r * 0.76), "b": c + Vector2(r * 0.88, -r * 0.82), "w": 3.0, "col": Color(hi.r, hi.g, hi.b, 0.45)})
		Kind.STYLE_CHEM:
			list.append({"t": "disc", "c": c + Vector2(0.0, r * 0.24), "r": r * 0.64, "col": col.darkened(0.25)})
			list.append({"t": "ring", "c": c + Vector2(0.0, r * 0.24), "r": r * 0.64, "w": 1.6, "col": white})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.22, -r * 0.84), "b": c + Vector2(r * 0.22, -r * 0.84), "w": 1.7, "col": white})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.16, -r * 0.84), "b": c + Vector2(-r * 0.16, -r * 0.36), "w": 1.5, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(r * 0.16, -r * 0.84), "b": c + Vector2(r * 0.16, -r * 0.36), "w": 1.5, "col": hi})
			list.append({"t": "disc", "c": c + Vector2(0.0, r * 0.32), "r": r * 0.28, "col": hi})
		Kind.STYLE_COMMON:
			list.append({"t": "ring", "c": c, "r": r * 0.66, "w": 1.8, "col": hi})
			for i: int in range(6):
				var a: float = float(i) * PI / 3.0
				list.append({"t": "seg", "a": c + Vector2(cos(a), sin(a)) * (r * 0.62), "b": c + Vector2(cos(a), sin(a)) * (r * 0.98), "w": 2.0, "col": hi})
			list.append({"t": "disc", "c": c, "r": r * 0.22, "col": white})
		Kind.STYLE_NULL:
			var ring: Array[Vector2] = []
			for i: int in range(8):
				var a: float = float(i) * PI * 0.25 + PI * 0.125
				ring.append(c + Vector2(cos(a), sin(a)) * (r * 0.86))
			for i: int in range(8):
				list.append({"t": "seg", "a": ring[i], "b": ring[(i + 1) % 8], "w": 2.0, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.56, r * 0.56), "b": c + Vector2(r * 0.56, -r * 0.56), "w": 2.2, "col": white})
		Kind.STYLE_FORGE:
			# Anvil / Hammer silhouette
			list.append({"t": "seg", "a": c + Vector2(-r * 0.85, -r * 0.35), "b": c + Vector2(r * 0.85, -r * 0.35), "w": 2.8, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.45, -r * 0.35), "b": c + Vector2(-r * 0.25, r * 0.45), "w": 2.2, "col": col})
			list.append({"t": "seg", "a": c + Vector2(r * 0.45, -r * 0.35), "b": c + Vector2(r * 0.25, r * 0.45), "w": 2.2, "col": col})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.65, r * 0.58), "b": c + Vector2(r * 0.65, r * 0.58), "w": 2.4, "col": white})
		Kind.STYLE_PULSE:
			# Chrono hourglass / pulse bolt
			list.append({"t": "seg", "a": c + Vector2(-r * 0.65, -r * 0.78), "b": c + Vector2(r * 0.65, -r * 0.78), "w": 2.0, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.65, r * 0.78), "b": c + Vector2(r * 0.65, r * 0.78), "w": 2.0, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.55, -r * 0.75), "b": c + Vector2(r * 0.55, r * 0.75), "w": 2.0, "col": white})
			list.append({"t": "seg", "a": c + Vector2(r * 0.55, -r * 0.75), "b": c + Vector2(-r * 0.55, r * 0.75), "w": 2.0, "col": col})
		Kind.TYPE_ATTACK:
			list.append({"t": "seg", "a": c + Vector2(-r * 0.78, r * 0.78), "b": c + Vector2(r * 0.82, -r * 0.82), "w": 2.2, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.62, r * 0.12), "b": c + Vector2(-r * 0.12, r * 0.62), "w": 2.0, "col": white})
			list.append({"t": "seg", "a": c + Vector2(r * 0.10, -r * 0.82), "b": c + Vector2(r * 0.82, -r * 0.82), "w": 1.6, "col": white})
			list.append({"t": "seg", "a": c + Vector2(r * 0.82, -r * 0.10), "b": c + Vector2(r * 0.82, -r * 0.82), "w": 1.6, "col": white})
		Kind.TYPE_TECHNIQUE:
			list.append({"t": "ring", "c": c, "r": r * 0.76, "w": 1.3, "col": col})
			list.append({"t": "seg", "a": c + Vector2(0.0, -r * 0.95), "b": c + Vector2(0.0, r * 0.95), "w": 1.7, "col": hi})
			list.append({"t": "seg", "a": c + Vector2(-r * 0.95, 0.0), "b": c + Vector2(r * 0.95, 0.0), "w": 1.7, "col": hi})
			list.append({"t": "disc", "c": c, "r": r * 0.28, "col": white})
		Kind.STAT_GUARD, Kind.TYPE_COUNTER:
			var sh: Array[Vector2] = [
				c + Vector2(0.0, -r * 0.90),
				c + Vector2(r * 0.78, -r * 0.48),
				c + Vector2(r * 0.58, r * 0.34),
				c + Vector2(0.0, r * 0.92),
				c + Vector2(-r * 0.58, r * 0.34),
				c + Vector2(-r * 0.78, -r * 0.48),
			]
			for i: int in range(sh.size()):
				list.append({"t": "seg", "a": sh[i], "b": sh[(i + 1) % sh.size()], "w": 1.8, "col": hi})
			if p_kind == Kind.TYPE_COUNTER:
				list.append({"t": "seg", "a": c + Vector2(-r * 0.35, r * 0.15), "b": c + Vector2(r * 0.35, -r * 0.30), "w": 1.8, "col": white})
			else:
				list.append({"t": "seg", "a": c + Vector2(0.0, -r * 0.55), "b": c + Vector2(0.0, r * 0.55), "w": 1.5, "col": white})
		_:
			# Signature / Wild star
			for i: int in range(4):
				var a: float = float(i) * PI * 0.25
				var rad: float = r * (0.95 if i % 2 == 0 else 0.58)
				list.append({"t": "seg", "a": c - Vector2(cos(a), sin(a)) * rad, "b": c + Vector2(cos(a), sin(a)) * rad, "w": 1.8, "col": hi})
			list.append({"t": "disc", "c": c, "r": r * 0.28, "col": white})
	return list


func setup(p_kind: Kind, p_color: Color, px: float = 16.0) -> void:
	kind = p_kind
	primary_color = p_color
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.43
	var col: Color = primary_color
	var hi: Color = col.lightened(0.36)
	var dark: Color = col.darkened(0.42)
	var white := Color(0.97, 0.99, 1.0, 0.96)

	match kind:
		Kind.STYLE_NULL:
			draw_circle(c, r * 0.88, dark)
			draw_arc(c, r * 0.88, 0.0, TAU, 24, hi, 1.8, true)
			draw_line(c + Vector2(-r * 0.56, r * 0.56), c + Vector2(r * 0.56, -r * 0.56), white, 2.2, true)
		Kind.STYLE_FORGE:
			draw_line(c + Vector2(-r * 0.85, -r * 0.35), c + Vector2(r * 0.85, -r * 0.35), hi, 3.0, true)
			draw_line(c + Vector2(-r * 0.45, -r * 0.35), c + Vector2(-r * 0.25, r * 0.48), col, 2.2, true)
			draw_line(c + Vector2(r * 0.45, -r * 0.35), c + Vector2(r * 0.25, r * 0.48), col, 2.2, true)
			draw_line(c + Vector2(-r * 0.65, r * 0.58), c + Vector2(r * 0.65, r * 0.58), white, 2.4, true)
		Kind.STYLE_PULSE:
			draw_line(c + Vector2(-r * 0.65, -r * 0.78), c + Vector2(r * 0.65, -r * 0.78), hi, 2.0, true)
			draw_line(c + Vector2(-r * 0.65, r * 0.78), c + Vector2(r * 0.65, r * 0.78), hi, 2.0, true)
			draw_line(c + Vector2(-r * 0.55, -r * 0.75), c + Vector2(r * 0.55, r * 0.75), white, 2.0, true)
			draw_line(c + Vector2(r * 0.55, -r * 0.75), c + Vector2(-r * 0.55, r * 0.75), col, 2.0, true)
		Kind.STYLE_HEX:
			var hex := PackedVector2Array()
			for i: int in range(6):
				var a: float = float(i) * PI / 3.0 - PI / 6.0
				hex.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(hex, dark)
			hex.append(hex[0])
			draw_polyline(hex, hi, 1.6, true)
			# Crisp 2-triangle lightning bolt core
			var b1 := PackedVector2Array([
				c + Vector2(r * 0.20, -r * 0.68),
				c + Vector2(-r * 0.34, r * 0.05),
				c + Vector2(r * 0.06, r * 0.05),
			])
			var b2 := PackedVector2Array([
				c + Vector2(-r * 0.06, -r * 0.05),
				c + Vector2(r * 0.34, -r * 0.05),
				c + Vector2(-r * 0.20, r * 0.68),
			])
			draw_colored_polygon(b1, white)
			draw_colored_polygon(b2, white)

		Kind.STYLE_BRAWL:
			var fist := PackedVector2Array([
				c + Vector2(-r * 0.80, -r * 0.20),
				c + Vector2(-r * 0.44, -r * 0.82),
				c + Vector2(r * 0.46, -r * 0.82),
				c + Vector2(r * 0.84, -r * 0.14),
				c + Vector2(r * 0.48, r * 0.80),
				c + Vector2(-r * 0.50, r * 0.80),
			])
			draw_colored_polygon(fist, dark)
			fist.append(fist[0])
			draw_polyline(fist, hi, 1.7, true)
			draw_line(c + Vector2(-r * 0.45, r * 0.26), c + Vector2(r * 0.45, r * 0.26), hi, 1.4, true)
			for k: int in [-1, 0, 1]:
				draw_circle(c + Vector2(float(k) * r * 0.33, -r * 0.20), maxf(1.3, r * 0.17), white)

		Kind.STYLE_SHADOW:
			draw_circle(c, r * 0.82, dark)
			draw_arc(c + Vector2(-r * 0.08, 0.0), r * 0.82, 0.45, TAU - 0.45, 18, hi, 1.8, true)
			# Diagonal nightwire blade slash
			draw_line(c + Vector2(-r * 0.88, r * 0.82), c + Vector2(r * 0.92, -r * 0.86), hi, 2.6, true)
			draw_line(c + Vector2(-r * 0.88, r * 0.82), c + Vector2(r * 0.92, -r * 0.86), white, 1.3, true)
			draw_circle(c + Vector2(r * 0.26, -r * 0.26), maxf(1.3, r * 0.18), white)

		Kind.STYLE_CHEM:
			var bulb_c: Vector2 = c + Vector2(0.0, r * 0.24)
			draw_circle(bulb_c, r * 0.66, dark)
			draw_arc(bulb_c, r * 0.66, 0.18, PI - 0.18, 14, hi, 2.6, true)
			draw_arc(bulb_c, r * 0.66, 0.0, TAU, 18, white, 1.4, true)
			draw_rect(Rect2(c + Vector2(-r * 0.20, -r * 0.88), Vector2(r * 0.40, r * 0.50)), dark, true)
			draw_rect(Rect2(c + Vector2(-r * 0.20, -r * 0.88), Vector2(r * 0.40, r * 0.50)), white, false, 1.3)
			draw_line(c + Vector2(-r * 0.30, -r * 0.88), c + Vector2(r * 0.30, -r * 0.88), hi, 1.6, true)
			draw_circle(bulb_c + Vector2(-r * 0.14, 0.0), maxf(1.2, r * 0.16), white)

		Kind.STYLE_COMMON:
			draw_circle(c, r * 0.66, dark)
			for i: int in range(6):
				var a: float = float(i) * PI / 3.0
				draw_line(
					c + Vector2(cos(a), sin(a)) * (r * 0.56),
					c + Vector2(cos(a), sin(a)) * (r * 0.98),
					hi, 2.2, true
				)
			draw_arc(c, r * 0.66, 0.0, TAU, 20, hi, 1.7, true)
			draw_circle(c, r * 0.24, white)

		Kind.TYPE_ATTACK:
			# Crisp angled sword + crossguard + impact glint
			draw_line(c + Vector2(-r * 0.78, r * 0.78), c + Vector2(r * 0.84, -r * 0.84), hi, 2.5, true)
			draw_line(c + Vector2(-r * 0.78, r * 0.78), c + Vector2(r * 0.84, -r * 0.84), white, 1.2, true)
			draw_line(c + Vector2(-r * 0.68, r * 0.08), c + Vector2(-r * 0.08, r * 0.68), white, 2.0, true)
			draw_arc(c, r * 0.82, -1.35, -0.20, 10, Color(hi.r, hi.g, hi.b, 0.80), 1.5, true)

		Kind.TYPE_TECHNIQUE:
			# Tactical arcane astrolabe: ring + 4-point compass diamond
			draw_arc(c, r * 0.76, 0.0, TAU, 18, Color(col.r, col.g, col.b, 0.75), 1.4, true)
			var d1 := PackedVector2Array([
				c + Vector2(0.0, -r * 0.98),
				c + Vector2(r * 0.26, 0.0),
				c + Vector2(0.0, r * 0.98),
				c + Vector2(-r * 0.26, 0.0),
			])
			var d2 := PackedVector2Array([
				c + Vector2(-r * 0.98, 0.0),
				c + Vector2(0.0, -r * 0.26),
				c + Vector2(r * 0.98, 0.0),
				c + Vector2(0.0, r * 0.26),
			])
			draw_colored_polygon(d1, hi)
			draw_colored_polygon(d2, hi)
			draw_circle(c, maxf(1.4, r * 0.24), white)

		Kind.STAT_GUARD, Kind.TYPE_COUNTER:
			var sh := PackedVector2Array([
				c + Vector2(0.0, -r * 0.92),
				c + Vector2(r * 0.80, -r * 0.48),
				c + Vector2(r * 0.60, r * 0.36),
				c + Vector2(0.0, r * 0.94),
				c + Vector2(-r * 0.60, r * 0.36),
				c + Vector2(-r * 0.80, -r * 0.48),
			])
			draw_colored_polygon(sh, dark)
			sh.append(sh[0])
			draw_polyline(sh, hi, 1.8, true)
			if kind == Kind.TYPE_COUNTER:
				# Parry riposte bolt inside shield
				draw_line(c + Vector2(-r * 0.36, r * 0.22), c + Vector2(r * 0.38, -r * 0.32), white, 1.8, true)
				draw_line(c + Vector2(r * 0.02, -r * 0.32), c + Vector2(r * 0.38, -r * 0.32), white, 1.6, true)
				draw_line(c + Vector2(r * 0.38, 0.04), c + Vector2(r * 0.38, -r * 0.32), white, 1.6, true)
			else:
				draw_line(c + Vector2(0.0, -r * 0.58), c + Vector2(0.0, r * 0.58), white, 1.5, true)

		_:
			# Signature / Wild crowned emblem star
			for i: int in range(4):
				var a: float = float(i) * PI * 0.25
				var rad: float = r * (0.96 if i % 2 == 0 else 0.60)
				draw_line(c - Vector2(cos(a), sin(a)) * rad, c + Vector2(cos(a), sin(a)) * rad, hi, 1.8, true)
			draw_circle(c, r * 0.36, hi)
			draw_circle(c, maxf(1.4, r * 0.20), white)
