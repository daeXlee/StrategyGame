class_name MapVisualization
extends RefCounted

# Presentation policy: selects the active map, translates domain values into
# colors, and decides which changes require the renderers to update.
# Owns no terrain, geology or simulation state. Geometry never lives here.
#
# This is the renderer-compatible CPU color implementation. A future GPU
# tile-ID texture cache belongs behind this interface, not in domain systems.

const MAP_ELEVATION: int = 0
const MAP_CRUST: int = 1
const MAP_PLATES: int = 2

const CONTINENTAL_CRUST_COLOR: Color = Color("#C8AE7D")
const OCEANIC_CRUST_COLOR: Color = Color("#3B719B")
const MISSING_DATA_COLOR: Color = Color.DARK_GRAY

signal colors_changed(tile_ids: PackedInt32Array, all_tiles: bool)
signal mode_changed(mode: int)

var terrain: WorldTerrain
var geology: GeologySimulation
var active_mode: int = MAP_ELEVATION


func _init(shared_terrain: WorldTerrain, shared_geology: GeologySimulation = null) -> void:
    terrain = shared_terrain
    geology = shared_geology
    if terrain != null:
        terrain.elevation_changed.connect(_on_elevation_changed)
        terrain.sea_level_changed.connect(_on_sea_level_changed)


func set_geology(shared_geology: GeologySimulation) -> void:
    if geology == shared_geology:
        return
    geology = shared_geology
    if active_mode == MAP_CRUST or active_mode == MAP_PLATES:
        invalidate_active_all()


func set_mode(mode: int) -> void:
    if mode != MAP_ELEVATION and mode != MAP_CRUST and mode != MAP_PLATES:
        push_warning("Unknown map color mode: %d" % mode)
        return
    if active_mode == mode:
        return
    active_mode = mode
    mode_changed.emit(active_mode)
    invalidate_active_all()


func get_mode() -> int:
    return active_mode


func get_tile_color(tile_id: int) -> Color:
    if terrain == null or not terrain.has_tile(tile_id):
        return Color.TRANSPARENT

    match active_mode:
        MAP_ELEVATION:
            return ElevationPalette.get_color(
                terrain.get_elevation(tile_id) - terrain.sea_level_m
            )
        MAP_CRUST:
            if geology == null:
                return MISSING_DATA_COLOR
            match geology.get_crust_type(tile_id):
                WorldTileData.CRUST_CONTINENTAL:
                    return CONTINENTAL_CRUST_COLOR
                WorldTileData.CRUST_OCEANIC:
                    return OCEANIC_CRUST_COLOR
                _:
                    return MISSING_DATA_COLOR
        MAP_PLATES:
            if geology == null:
                return MISSING_DATA_COLOR
            var plate_id: int = geology.get_plate_id(tile_id)
            if plate_id < 0:
                return MISSING_DATA_COLOR
            var hue: float = fposmod(float(plate_id) * 0.61803398875, 1.0)
            return Color.from_hsv(hue, 0.60, 0.85)
    return MISSING_DATA_COLOR


# Explicit invalidation remains available for future world systems and
# direct bulk mutations. Prefer domain-specific notifications where possible.
func invalidate_active_tiles(tile_ids: PackedInt32Array) -> void:
    if not tile_ids.is_empty():
        colors_changed.emit(tile_ids, false)


func invalidate_active_all() -> void:
    colors_changed.emit(PackedInt32Array(), true)


func notify_domain_tiles_changed(domain_mode: int, tile_ids: PackedInt32Array) -> void:
    if active_mode == domain_mode:
        invalidate_active_tiles(tile_ids)


func notify_domain_all_changed(domain_mode: int) -> void:
    if active_mode == domain_mode:
        invalidate_active_all()


func _on_elevation_changed(tile_ids: PackedInt32Array) -> void:
    notify_domain_tiles_changed(MAP_ELEVATION, tile_ids)


func _on_sea_level_changed(_level_m: float) -> void:
    if active_mode == MAP_ELEVATION:
        invalidate_active_all()
