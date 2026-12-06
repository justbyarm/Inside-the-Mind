extends "res://scripts/closing_room.gd"

const NAMES := ["Взгляд зала","След Цепного","Весельчак","Неотвеченный звонок","Двойник Андрея"]
const ADVICE := [
	"Взгляд зала. Уходи с линии выстрела. После залпа бей по красному глазу.",
	"След Цепного. Пёс бросается туда, где услышал шаги. Уйди вбок, затем контратакуй.",
	"Весельчак. Он бегает по комнате и бросает звёзды. Уклоняйся от веера снарядов.",
	"Неотвеченный звонок. Перепрыгни расширяющуюся волну и ударь по сгустку.",
	"Двойник. Уклонись от броска и его ответного выстрела. Бей, когда он остановится.",
]
const CUES := ["spot_alarm","chain_yank","smeshok","phone_ring","heartbeat"]
const BEDS := ["amb_theater","amb_village","amb_circus","amb_anna_pursuit","amb_final"]
const ENTRIES := ["applause","growl_big","laugh","anna_piano","whisper"]
const ATTACKS := ["vortex","bark2","shell_break","phone_ring","dive"]
const COLORS := [Color("#ebd084"),Color("#c04c41"),Color("#df59a3"),Color("#729bd3"),Color("#f4414a")]
const CENTER := Vector3(0,0,-0.5)

class FearTarget extends StaticBody3D:
	signal struck
	func on_telepathy_hit(_shot: Node) -> void:
		struck.emit()

var hero: Player
var phase := -1
var hits := 0
var timer := 0.0
var cycle := 0
var fighting := false
var fear := 100.0
var boss_title := ""
var boss: Node3D
var figure: CharacterBody3D
var dog_model: ShadowDog
var projectiles: Array[CharacterBody3D] = []
var wave: MeshInstance3D
var wave_radius := 0.0
var wave_hit := false
var attack_origin := Vector3.ZERO
var aimed_position := Vector3.ZERO
var contact_done := false
var fired := false
var attack_dir := Vector3.ZERO
const BOLT_SPEED := 10.0
var target: FearTarget
var marks: Array[MeshInstance3D] = []
var warning := false

func _ready() -> void:
	room(Color("#343a48"),Color("#aebce0"))
	ambient_loop = "amb_final"
	furnishing(Vector3(9.8,0.02,9.3),Vector3(0,0.012,-0.2),"carpet","#452e40")
	furnishing(Vector3(3.2,0.85,0.8),Vector3(4.5,0.425,5.7),"wood","#503b32",true)
	furnishing(Vector3(0.35,0.09,0.22),Vector3(4.5,0.9,5.7),"wood","#17191f")
	shelves(Vector3(-4.8,0,-6.45),"#40302f")
	shelves(Vector3(4.8,0,-6.45),"#40302f")
	for side in [-1,1]:
		furnishing(Vector3(0.45,0.45,2.4),Vector3(side*6.4,0.28,1),"velvet","#4d394e",true)
		lamp_at(Vector3(side*5.8,2.1,1),Color("#ffc58e"),1.75,6)
		furnishing(Vector3(0.09,2,1.3),Vector3(side*6.8,2.1,-2),"gold","#a88a6d")
		furnishing(Vector3(0.07,1.82,1.12),Vector3(side*6.74,2.1,-2),"plaster","#4f5c73")
	station(Vector3(4.5,0,4.7),"Ответить Вере Николаевне",_call)

func on_player_ready(player: Player) -> void:
	hero = player
	line("Андрей","На стекле остались их следы. Вижу жёлтый глаз, цепь, огни шатра. Слышу телефон Анны. А за всем этим моё отражение. Оно сидит в моём кресле и ждёт, когда я наконец останусь один.",_next_phase)

func _next_phase() -> void:
	_clear_marks()
	_clear_attacks()
	if is_instance_valid(target):
		target.queue_free()
		target = null
	if is_instance_valid(figure):
		figure.queue_free()
	if phase >= 0:
		Sfx.set_loop(BEDS[phase],-80)
	else:
		Sfx.set_loop("amb_final",-80)
	phase += 1
	if phase == NAMES.size():
		fighting = false
		Sfx.stop_effects()
		Sfx.set_loop("amb_epilogue",-17)
		Sfx.set_loop("score_final",-25)
		Sfx.play_at("vera_call",Vector3(4.5,0.9,5.7),self,0)
		guide(0,"Бой окончен. На экране телефона имя Веры Николаевны. Ответь у стола справа (E).")
		return
	hits = 0
	timer = 0
	cycle = 0
	fear = 100.0 - phase*20.0
	boss_title = NAMES[phase] + "  •  " + str(phase+1) + "/5"
	boss = self
	fighting = true
	env.ambient_light_color = COLORS[phase].lerp(Color.WHITE,0.56)
	_build_fear()
	set_objective(ADVICE[phase])
	Sfx.set_loop(BEDS[phase],-16)
	Sfx.play_at(ENTRIES[phase],figure.position+Vector3.UP,figure,-6,0.06)

func _build_fear() -> void:
	figure = actor_body(Vector3(0,0,-3.35),0.45)
	dog_model = null
	match phase:
		0:
			var eye := SphereMesh.new()
			eye.radius = 0.8
			eye.height = 1.6
			Build.mesh(figure,eye,Vector3(0,1.7,0),Build.glow_mat(COLORS[0],1.4)).scale = Vector3(1.7,0.64,0.55)
			Build.mesh(figure,eye,Vector3(0,1.7,0.47),Build.mat(Color.BLACK)).scale = Vector3(0.35,0.58,0.15)
		1:
			var dog := ShadowDog.new()
			dog.mode = ShadowDog.Mode.CALM
			dog.size = 1.7
			figure.add_child(dog)
			dog.rotation.y = 0
			dog.process_mode = Node.PROCESS_MODE_DISABLED
			var dog_hitbox := dog._hit_shape
			dog_hitbox.collision_layer = 0
			dog_model = dog
			for i in 7:
				var link := TorusMesh.new()
				link.inner_radius = 0.09
				link.outer_radius = 0.145
				Build.mesh(figure,link,Vector3(-1.6+i*0.23,0.28+i*0.1,0),Build.surface("gold",Color("#7a6252"))).rotation.z = i*PI/2
		2:
			var clown := Build.humanoid(figure,Vector3.ZERO,{"model":"male","skin":Color("#eee0d5"),"hair":Color("#ac5033"),"jacket":Color("#932749"),"trousers":Color("#352940"),"shirt":Color("#dec185")},2.12)
			figure.set_meta("human",clown.get_node_or_null("Model"))
		3:
			Build.box(figure,Vector3(0.8,1.2,0.48),Vector3(0,0.6,0),Color("#584359"),false)
			Build.box(figure,Vector3(0.65,0.14,0.35),Vector3(0,1.28,0),Color("#221d27"),false)
		4:
			var twin := Build.humanoid(figure,Vector3.ZERO,{"model":"male","hair_style":"short","skin":Color("#b69c9e"),"hair":Color("#211b20"),"jacket":Color("#262832"),"shirt":Color("#71505e"),"trousers":Color("#191c24")},1.87)
			figure.set_meta("human",twin.get_node_or_null("Model"))

func _physics_process(delta: float) -> void:
	if not fighting or not is_instance_valid(hero) or not hero.controls_enabled:
		return
	timer += delta
	_move_projectiles(delta)
	_move_wave(delta)
	if timer < 1:
		if phase in [0,2,4]:
			var sweep := Vector3(3.2*sin(cycle*1.9+timer*1.4),0,-3.4+cos(timer*1.9))
			move_actor(figure,sweep,3.8,delta)
	elif not warning and not fired:
		_warn()
	elif not fired and timer >= 2.15:
		fired = true
		_clear_marks()
		_resolve_attack()
	if fired and timer < 3.2 and phase in [1,4]:
		var remaining := aimed_position-figure.position
		remaining.y = 0
		if remaining.dot(attack_dir)>0.18:
			move_actor(figure,aimed_position,10.5 if phase == 1 else 8.5,delta)
		if not contact_done and hero.position.distance_to(figure.position)<1.32:
			contact_done = true
			impact(hero,figure.position-attack_dir*0.7,25)
		if phase == 4 and timer >= 2.75 and not warning:
			warning = true
			_launch_bolt(figure.position+Vector3.UP*1.12,hero.position+Vector3.UP*0.9,0)
	if dog_model:
		dog_model._t += delta
		dog_model._animate(delta,figure.get_real_velocity().length() if fired and timer<3.2 else 0.0)
	if fired and timer >= 3.2 and not is_instance_valid(target):
		move_actor(figure,figure.position,0,delta)
		_open_target()
	if timer >= 6.1:
		if is_instance_valid(target):
			target.queue_free()
			target = null
		timer = 0
		cycle += 1
		warning = false
		fired = false
		contact_done = false

func _warn() -> void:
	warning = true
	Sfx.play_at(CUES[phase],figure.position+Vector3.UP,figure,-5,0.06)
	attack_origin = figure.position+Vector3.UP*1.12
	aimed_position = hero.position
	aimed_position.y = 0
	attack_dir = figure.position.direction_to(aimed_position)
	figure.rotation.y = atan2(-attack_dir.x,-attack_dir.z)
	move_actor(figure,figure.position,0,0.016)
	var length := clampf(figure.position.distance_to(aimed_position),0.3,14)
	if phase in [1,4]:
		var marker_pos := figure.position.lerp(aimed_position,0.5)+Vector3.UP*0.032
		_mark(marker_pos,Vector2(1.6,length),false)
		marks.back().rotation.y = figure.rotation.y
	elif phase == 3:
		_mark(figure.position+Vector3.UP*0.035,Vector2(1.2,1.2),true)

func _launch_bolt(origin: Vector3, destination: Vector3, angle: float) -> void:
	var bolt := CharacterBody3D.new()
	bolt.position = origin
	bolt.collision_layer = 0
	bolt.collision_mask = 1 | 2
	var hitbox := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.22
	hitbox.shape = shape
	bolt.add_child(hitbox)
	var orb := SphereMesh.new()
	orb.radius = 0.24
	orb.height = 0.48
	Build.mesh(bolt,orb,Vector3.ZERO,Build.glow_mat(COLORS[phase],3))
	bolt.velocity = origin.direction_to(destination).rotated(Vector3.UP,angle)*BOLT_SPEED
	bolt.set_meta("life",2.5)
	add_child(bolt)
	projectiles.append(bolt)

func _move_projectiles(delta: float) -> void:
	for i in range(projectiles.size()-1,-1,-1):
		var bolt := projectiles[i]
		var hit := bolt.move_and_collide(bolt.velocity*delta)
		var life: float = bolt.get_meta("life")-delta
		if hit or life <= 0:
			if hit and hit.get_collider() == hero:
				impact(hero,bolt.position-bolt.velocity.normalized(),17)
			bolt.queue_free()
			projectiles.remove_at(i)
		else:
			bolt.set_meta("life",life)

func _move_wave(delta: float) -> void:
	if not is_instance_valid(wave):
		return
	wave_radius += delta*5.7
	wave.scale = Vector3(wave_radius,0.24,wave_radius)
	var range_to_wave := Vector2(hero.position.x-wave.position.x,hero.position.z-wave.position.z).length()
	if not wave_hit and absf(range_to_wave-wave_radius)<0.48 and hero.position.y<0.7:
		wave_hit = true
		impact(hero,wave.position,22)
	if wave_radius >= 12:
		wave.queue_free()
		wave = null

func _clear_attacks() -> void:
	for bolt in projectiles:
		bolt.queue_free()
	projectiles.clear()
	if is_instance_valid(wave):
		wave.queue_free()
		wave = null
	warning = false
	fired = false
	contact_done = false

func _mark(pos: Vector3, size: Vector2, round_shape: bool) -> void:
	var shape: Mesh
	if round_shape:
		var disk := CylinderMesh.new()
		disk.height = 0.015
		disk.top_radius = 0.5
		disk.bottom_radius = 0.5
		shape = disk
	else:
		var band := BoxMesh.new()
		band.size = Vector3(1,0.014,1)
		shape = band
	var marker := Build.mesh(self,shape,pos,Build.glow_mat(COLORS[phase],0.65))
	marker.scale = Vector3(size.x,1,size.y)
	marker.set_meta("round_shape",round_shape)
	marks.append(marker)

func _resolve_attack() -> void:
	warning = false
	Sfx.play_at(ATTACKS[phase],figure.position+Vector3.UP,figure,-3,0.08)
	match phase:
		0:
			_launch_bolt(attack_origin,aimed_position+Vector3.UP*0.9,0)
		2:
			for angle in [-0.31,0.0,0.31]:
				_launch_bolt(attack_origin,aimed_position+Vector3.UP*0.95,angle)
		3:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.94
			ring.outer_radius = 1.06
			wave = Build.mesh(self,ring,figure.position+Vector3.UP*0.19,Build.glow_mat(COLORS[phase],2.2))
			wave_radius = 0.4
			wave_hit = false

func _clear_marks() -> void:
	for marker in marks:
		marker.queue_free()
	marks.clear()

func _open_target() -> void:
	target = FearTarget.new()
	target.collision_layer = 4
	target.collision_mask = 0
	target.position = figure.position+Vector3.UP*1.62+figure.position.direction_to(hero.position)*0.65
	add_child(target)
	target.add_to_group("telepathy_targets")
	var ball := SphereMesh.new()
	ball.radius = 0.36
	ball.height = 0.72
	Build.mesh(target,ball,Vector3.ZERO,Build.glow_mat(Game.RED,3.5))
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.53
	collider.shape = shape
	target.add_child(collider)
	target.struck.connect(_hit)

func _hit() -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	hits += 1
	fear = maxf(0,fear-10)
	Sfx.play("boss_hit",-5)
	if hits == 2:
		# Смену тел выполняем вне обработки попадания снаряда.
		fighting = false
		_next_phase.call_deferred()

func _call() -> void:
	request_choice.emit("Вера Николаевна","Андрей? Это Вера. Ты ещё в кабинете?",["Мне страшно. Вера, можно я приеду?","Я не знаю. Можешь побыть со мной, пока я разбираюсь?"],_answer)

func _answer(choice: int) -> void:
	request_dialogue.emit([
		{"name":"Вера Николаевна","text":"Приезжай. Я поставлю чайник." if choice == 0 else "Могу. Я уже у подъезда. Спускайся, если хочешь."},
		{"name":"Андрей","text":"В пятницу я сяду в третий ряд. В субботу зайду к Глебу за кофе. А сегодня впервые выйду из кабинета, пока снаружи ещё светло."},
	],_end_story)

func _end_story() -> void:
	Game.flags["session5_done"] = true
	Game.complete_session(5)
	request_transition.emit("end")
