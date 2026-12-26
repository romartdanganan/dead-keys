extends Node2D

# the gun's picture, recoil, muzzle flash and spent casings. it sits inside the
# WeaponController, so it turns with it

const GUN := preload("res://assets/art/base/gun.png")
const FLASH := preload("res://assets/art/base/flash.png")
const REST := Vector2(14, 0)

var _gun: Sprite2D
var _flash: Sprite2D
var _casings: CPUParticles2D
var _recoil: float = 0.0
var _flash_left: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flash = Sprite2D.new()
	_flash.texture = FLASH
	_flash.scale = Vector2(2, 2)
	_flash.position = Vector2(86, 0)
	_flash.visible = false
	add_child(_flash)
	_gun = Sprite2D.new()
	_gun.texture = GUN
	_gun.scale = Vector2(2, 2)
	_gun.position = REST
	add_child(_gun)
	_casings = CPUParticles2D.new()
	_casings.emitting = false
	_casings.one_shot = true
	_casings.amount = 3
	_casings.lifetime = 0.4
	_casings.explosiveness = 1.0
	_casings.local_coords = false
	_casings.direction = Vector2(-0.3, 1)
	_casings.spread = 25.0
	_casings.gravity = Vector2.ZERO
	_casings.initial_velocity_min = 90.0
	_casings.initial_velocity_max = 170.0
	_casings.damping_min = 200.0
	_casings.damping_max = 260.0
	_casings.scale_amount_min = 4.0
	_casings.scale_amount_max = 5.0
	_casings.color = Color(0.95, 0.75, 0.3)
	add_child(_casings)


func setup(weapon: WeaponController) -> void:
	weapon.fired.connect(_on_fired)


func _on_fired(_projectile: Projectile) -> void:
	_recoil = 1.0
	_flash_left = 0.05
	_flash.scale = Vector2(2, 2) * randf_range(0.8, 1.2)
	_flash.scale.y *= 1.0 if randf() < 0.5 else -1.0
	_casings.restart()


func _process(delta: float) -> void:
	_recoil = maxf(_recoil - delta * 9.0, 0.0)
	_gun.position = REST + Vector2(-12.0 * _recoil, 0)
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0 and not SettingsState.reduce_flashing
