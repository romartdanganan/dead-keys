extends Overlay

signal closed


func _ready() -> void:
	build(760, "HOW TO PLAY")
	var touch := Device.touch
	_row(preload("res://assets/art/enemies/walker.png"), "TYPE TO LOAD", "Type the word over a zombie to load ammunition into your weapon. Longer words give you more bullets.")
	_row(preload("res://assets/ui/crosshair.png"), "AIM & SHOOT", "Tap a zombie to aim and fire at it." if touch else "Aim with the mouse and press %s to fire. Any loaded bullet can go into any zombie." % SettingsState.get_fire_label())
	_row(preload("res://assets/art/icons/fortified_wall.png"), "PROTECT THE WALL", "If the wall loses all its health, you lose a life. Survive to earn gold for upgrades and supplies.")
	_row(AbilityCatalog.get_icon(AbilityState.equipped_ability_id), "USE YOUR ABILITY", "Five words in a row without a mistake charge it. It waits until you %s." % ("tap USE ABILITY and then a zombie" if touch else "press " + SettingsState.get_ability_label()))
	if SettingsState.mistake_system_enabled:
		_row(preload("res://assets/art/icons/jam_duration.png"), "WATCH YOUR MISTAKES", "A mistake costs a bullet and your combo. Three in a row jam your weapon for a moment.")
	_row(preload("res://assets/ui/ammo_crate_icon.png"), "USE SUPPLIES", "Bring up to three crates from the base. Call one with %s, then type its word before it goes." % ("its button" if touch else "its key"))
	var back := UiKit.button("GOT IT", func() -> void: closed.emit(), "Go")
	add_footer(back)
	focus_later(back)


const AbilityCatalog := preload("res://scripts/resources/ability_catalog.gd")


func _row(texture: Texture2D, title: String, text: String) -> void:
	var row := UiKit.box(false, 16)
	var picture := texture
	# enemy sheets hold several frames side by side, one is enough here
	if texture != null and texture.get_width() > texture.get_height() * 3:
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(0, 0, texture.get_height(), texture.get_height())
		picture = frame
	row.add_child(UiKit.icon(picture, 72))
	var words := UiKit.box(true, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.paragraph(title, 26, UiKit.CREAM))
	words.add_child(UiKit.paragraph(text, 24))
	row.add_child(words)
	content.add_child(row)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()
