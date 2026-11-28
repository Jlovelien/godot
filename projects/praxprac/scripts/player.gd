extends CharacterBody2D

#Movement
const RIGHT_STICK_X = 2
const RIGHT_STICK_Y = 3
const SPEED = 120.0
const JUMP_VELOCITY = -350.0

#Shooting
@onready var anim: AnimatedSprite2D = $Anim2D
@onready var spawn_point := $lightSpawn
@onready var projectile_scene := preload("res://scenes/shootLight.tscn")
@export var shoot_cooldown := 0.2
var _can_shoot := true
var facing := 1
@export var default_spawn_offset := 24.0
var _spawn_offset_x := 0.0

#Throwing
var OBJECT_THROW_STRENGTH: float = 150.0
var object_hovering: Array[Node2D] = []
var held_object: Node2D = null
var look_dir_x: int = 1
@onready var pickupDetect: Area2D = $pickupDetect

#Pillar attachments
var candidatePillars: Array[Node2D] = []
var canAttach: bool = false
var candidateMirrorPositions: Array[Vector2] = []
var pillarPlace: Vector2
var place_i: int = 0
var placementPreview: Sprite2D

func _get_aim_direction() -> Vector2:
	var rx = Input.get_action_strength("aim_right") - Input.get_action_strength("aim_left")
	var ry = Input.get_action_strength("aim_down") - Input.get_action_strength("aim_up")
	var dir = Vector2(rx, ry)
	if dir.length() > 0.01:
		return dir.normalized()
	# Final fallback (no input)
	return Vector2(facing, 0)

func _get_throw_direction() -> Vector2:
	# Check right stick input for 360-degree aiming
	var rx = Input.get_action_strength("aim_right") - Input.get_action_strength("aim_left")
	var ry = Input.get_action_strength("aim_down") - Input.get_action_strength("aim_up")
	var dir = Vector2(rx, ry)  # Negate y so up is negative (standard screen coords)
	
	if dir.length() > 0.01:
		return dir.normalized()
	# Fallback to last movement direction if no right stick input
	return Vector2(look_dir_x, 0)

func _physics_process(delta: float) -> void:

	# light shooting
	if Input.is_action_pressed("shoot") and _can_shoot:
		if projectile_scene != null and spawn_point != null:
			var p = projectile_scene.instantiate()
			p.global_position = spawn_point.global_position
			# Add immediately so the projectile's get_tree() is valid when set_direction runs
			get_tree().current_scene.add_child(p)
			if p.has_method("set_direction"):
				p.set_direction(_get_aim_direction())
			
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("spacebar") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, replace UI actions with custom gameplay actions.
	
	# Movement and look direction (use input for immediate responsiveness)
	var direction := Input.get_axis("move_left", "move_right")
	# Prefer input direction so look_dir_x updates instantly when the player taps a direction
	if direction:
		look_dir_x = sign(direction)
	elif velocity.x != 0:
		look_dir_x = sign(velocity.x)
	# Movement
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
	move_and_slide()

	# Sync object_hovering with what's currently overlapping the detection area
	if pickupDetect:
		var overlapping_bodies = pickupDetect.get_overlapping_bodies()
		# Add any new bodies that are in group "can_pickup" and not held
		for body in overlapping_bodies:
			if body.is_in_group("can_pickup") and body != held_object:
				if not object_hovering.has(body):
					object_hovering.push_front(body)
		# Remove any bodies that are no longer overlapping
		for body in object_hovering:
			if not overlapping_bodies.has(body):
				object_hovering.erase(body)

	# On ground: run vs idle
	if velocity.x > 0:
		facing = 1
		_play_loop("moveRight")
	elif velocity.x < 0:
		facing = -1
		_play_loop("moveLeft")
	else:
		_play_loop("idle")

	#Pickup object logic; was originally just picking up pillars
	if Input.is_action_just_pressed("pickUp"):
		if object_hovering.size() > 0:
			var object = object_hovering[0]
			if not held_object: # Empty hands, pick up object
				held_object = object
				object_hovering.erase(object)
				object.get_node("throwLogic").pickup(self)
			elif held_object and object != held_object: # swap objects
				held_object.get_node("throwLogic").drop(global_position)
				held_object = object
				object_hovering.erase(object)
				object.get_node("throwLogic").pickup(self)
		else:
			# No object under player. If we're holding one, drop or throw it.
			if held_object:
				if Input.is_action_pressed("doNotThrow"):
					held_object.get_node("throwLogic").drop(global_position)
					held_object = null
				else:
					# throw with 360-degree aiming
					var throw_direction = _get_throw_direction()
					var throw_velocity = throw_direction * OBJECT_THROW_STRENGTH
					#debug regarding object throwing velocity
					#print("PLAYER: throwing held object", held_object.name, "throw=", throw_velocity)
					held_object.get_node("throwLogic").throw(throw_velocity.x, throw_velocity.y)
					held_object = null

	#Pillar attach logic
	
	#Start with shared detection logic
		#Made into array for future-proofing for now
	# Reset each frame
	candidatePillars.clear()
	candidateMirrorPositions.clear()
	#Add attachable pillars into array
	for candidateBody in object_hovering:
		if candidateBody.is_in_group("pillarAttach"):
			candidatePillars.append(candidateBody)
	# Check if holding mirror and near a pillar
	if held_object != null and held_object.is_in_group("mirrorMount") and candidatePillars.size() > 0:
		canAttach = true
	else: 
		canAttach = false
		
	#Position logic
	if canAttach == true:
		#Add default positions
		candidateMirrorPositions.append(Vector2(30, 0))
		candidateMirrorPositions.append(Vector2(-30, 0))
		#Add section positions
		for pillarSec in candidatePillars[0].get_children():
			#Check if it's an actual pillar section and make name into string
			if pillarSec is CharacterBody2D:
				var sectionName := str(pillarSec.name)
				#Check if string excludes default pillar, which is under map
				if sectionName.begins_with("pillarSection_"):
					var intCheck := sectionName.trim_prefix("pillarSection_")
					#Actually add position to canddiateMirrors
					if intCheck.is_valid_int():
						var section: CharacterBody2D = pillarSec
						candidateMirrorPositions.append(section.position + Vector2(30, 0))
						candidateMirrorPositions.append(section.position + Vector2(-30, 0))
	
	#Preview logic
	if candidateMirrorPositions.size() > 0:
		var numPositions := candidateMirrorPositions.size()
		if Input.is_action_just_pressed("raisePlace"):
			place_i = (place_i + 1) % numPositions
		elif Input.is_action_just_pressed("lowerPlace"):
			place_i = (place_i - 1) % numPositions
		place_i = posmod(place_i, numPositions)
		pillarPlace = candidateMirrorPositions[place_i]
		# When canAttach first becomes true:
		if placementPreview == null:
			placementPreview = Sprite2D.new()
			placementPreview.texture = preload("res://assets/hud_x.png")
			placementPreview.modulate.a = 0.5
			placementPreview.scale = Vector2(0.25, 0.25)
			candidatePillars[0].add_child(placementPreview)
		placementPreview.visible = true
		placementPreview.position = pillarPlace
	elif placementPreview != null:
		placementPreview.visible = false
	
	#Attach logic (entirely LLM-based; I was fatigued)
	if canAttach and not candidateMirrorPositions.is_empty() and Input.is_action_just_pressed("attach"):
		var mirror_body := held_object as CharacterBody2D
		if mirror_body == null:
			push_error("The held mountable mirror must be a CharacterBody2D.")
			return
		var mirror_controller := mirror_body as MirrorMainCB
		if mirror_controller == null:
			push_error("The held mirror is missing its MirrorMainCB movement script.")
			return
		var mirror_throw_logic := mirror_body.get_node_or_null("throwLogic") as throwLogic
		if mirror_throw_logic == null:
			push_error("The held mirror is missing its throwLogic node.")
			return

		var selected_pillar: Node2D = candidatePillars[0]
		mirror_body.reparent(selected_pillar)
		mirror_body.position = candidateMirrorPositions[place_i]
		mirror_body.velocity = Vector2.ZERO
		mirror_controller.is_attached = true
		mirror_throw_logic.held_by = null
		mirror_throw_logic.set_physics_process(false)
		mirror_body.remove_from_group("can_pickup")
		held_object = null
		placementPreview.visible = false

	# Down d-pad "doNotThrow" drops block
	if Input.is_action_just_pressed("doNotThrow"):
		if held_object:
			held_object.get_node("throwLogic").drop(global_position)
			held_object = null

	# Update spawn marker local X based on facing
	if spawn_point != null:
		spawn_point.position = Vector2(_spawn_offset_x * facing, spawn_point.position.y)

func _play_loop(loopName: String) -> void:
	if anim.animation != loopName or not anim.is_playing():
		anim.play(loopName)

func _play_once(onceName: String) -> void:
	if anim.animation != onceName or not anim.is_playing():
		anim.play(onceName)  # if your "jump" is non-looping in the SpriteFrames, this will play once

## Death border trigger
#func _on_area_2d_body_entered(body: Node2D) -> void:
	#get_tree().reload_current_scene()

func _ready() -> void:
	# capture default spawn offset for flipping
	if spawn_point != null:
		_spawn_offset_x = spawn_point.position.x
		# If the spawn marker is at (0,0) in the player's local space, try deriving
		# an offset from global positions. Fall back to exported default if still 0.
		if abs(_spawn_offset_x) < 0.001:
			var derived: float = spawn_point.global_position.x - global_position.x
			if abs(derived) > 0.001:
				_spawn_offset_x = derived
			else:
				_spawn_offset_x = default_spawn_offset
		# ensure the marker starts on the correct side
		spawn_point.position = Vector2(_spawn_offset_x * facing, spawn_point.position.y)

func _on_pickup_detect_body_entered(body: Node2D) -> void:
	# Handled by continuous sync in _physics_process now, but keep for backwards compatibility
	if body.is_in_group("can_pickup"):
		print("PICKUP ENTERED:", body.name, "in_group_can_pickup=", body.is_in_group("can_pickup"))

func _on_pickup_detect_body_exited(body: Node2D) -> void:
	# Handled by continuous sync in _physics_process now
	if body.is_in_group("can_pickup"):
		print("PICKUP EXITED:", body.name)
