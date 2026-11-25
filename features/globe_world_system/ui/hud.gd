class_name HUD
extends CanvasLayer

@onready var roll_slider: HSlider = $HSlider
@onready var globe_minimap: SubViewportContainer = $GlobeMinimap
@onready var compass: Control = $Compass

var north_pole: Vector3 = Vector3.UP
# Injected by Game. Standalone HUD preview gets its own state for testing.
var view_state: GlobeViewState
var topology: GlobeTopology
var terrain_generator: TerrainGenerator


func initialize(state: GlobeViewState, topo: GlobeTopology, generator: TerrainGenerator, n_pole: Vector3 = Vector3.UP) -> void:
	view_state = state
	topology = topo
	terrain_generator = generator
	north_pole = n_pole
	
	assert(view_state != null, "Map requires a GlobeViewState.")
	assert(topology != null || topology.get_tile_count() > 0, "Map requires a valid GlobeTopology")
	assert(terrain_generator != null, "Map requires a TerrainGenerator")
	
	roll_slider.set_value_no_signal(view_state.roll_degrees)
	roll_slider.value_changed.connect(view_state.set_roll)
	view_state.orientation_changed.connect(
		func():
			$HSlider.set_value_no_signal(
				fposmod(view_state.roll_degrees, 360.0)
			)
	)
	globe_minimap.setup(
		view_state,
		topology,
		terrain_generator
	)
	compass.setup(view_state, north_pole)


#func _ready() -> void:
	#if view_state == null:
		#view_state = GlobeViewState.new()
	#roll_slider.set_value_no_signal(view_state.roll_degrees)
	#roll_slider.value_changed.connect(view_state.set_roll)
	#view_state.orientation_changed.connect(
		#func():
			#$HSlider.set_value_no_signal(
				#fposmod(view_state.roll_degrees, 360.0)
			#)
	#)
	#globe_minimap.setup(
		#view_state,
		#topology,
		#terrain_generator
	#)
	#compass.setup(view_state, north_pole)
