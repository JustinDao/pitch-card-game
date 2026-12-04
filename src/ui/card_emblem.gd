class_name CardEmblem
extends Control
## Procedural crisp vector art plate for CardWidget.
## Combines a Syndicate Style crest with a card-specific weapon/technique silhouette.

enum Motif {
	GAUNTLET_FIST,
	LIGHTNING_COIL,
	MONOBLADE_SLASH,
	ALCHEMICAL_FLASK,
	AEGIS_SHIELD,
	SHADOW_CLOAK,
	PLASMA_CANNON,
	SHATTER_BREAKER,
	NEURAL_EYE_DRAW,
	MEDKIT_CROSS,
	EMP_WAVE,
}

var card_def: CardDef
var overclock_stacks: int = 0


func setup(p_def: CardDef, p_overclock: int = 0, p_height: float = 56.0) -> void:
	card_def = p_def
	overclock_stacks = p_overclock
	custom_minimum_size = Vector2(0.0, p_height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	queue_redraw()


func _pick_motif(def: CardDef) -> Motif:
	if def == null:
		return Motif.GAUNTLET_FIST
	var cid: String = String(def.id)
	if cid == "stitched_medkit":
		return Motif.MEDKIT_CROSS
	if cid == "emp_scrambler" or cid == "nerve_strike":
		return Motif.EMP_WAVE
	if cid in ["reactor_vent", "neural_tap", "shimmer_burst", "ring_control", "smuggler_cache"]:
		return Motif.NEURAL_EYE_DRAW
	if cid in ["smoke_screen", "mirage_riposte", "shadow_step", "shadow_feint"]:
		return Motif.SHADOW_CLOAK
	if cid in ["iron_stance", "prism_barrier", "kinetic_brace", "scrap_buckler", "counter_grapple", "static_recoil"]:
		return Motif.AEGIS_SHIELD
	if cid in ["volatile_flask", "chem_injector", "catalyst_surge", "acid_arc", "toxin_surge", "neuro_solvent", "venomed_twin_cut"]:
		return Motif.ALCHEMICAL_FLASK
	if cid in ["spark_bolt", "arc_capacitor", "coil_overcharge", "volt_uppercut", "surge_cell"]:
		return Motif.LIGHTNING_COIL
	if cid in ["core_slam", "overdrive_meteor", "plasma_barrage", "singularity_cannon", "aether_siphon", "unstable_core"]:
		return Motif.PLASMA_CANNON
	if cid in ["guard_breaker", "blackout_slam", "pit_clinch", "concussive_hook", "vendetta_lariat"]:
		return Motif.SHATTER_BREAKER
	if cid in ["monowire_slash", "quickdraw_lunge", "throat_seeker", "execution_wire", "ambush_garrote", "mercenary_cleaver", "cheap_shot"]:
		return Motif.MONOBLADE_SLASH
	return Motif.GAUNTLET_FIST


func _draw() -> void:
	if card_def == null or size.x < 4.0 or size.y < 4.0:
		return
	var rect := Rect2(Vector2.ZERO, size)
	var c: Vector2 = rect.size * 0.5
	var style_col: Color = DuelTypes.style_color(card_def.style)
	var bright: Color = style_col.lightened(0.38)
	var deep_bg: Color = Color("#0b101b")

	# 1. Framed dark art plate + soft style radial glow
	draw_rect(rect, deep_bg, true)
	var max_r: float = minf(rect.size.x, rect.size.y) * 0.52
	draw_circle(c, max_r * 1.15, Color(style_col.r, style_col.g, style_col.b, 0.10))
	draw_circle(c, max_r * 0.75, Color(style_col.r, style_col.g, style_col.b, 0.16))

	# 2. Syndicate background geometry
	_draw_style_crest(c, max_r, style_col)

	# 3. Overclock golden halo when upgraded
	if overclock_stacks > 0:
		var gold := Color(1.0, 0.78, 0.20, 0.45 + 0.18 * float(overclock_stacks))
		draw_arc(c, max_r * 0.94, 0.0, TAU, 32, gold, 1.8, true)

	# 4. Foreground card motif
	var motif: Motif = _pick_motif(card_def)
	_draw_motif(motif, c, max_r * 0.82, style_col, bright)

	# 5. Crisp inner bevel border
	draw_rect(rect.grow(-0.5), Color(style_col.r, style_col.g, style_col.b, 0.42), false, 1.2)


func _draw_style_crest(c: Vector2, r: float, col: Color) -> void:
	var faint := Color(col.r, col.g, col.b, 0.26)
	match card_def.style:
		DuelTypes.Style.HEX:
			draw_arc(c, r * 0.88, 0.0, TAU, 28, faint, 1.2, true)
			for i: int in range(6):
				var a: float = float(i) * PI / 3.0
				var p1: Vector2 = c + Vector2(cos(a), sin(a)) * (r * 0.72)
				var p2: Vector2 = c + Vector2(cos(a), sin(a)) * (r * 1.02)
				draw_line(p1, p2, faint, 1.4, true)
		DuelTypes.Style.BRAWL:
			var pts := PackedVector2Array()
			for i: int in range(8):
				var a: float = float(i) * PI / 4.0 + PI / 8.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r * 0.92))
			pts.append(pts[0])
			draw_polyline(pts, faint, 1.4, true)
		DuelTypes.Style.SHADOW:
			draw_arc(c + Vector2(-3.0, 0.0), r * 0.86, -PI * 0.7, PI * 0.7, 20, faint, 1.6, true)
			draw_line(c + Vector2(-r * 1.25, 0.0), c + Vector2(r * 1.25, 0.0), Color(col.r, col.g, col.b, 0.14), 1.0)
		DuelTypes.Style.CHEM:
			var dia := PackedVector2Array([
				c + Vector2(0.0, -r * 0.95),
				c + Vector2(r * 1.15, 0.0),
				c + Vector2(0.0, r * 0.95),
				c + Vector2(-r * 1.15, 0.0),
				c + Vector2(0.0, -r * 0.95),
			])
			draw_polyline(dia, faint, 1.3, true)
		_:
			# Common industrial corner brackets + gear ring
			draw_arc(c, r * 0.82, 0.0, TAU, 24, faint, 1.2, true)
			for i: int in range(8):
				var a: float = float(i) * PI / 4.0
				draw_circle(c + Vector2(cos(a), sin(a)) * (r * 0.82), 2.0, faint)


func _draw_motif(m: Motif, c: Vector2, r: float, col: Color, hi: Color) -> void:
	var core_white := Color(0.96, 0.98, 1.0, 0.92)
	match m:
		Motif.GAUNTLET_FIST:
			var fist := PackedVector2Array([
				c + Vector2(-r * 0.65, -r * 0.15),
				c + Vector2(-r * 0.35, -r * 0.62),
				c + Vector2(r * 0.45, -r * 0.55),
				c + Vector2(r * 0.72, -r * 0.05),
				c + Vector2(r * 0.42, r * 0.58),
				c + Vector2(-r * 0.52, r * 0.52),
			])
			draw_colored_polygon(fist, col.darkened(0.25))
			fist.append(fist[0])
			draw_polyline(fist, hi, 2.0, true)
			# Knuckle plates + impact shock arcs
			for k: int in range(-1, 2):
				draw_circle(c + Vector2(float(k) * r * 0.25, -r * 0.22), 2.4, core_white)
			draw_arc(c + Vector2(r * 0.2, 0.0), r * 0.88, -0.75, 0.75, 14, hi, 2.0, true)

		Motif.LIGHTNING_COIL:
			var bolt_top := PackedVector2Array([
				c + Vector2(r * 0.22, -r * 0.95),
				c + Vector2(-r * 0.48, r * 0.05),
				c + Vector2(r * 0.06, r * 0.05),
			])
			var bolt_bot := PackedVector2Array([
				c + Vector2(-r * 0.06, -r * 0.05),
				c + Vector2(r * 0.48, -r * 0.05),
				c + Vector2(-r * 0.22, r * 0.95),
			])
			draw_colored_polygon(bolt_top, hi)
			draw_colored_polygon(bolt_bot, hi)
			draw_line(c + Vector2(r * 0.22, -r * 0.95), c + Vector2(-r * 0.48, r * 0.05), core_white, 1.6, true)
			draw_line(c + Vector2(r * 0.48, -r * 0.05), c + Vector2(-r * 0.22, r * 0.95), core_white, 1.6, true)
			draw_line(c + Vector2(-r * 0.85, -r * 0.55), c + Vector2(-r * 0.85, r * 0.55), col, 2.5, true)
			draw_line(c + Vector2(r * 0.85, -r * 0.55), c + Vector2(r * 0.85, r * 0.55), col, 2.5, true)

		Motif.MONOBLADE_SLASH:
			var blade := PackedVector2Array([
				c + Vector2(-r * 1.15, r * 0.72),
				c + Vector2(r * 0.65, -r * 0.68),
				c + Vector2(r * 1.18, -r * 0.78),
				c + Vector2(-r * 0.55, r * 0.78),
			])
			draw_colored_polygon(blade, hi)
			draw_line(c + Vector2(-r * 1.15, r * 0.72), c + Vector2(r * 1.18, -r * 0.78), core_white, 2.0, true)
			draw_arc(c, r * 0.92, -2.5, -0.4, 18, Color(hi.r, hi.g, hi.b, 0.75), 2.0, true)
			draw_circle(c + Vector2(r * 0.35, -r * 0.35), 3.0, core_white)

		Motif.ALCHEMICAL_FLASK:
			draw_circle(c + Vector2(0.0, r * 0.22), r * 0.62, col.darkened(0.35))
			draw_arc(c + Vector2(0.0, r * 0.22), r * 0.62, 0.15, PI - 0.15, 18, hi, 3.2, true)
			draw_arc(c + Vector2(0.0, r * 0.22), r * 0.62, 0.0, TAU, 22, core_white, 1.6, true)
			draw_rect(Rect2(c + Vector2(-r * 0.20, -r * 0.82), Vector2(r * 0.40, r * 0.46)), col.darkened(0.2), true)
			draw_rect(Rect2(c + Vector2(-r * 0.20, -r * 0.82), Vector2(r * 0.40, r * 0.46)), core_white, false, 1.5)
			draw_circle(c + Vector2(-r * 0.15, r * 0.25), 2.5, core_white)
			draw_circle(c + Vector2(r * 0.18, r * 0.05), 2.0, hi)

		Motif.AEGIS_SHIELD:
			var sh := PackedVector2Array([
				c + Vector2(0.0, -r * 0.92),
				c + Vector2(r * 0.78, -r * 0.52),
				c + Vector2(r * 0.62, r * 0.32),
				c + Vector2(0.0, r * 0.95),
				c + Vector2(-r * 0.62, r * 0.32),
				c + Vector2(-r * 0.78, -r * 0.52),
			])
			draw_colored_polygon(sh, col.darkened(0.3))
			sh.append(sh[0])
			draw_polyline(sh, hi, 2.2, true)
			draw_line(c + Vector2(0.0, -r * 0.68), c + Vector2(0.0, r * 0.68), core_white, 1.6, true)
			if card_def.has_chamber_counter():
				draw_line(c + Vector2(-r * 0.95, 0.0), c + Vector2(-r * 0.65, 0.0), core_white, 2.2, true)
				draw_line(c + Vector2(r * 0.65, 0.0), c + Vector2(r * 0.95, 0.0), core_white, 2.2, true)

		Motif.SHADOW_CLOAK:
			for sgn: float in [-1.0, 1.0]:
				var wing := PackedVector2Array([
					c + Vector2(0.0, -r * 0.78),
					c + Vector2(sgn * r * 0.92, -r * 0.12),
					c + Vector2(sgn * r * 0.38, r * 0.82),
					c + Vector2(0.0, r * 0.25),
				])
				draw_colored_polygon(wing, col.darkened(0.22 if sgn < 0.0 else 0.42))
				wing.append(wing[0])
				draw_polyline(wing, hi, 1.6, true)
			draw_circle(c + Vector2(0.0, -r * 0.15), 3.2, core_white)

		Motif.PLASMA_CANNON:
			draw_circle(c, r * 0.42, hi)
			draw_circle(c, r * 0.22, core_white)
			draw_arc(c, r * 0.72, 0.3, 2.7, 16, hi, 2.0, true)
			draw_arc(c, r * 0.72, 3.44, 5.84, 16, hi, 2.0, true)
			for i: int in range(4):
				var a: float = float(i) * PI * 0.5 + PI * 0.25
				draw_line(c + Vector2(cos(a), sin(a)) * (r * 0.48), c + Vector2(cos(a), sin(a)) * (r * 1.08), core_white, 1.8, true)

		Motif.SHATTER_BREAKER:
			var wedge := PackedVector2Array([
				c + Vector2(0.0, r * 0.88),
				c + Vector2(-r * 0.48, -r * 0.82),
				c + Vector2(r * 0.48, -r * 0.82),
			])
			draw_colored_polygon(wedge, hi)
			draw_line(c + Vector2(-r * 0.95, r * 0.15), c + Vector2(-r * 0.35, r * 0.45), core_white, 2.2, true)
			draw_line(c + Vector2(r * 0.95, r * 0.15), c + Vector2(r * 0.35, r * 0.45), core_white, 2.2, true)

		Motif.NEURAL_EYE_DRAW:
			draw_arc(c + Vector2(0.0, r * 0.35), r * 0.95, -PI * 0.78, -PI * 0.22, 18, hi, 2.0, true)
			draw_arc(c + Vector2(0.0, -r * 0.35), r * 0.95, PI * 0.22, PI * 0.78, 18, hi, 2.0, true)
			draw_circle(c, r * 0.32, hi)
			draw_circle(c, r * 0.14, core_white)

		Motif.MEDKIT_CROSS:
			var w: float = r * 0.34
			var l: float = r * 0.82
			draw_rect(Rect2(c - Vector2(w * 0.5, l), Vector2(w, l * 2.0)), hi, true)
			draw_rect(Rect2(c - Vector2(l, w * 0.5), Vector2(l * 2.0, w)), hi, true)
			draw_rect(Rect2(c - Vector2(w * 0.35, w * 0.35), Vector2(w * 0.7, w * 0.7)), core_white, true)

		Motif.EMP_WAVE:
			draw_circle(c, r * 0.18, core_white)
			draw_arc(c, r * 0.48, -2.4, -0.7, 14, hi, 2.0, true)
			draw_arc(c, r * 0.48, 0.7, 2.4, 14, hi, 2.0, true)
			draw_arc(c, r * 0.82, -2.5, -0.6, 16, col, 1.8, true)
			draw_arc(c, r * 0.82, 0.6, 2.5, 16, col, 1.8, true)
