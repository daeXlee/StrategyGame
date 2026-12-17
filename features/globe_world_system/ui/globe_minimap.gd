extends SubViewportContainer

# UI framing only. The Globe3D scene owns globe rendering.
@onready var globe_3d: Globe3D = $GlobeViewport/Globe3D


func setup(
	shared_view_state: GlobeViewState,
	shared_topology: GlobeTopology,
	shared_world: GlobeWorld
) -> void:
	globe_3d.setup(
		shared_view_state,
		shared_topology,
		shared_world
	)
