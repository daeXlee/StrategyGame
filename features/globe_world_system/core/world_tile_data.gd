class_name WorldTileData
extends RefCounted

# Passive storage only. All arrays are indexed by GlobeTopology tile ID.
# No initialization, querying, simulation, or change notifications here.
# Add weather, yields, ownership, etc. arrays here as systems are developed.

# Terrain (meters relative to the reference datum).
var elevation: PackedFloat32Array = PackedFloat32Array()

# Geology; plates and crust type are independent properties.
# Constants describe the encoding of crust_type, not geological behavior.
const CRUST_OCEANIC: int = 0
const CRUST_CONTINENTAL: int = 1
var plate_id: PackedInt32Array = PackedInt32Array()
var crust_type: PackedByteArray = PackedByteArray()
