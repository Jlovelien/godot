extends CharacterBody2D
#LLM included b/c fatigue, apparently lets player.gd refer to this script by type
class_name MirrorMainCB

@onready var mirrorFront: StaticBody2D = $mirrorFront
@onready var mirrorBack: StaticBody2D = $mirrorBack

@export var segment_length: float = 400.0
#Variable used to determine whether mirror is attached to pillar
var is_attached: bool = false

func _physics_process(delta: float) -> void:
	# Turn mirror 90 degrees right / left
	if Input.is_action_just_pressed("rotateRight"):
		rotation_degrees += 90.0
	if Input.is_action_just_pressed("rotateLeft"):
		rotation_degrees -= 90.0
	#Skips gravity if mirror is attached
	if is_attached:
		return
	# Give mirror gravity when floating
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
