## An autoloader to manage video settings
extends Node

## Follow the display containing the main window.
const FPS_AUTO := -1
const FALLBACK_FPS := 60
const BACKGROUND_FPS := 30

var _launch_fps_limit := Engine.max_fps
var _fps_timer: Timer

var world_environments: Array[WorldEnvironment] = []
var subviewports: Array[SubViewport] = []

var display_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED: set = _set_display_mode
var screen: int = DisplayServer.window_get_current_screen(0): set = _set_screen
## Requested limit. FPS_AUTO follows the monitor, 0 opts out, and positive
## values can lower the cap. Engine.max_fps holds the effective limit.
var fps_limit: int = FPS_AUTO: set = _set_fps_limit
var vsync: bool = DisplayServer.window_get_vsync_mode(0): set = _set_vsync
var msaa: Viewport.MSAA = 2: set = _set_msaa
var brightness: float = 2.0: set = _set_brightness
var contrast: float = 2.0: set = _set_contrast
var low_spec: bool = false: set = _set_low_spec

var original_display_mode: DisplayServer.WindowMode
var original_screen: int
var original_fps_limit: int
var original_vsync: bool
var original_msaa: Viewport.MSAA
var original_brightness: float
var original_contrast: float
var original_low_spec: bool

## Triggered when the window is resized
signal window_resized
## Triggered When Low Spec Mode Is Toggled
signal low_spec_toggled

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	get_tree().root.connect("size_changed", _on_window_resized)


	original_display_mode = display_mode
	original_screen = screen
	original_fps_limit = fps_limit
	original_vsync = vsync
	original_msaa = msaa
	original_brightness = brightness
	original_contrast = contrast
	original_low_spec = low_spec

	set_minimum_window_size()
	_on_window_resized()
	load_config()

	if DisplayServer.get_name() != "headless":
		var window := get_tree().root
		window.focus_entered.connect(_refresh_fps_limit)
		window.focus_exited.connect(_refresh_fps_limit)
		# Moving between displays or changing refresh rate needn't resize the window.
		_fps_timer = Timer.new()
		_fps_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_fps_timer.ignore_time_scale = true
		_fps_timer.timeout.connect(_refresh_fps_limit)
		add_child(_fps_timer)
		_refresh_fps_limit()

func _exit_tree() -> void:
	if _fps_timer:
		Engine.max_fps = _launch_fps_limit

func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		node.environment.adjustment_enabled = true
		world_environments.append(node)
	if node is SubViewport:
		subviewports.append(node)

func _on_node_removed(node: Node) -> void:
	if node is WorldEnvironment:
		world_environments.erase(node)
	if node is SubViewport:
		subviewports.erase(node)
		
func _on_window_resized() -> void:
	var new_size: Vector2 = get_viewport().size
	window_resized.emit(new_size)

func _set_display_mode(new_value: int):
	display_mode = new_value
	match display_mode:
		0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		3: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		4: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

## Set the current monitor for the game
func _set_screen(index: int):
	screen = index
	DisplayServer.window_set_current_screen(screen, 0)
	_refresh_fps_limit()

func _set_fps_limit(limit: int) -> void:
	fps_limit = maxi(FPS_AUTO, limit)
	_refresh_fps_limit()

func _refresh_fps_limit() -> void:
	# Config setters also run before the window hooks exist and on headless servers.
	if not _fps_timer:
		return
	if fps_limit == 0:
		_fps_timer.stop()
		Engine.max_fps = _launch_fps_limit
		return
	if _fps_timer.is_stopped():
		_fps_timer.start(1.0)
	var window := get_tree().root
	var hz := DisplayServer.screen_get_refresh_rate(window.current_screen)
	var limit := _resolve_fps_limit(fps_limit, hz, window.has_focus(), _launch_fps_limit)
	if Engine.max_fps != limit:
		Engine.max_fps = limit

static func _resolve_fps_limit(requested: int, hz: float, focused: bool, launch_limit: int) -> int:
	var limit := FALLBACK_FPS
	if is_finite(hz) and hz >= 1.0:
		# Godot takes whole FPS. Ignore measurement noise such as 59.9997 Hz.
		limit = ceili(hz) if is_equal_approx(hz, ceilf(hz)) else floori(hz)
	if requested > 0:
		limit = mini(limit, requested)
	if launch_limit > 0:
		limit = mini(limit, launch_limit)
	if not focused:
		limit = mini(limit, BACKGROUND_FPS)
	return limit

## Set vertical sync
func _set_vsync(on: bool):
	vsync = on
	if on:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		
## Set MSAA settings
func _set_msaa(new_value: Viewport.MSAA):
	msaa = new_value
	var viewport = get_viewport()
	viewport.msaa_2d = msaa
	viewport.msaa_3d = msaa
	for subviewport in subviewports:
		subviewport.msaa_2d = msaa
		subviewport.msaa_3d = msaa
		
## Set brightness
func _set_brightness(new_value: float):
	brightness = new_value
	for world_environment in world_environments:
		world_environment.environment.adjustment_brightness = new_value * 0.5
		
## Set contrast
func _set_contrast(new_value: float):
	contrast = new_value
	for world_environment in world_environments:
		world_environment.environment.adjustment_contrast = new_value * 0.5

## Set Low Spec
func _set_low_spec(new_value: bool):
	low_spec = new_value;
	low_spec_toggled.emit()

## Forces VideoManager to redeclare the window size
func bump() -> void:
	_on_window_resized()

## Get the number of monitors available
func get_screen_count() -> int:
	return DisplayServer.get_screen_count()
	
## Get the screen size
func get_screen_size() -> Vector2:
	return DisplayServer.screen_get_size(screen)
	
## Get the screen position
func get_screen_position() -> Vector2:
	return DisplayServer.screen_get_position(screen)

## Set minimum window size
func set_minimum_window_size(size: Vector2 = Vector2(1152, 648)):
	DisplayServer.window_set_min_size(size)
	
## Set window size
func set_window_size(size: Vector2):
	DisplayServer.window_set_size(size)
	
## Set window position
func set_window_position(position: Vector2):
	DisplayServer.window_set_position(position)

## Register a subviewport or worldenvironment for processing
func register(node: Node):
	if node is WorldEnvironment and !world_environments.has(node):
		world_environments.append(node)
	if node is SubViewport and !subviewports.has(node):
		subviewports.append(node)

## Load the video settings from the config file
func load_config():
	if SaveManager.config.is_empty():
		save_config()
		load_config()
	else:
		if SaveManager.config.has_item("display_mode"):
			display_mode = SaveManager.config.get_item("display_mode")
		if SaveManager.config.has_item("screen"):
			screen = SaveManager.config.get_item("screen")
		if SaveManager.config.has_item("fps_limit"):
			fps_limit = SaveManager.config.get_item("fps_limit")
		if SaveManager.config.has_item("vsync"):
			vsync = SaveManager.config.get_item("vsync")
		if SaveManager.config.has_item("msaa"):
			msaa = SaveManager.config.get_item("msaa")
		if SaveManager.config.has_item("brightness"):
			brightness = SaveManager.config.get_item("brightness")
		if SaveManager.config.has_item("contrast"):
			contrast = SaveManager.config.get_item("contrast")
		if SaveManager.config.has_item("low_spec"):
			low_spec = SaveManager.config.get_item("low_spec")
		
## Save the video settings to the config file
func save_config():
	SaveManager.config.set_item("display_mode", display_mode)
	SaveManager.config.set_item("screen", screen)
	SaveManager.config.set_item("fps_limit", fps_limit)
	SaveManager.config.set_item("vsync", vsync)
	SaveManager.config.set_item("msaa", msaa)
	SaveManager.config.set_item("brightness", brightness)
	SaveManager.config.set_item("contrast", contrast)
	SaveManager.config.set_item("low_spec", low_spec)
	SaveManager.save_config()

func reset_to_defaults():
	display_mode = original_display_mode
	screen = original_screen
	fps_limit = original_fps_limit
	vsync = original_vsync
	msaa = original_msaa
	brightness = original_brightness
	contrast = original_contrast
	low_spec = original_low_spec
	save_config()
	bump()
