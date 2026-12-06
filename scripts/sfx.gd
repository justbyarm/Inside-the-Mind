extends Node
## Звук (автозагрузка «Sfx»): короткие эффекты, 3D-звуки и фоновые петли.

const LOOPS := ["amb_theater", "amb_office", "amb_village", "whisper", "heartbeat", "spot_hum", "tk_loop", "amb_circus", "amb_anna", "amb_anna_pursuit", "amb_final", "amb_epilogue", "score_theater", "score_village", "score_circus", "score_anna", "score_final"]

var _streams := {}
var _loops := {}       # имя -> AudioStreamPlayer
var _targets := {}     # имя -> целевая громкость (дБ), -80 = выключено
var _pool: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for n in LOOPS:
		var lp := AudioStreamPlayer.new()
		lp.stream = _stream(n)
		lp.volume_db = -80.0
		add_child(lp)
		_loops[n] = lp
		_targets[n] = -80.0


func _stream(n: String) -> AudioStream:
	if _streams.has(n):
		return _streams[n]
	var path := "res://audio/%s.wav" % n
	var s: AudioStream = null
	# Сначала читаем WAV прямо с диска: так всегда звучит последняя версия файла,
	# даже если редактор ещё не переимпортировал его. Импорт — запасной путь.
	if FileAccess.file_exists(path):
		s = AudioStreamWAV.load_from_file(path)
	if s == null and ResourceLoader.exists(path):
		s = load(path)
	if s is AudioStreamWAV and n in LOOPS:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_streams[n] = s
	return s


## Короткий звук без положения в пространстве.
func play(n: String, volume_db := 0.0, pitch_jitter := 0.0) -> void:
	var p: AudioStreamPlayer = null
	for c in _pool:
		if not c.playing:
			p = c
			break
	if p == null:
		p = _pool[0]
	p.stream = _stream(n)
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## Звук в точке 3D-мира (слышно, откуда он идёт).
func play_at(n: String, pos: Vector3, parent: Node, volume_db := 0.0, pitch_jitter := 0.0) -> AudioStreamPlayer3D:
	if parent == null or not parent.is_inside_tree():
		play(n, volume_db, pitch_jitter)
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(n)
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


## Плавно включить/выключить фоновую петлю. volume_db = -80 выключает.
func set_loop(n: String, volume_db: float) -> void:
	if not _loops.has(n):
		return
	_targets[n] = volume_db
	var lp: AudioStreamPlayer = _loops[n]
	if volume_db > -79.0 and not lp.playing:
		lp.volume_db = -60.0
		lp.play()


func stop_all_loops() -> void:
	for n in _loops:
		_targets[n] = -80.0


func _process(delta: float) -> void:
	for n in _loops:
		var lp: AudioStreamPlayer = _loops[n]
		var target: float = _targets[n]
		lp.volume_db = move_toward(lp.volume_db, target, delta * 40.0)
		if target <= -79.0 and lp.volume_db <= -79.0 and lp.playing:
			lp.stop()


func stop_effects() -> void:
	for effect in _pool:
		effect.stop()
