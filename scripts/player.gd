# player.gd
extends CharacterBody2D

# "importações"
@onready var skin_ground = $SkinGround
@onready var skin_ceiling = $SkinCeiling
@onready var animacao_lumina = $animacao_lumina
@onready var animacao_umbra = $animacao_umbra

# costantes
const SPEED = 140.0
const JUMP_VELOCITY = 300.0
const KNOCKBACK_FORCE = 300.0
const MAX_HEALTH = 3
const LAYER_DEFAULT  = 1  # porta e outros objetos globais
const LAYER_CENARIO1 = 2
const LAYER_CENARIO2 = 4
const MAX_FLIPS = 2
const ACCELERATION = 900 #	px/s², testando o valor
const FRICTION = 400 # px/s², vai parar em 0,23seg, vou testar esse valor	

@export var max_fall_speed = 300.0

# variáveis que vou usar no meu script
var flips_left: int = MAX_FLIPS: # a cada atribuição, caso o valor mude, mande um sinal
	set(value):
		if value == flips_left:
			return
		flips_left = value
		flips_changed.emit(flips_left)
enum State { GROUND, CEILING }
var state: State = State.GROUND
@export var health: int = MAX_HEALTH
var knockback: Vector2 = Vector2.ZERO
var is_invincible: bool = false
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
signal tomou_dano
signal state_changed(new_state)
signal flips_changed(flips: int)
var qtde_chaves: int = 0
var can_shift = true
var coyote_frames = 6 # colocando 6 frames inicialmente 
var in_coyote = false # Diz se o player está no coyote time ou não
var last_on_surface = false # no último frame, o personagem estava no chão?

func _ready():
	$CoyoteTimer.wait_time = coyote_frames / 60.0
	animacao_umbra.flip_v = true
	_apply_state()

func _unhandled_input(event):
	if event.is_action_pressed("swap") and flips_left > 0: # swap acontecendo no pulo
		_swap()

func _swap():
	flips_left -= 1
	_end_coyote()
	last_on_surface = false
	state = State.CEILING if state == State.GROUND else State.GROUND
	_apply_state()

func _apply_state():
	# Alterna skin
	animacao_lumina.visible = (state == State.GROUND)
	animacao_umbra.visible = (state == State.CEILING)
	if state == State.GROUND:
		collision_layer = LAYER_DEFAULT + LAYER_CENARIO1
		collision_mask = LAYER_DEFAULT + LAYER_CENARIO1  # = 3
	else:
		collision_layer = LAYER_DEFAULT + LAYER_CENARIO2
		collision_mask = LAYER_DEFAULT + LAYER_CENARIO2  # = 5
	state_changed.emit(state)

func _physics_process(delta):
	var on_surface: bool
	var jumping: bool = false
	var jump_dir: float

	# Aplica knockback se houver
	if knockback != Vector2.ZERO:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 800 * delta)

	if state == State.GROUND:
		velocity.y += gravity * delta
		on_surface = is_on_floor()
		jump_dir = -1.0  # pula pra cima
	else:
		velocity.y -= gravity * delta  # gravidade invertida
		on_surface = is_on_ceiling()
		jump_dir = 1.0   # pula pra baixo
	
	# pulo
	if Input.is_action_just_pressed("ui_accept") and (on_surface or in_coyote):
		velocity.y = JUMP_VELOCITY * jump_dir
		jumping = true
		_end_coyote()
	
	# andar horizontalmente
	var dir = Input.get_axis("ui_left", "ui_right")
	if dir != 0:
		var rate = ACCELERATION
		if sign(dir) != sign(velocity.x) and velocity.x != 0:
			rate = FRICTION * 2.0
		velocity.x = move_toward(velocity.x, dir * SPEED, rate * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	
	if jump_dir==-1: # não sei qual é o check do umbra mas vamos fingir que é assim
		if velocity.y < -max_fall_speed:
			velocity.y = -max_fall_speed
	elif velocity.y > max_fall_speed:
		velocity.y = max_fall_speed

	move_and_slide()
	
	# verificação do Coyote Time
	on_surface = is_on_floor() if state == State.GROUND else is_on_ceiling()
	if not on_surface and last_on_surface and not jumping:
		in_coyote = true
		$CoyoteTimer.start()
	elif on_surface:
		_end_coyote()
	
	if on_surface:
		flips_left = MAX_FLIPS # resetando quantidade de flips	
	
	last_on_surface = on_surface	
	
	var animacao = animacao_lumina if state==State.GROUND else animacao_umbra
	_update_animation(animacao)
	
func _end_coyote():
	in_coyote = false
	$CoyoteTimer.stop()

func _update_animation(animated_sprite: AnimatedSprite2D):
	if velocity.x > 0:
		animated_sprite.flip_h = false
	elif velocity.x < 0:
		animated_sprite.flip_h = true
		
	if velocity.y != 0:
		animated_sprite.play("pulando")
	elif velocity.x != 0:
		animated_sprite.play("walk")
		pass
	else:
		animated_sprite.play("idle")
		pass
	
func take_damage(normal: Vector2):
	if is_invincible:
		return
	health -= 1
	tomou_dano.emit()
	if health <= 0: # verificação de morte
		return
	knockback = normal * KNOCKBACK_FORCE
	is_invincible = true
	# Pisca o personagem durante a invencibilidade
	var tween = create_tween().set_loops(4)
	tween.tween_property(self, "modulate:a", 0.2, 0.1)
	tween.tween_property(self, "modulate:a", 1.0, 0.1)
	await get_tree().create_timer(0.4).timeout
	is_invincible = false
	modulate.a = 1.0

func _on_coyote_timer_timeout() -> void:
	print("Coyote")
	in_coyote = false
