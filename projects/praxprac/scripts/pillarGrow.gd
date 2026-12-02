extends CharacterBody2D

@onready var pillSpri: Sprite2D = $pillarBaseSprite
@onready var pillCol: CollisionShape2D = $pillarBaseCollide
@export var growth_factor: float = 0.25  # Additive growth per press

var _initial_spri_scale: Vector2
var _initial_col_scale: Vector2
var _scale_ratio: float
var _is_detected: bool = false
var n = -1
@onready var baseCollide = get_node("pillarBaseCollide")
@onready var baseHeight = baseCollide.shape.size.y
@onready var basePos = baseCollide.global_position

func _is_detected_by_player() -> bool:
	# Find the Player node directly (it's nested in the scene tree)
	var player = get_tree().root.find_child("Player", true, false)
	if player and "object_hovering" in player:
		return self in player.object_hovering
	return false

func _physics_process(delta: float) -> void:
	# Update detection status every frame
	_is_detected = _is_detected_by_player()
	
	#Grow pillar logic
	if Input.is_action_just_pressed("grow") and _is_detected:
		var original = get_node("pillarSection")
		var originalDup = original.duplicate()
		originalDup.name = "pillarSection_" + str(n)
		if n < 7:
			n = n + 1
			add_child(originalDup)
			originalDup.position = Vector2(0, (-baseHeight-(baseHeight*n)))
			
	#Shrink pillar logic
	if Input.is_action_just_pressed("shrink") and _is_detected:
		if n > -1:
			var sectionDelete = get_node("pillarSection_" + str(n-1))
			sectionDelete.queue_free()
			n = n - 1
