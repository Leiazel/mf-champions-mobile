class_name OffscreenIndicators
extends Node2D

## Lightweight zero-allocation screen-edge directional indicator overlay (Node2D inside HUD CanvasLayer).
## Shows arrows along viewport margins pointing to offscreen teammates (when in possession) or an offscreen ball.
## Uses quantized hashing to skip redraws whenever all tracked actors are onscreen or unchanged.

const EDGE_MARGIN_X: float = 34.0
const EDGE_MARGIN_TOP: float = 78.0
const EDGE_MARGIN_BOTTOM: float = 104.0

var _arrow_positions: PackedVector2Array = PackedVector2Array()
var _arrow_dirs: PackedVector2Array = PackedVector2Array()
var _arrow_is_ball: PackedByteArray = PackedByteArray()
var _arrow_count: int = 0
var _team_color: Color = Color(0.98, 0.80, 0.15)
var _last_hash: int = 0

func update_indicators(
	players: Array,
	ball: Node2D,
	canvas_xform: Transform2D,
	vp_size: Vector2,
	home_col: Color,
	user_has_ball: bool
) -> void:
	if vp_size.x <= 60.0 or vp_size.y <= 60.0:
		return

	var cap: int = players.size() + 1
	if _arrow_positions.size() < cap:
		_arrow_positions.resize(cap)
		_arrow_dirs.resize(cap)
		_arrow_is_ball.resize(cap)

	var screen_rect := Rect2(Vector2(12.0, 12.0), vp_size - Vector2(24.0, 24.0))
	var center := vp_size * 0.5
	var write_idx: int = 0
	var state_hash: int = home_col.to_rgba32()

	if is_instance_valid(ball):
		var b_scr := canvas_xform * ball.global_position
		if not screen_rect.has_point(b_scr):
			var clamped := _clamp_to_edge(center, b_scr, vp_size)
			var dir := (b_scr - center).normalized()
			_arrow_positions[write_idx] = clamped
			_arrow_dirs[write_idx] = dir
			_arrow_is_ball[write_idx] = 1
			state_hash = (state_hash * 31) ^ int(clamped.x * 0.5) ^ (int(clamped.y * 0.5) << 11) ^ 1
			write_idx += 1

	if user_has_ball:
		for node in players:
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if str(node.get("team_id")) != "team_user":
				continue
			if bool(node.get("is_user_controlled")) or node.is_in_group("goalkeepers"):
				continue
			var p_scr := canvas_xform * (node as Node2D).global_position
			if screen_rect.has_point(p_scr):
				continue
			var clamped := _clamp_to_edge(center, p_scr, vp_size)
			var dir := (p_scr - center).normalized()
			_arrow_positions[write_idx] = clamped
			_arrow_dirs[write_idx] = dir
			_arrow_is_ball[write_idx] = 0
			state_hash = (state_hash * 31) ^ int(clamped.x * 0.5) ^ (int(clamped.y * 0.5) << 11)
			write_idx += 1

	_arrow_count = write_idx
	_team_color = home_col
	state_hash = (state_hash * 31) ^ _arrow_count

	if state_hash != _last_hash:
		_last_hash = state_hash
		queue_redraw()

func get_active_indicator_count() -> int:
	return _arrow_count

func _clamp_to_edge(center: Vector2, screen_pos: Vector2, vp_size: Vector2) -> Vector2:
	var delta := screen_pos - center
	if delta.length_squared() < 0.001:
		return center
	var min_x := EDGE_MARGIN_X
	var max_x := vp_size.x - EDGE_MARGIN_X
	var min_y := EDGE_MARGIN_TOP
	var max_y := vp_size.y - EDGE_MARGIN_BOTTOM

	var t_x := INF
	if delta.x > 0.001:
		t_x = (max_x - center.x) / delta.x
	elif delta.x < -0.001:
		t_x = (min_x - center.x) / delta.x

	var t_y := INF
	if delta.y > 0.001:
		t_y = (max_y - center.y) / delta.y
	elif delta.y < -0.001:
		t_y = (min_y - center.y) / delta.y

	var t := minf(t_x, t_y)
	var edge_pt := center + delta * t
	return Vector2(clampf(edge_pt.x, min_x, max_x), clampf(edge_pt.y, min_y, max_y))

func _draw() -> void:
	if _arrow_count <= 0:
		return
	for i in range(_arrow_count):
		var pos := _arrow_positions[i]
		var dir := _arrow_dirs[i]
		var perp := dir.orthogonal()
		var is_ball := _arrow_is_ball[i] != 0
		var sz := 11.0 if is_ball else 9.0
		var tip := pos + dir * sz
		var left := pos - dir * (sz * 0.65) + perp * (sz * 0.72)
		var right := pos - dir * (sz * 0.65) - perp * (sz * 0.72)
		var tri := PackedVector2Array([tip, left, right])
		var fill := Color(1.0, 0.94, 0.35, 0.96) if is_ball else Color(_team_color.r, _team_color.g, _team_color.b, 0.90)
		draw_colored_polygon(tri, fill)
		draw_polyline(PackedVector2Array([tip, left, right, tip]), Color(0.10, 0.05, 0.05, 0.92), 1.8)
