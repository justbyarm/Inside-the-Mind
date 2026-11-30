class_name Level
extends Node3D
## Базовый класс уровня: точка появления героя и окружение (свет, туман, эффекты).

signal request_dialogue(lines: Array, on_done: Callable)
signal request_transition(next_level: String)
signal show_message(text: String)
signal request_choice(speaker: String, question: String, options: Array, on_choice: Callable)
signal objective_changed(text: String)

var spawn_position := Vector3.ZERO
var spawn_yaw := 0.0
var env: Environment
var world_env: WorldEnvironment
## Какую фоновую петлю звука включать на уровне.
var ambient_loop := ""
var base_brightness := 1.0


static func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func make_environment(bg: Color, ambient: Color, ambient_energy: float, fog_density: float, volumetric_density := 0.0) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssil_enabled = true
	env.ssil_intensity = 0.6
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.8
	env.fog_enabled = fog_density > 0.0
	env.fog_light_color = bg.lightened(0.05)
	env.fog_density = fog_density
	if is_forward_plus() and volumetric_density > 0.0:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = volumetric_density
		env.volumetric_fog_albedo = Color(0.85, 0.82, 0.9)
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_length = 48.0
		env.volumetric_fog_detail_spread = 1.5
		env.volumetric_fog_ambient_inject = 0.15
		env.fog_density = fog_density * 0.4
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.0
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


## Точка для «нырка» в голову пациента: {"head": Vector3, "face": Vector3 (направление взгляда)}.
func get_dive_point() -> Dictionary:
	return {}


## Откуда камера «влетает» в мир при появлении (пусто — сразу к герою).
func get_arrival_transform() -> Variant:
	return null


var objective := ""


func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


## Вызывается главным скриптом, когда герой появился на уровне.
func on_player_ready(_player: Player) -> void:
	pass


func _process(delta: float) -> void:
	if env == null:
		return
	# Телепатическое зрение: мир темнеет и выцветает.
	var target_b := 0.5 if Game.vision_active else base_brightness
	var target_s := 0.65 if Game.vision_active else 1.0
	env.adjustment_brightness = lerpf(env.adjustment_brightness, target_b, clampf(delta * 8.0, 0.0, 1.0))
	env.adjustment_saturation = lerpf(env.adjustment_saturation, target_s, clampf(delta * 8.0, 0.0, 1.0))
