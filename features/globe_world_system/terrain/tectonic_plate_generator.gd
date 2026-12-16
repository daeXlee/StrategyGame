class_name TectonicPlateGenerator
extends RefCounted

# Initial plate layout only. Does NOT change heights or simulate plate motion.
# Every tile is assigned to the closest plate seed in angular distance,
# producing connected spherical Voronoi-like plates on the existing graph.
# Continental crust is assigned separately, from dispersed high-elevation
# nuclei plus a weak original-elevation bias. No tiles or nodes are created.


static func generate(
        world: GlobeWorld,
        seed: int,
        plate_count: int = 24,
        continental_fraction: float = 0.35
) -> PackedVector3Array:
    var result := PackedVector3Array()
    if world == null or world.topology == null or world.tile_data == null:
        return result
    var count: int = world.get_tile_count()
    if count == 0:
        return result

    var rng := RandomNumberGenerator.new()
    rng.seed = seed
    var target_plates: int = clampi(plate_count, 2, mini(count, 128))
    result = _separated_directions(rng, target_plates)

    var ids := PackedInt32Array()
    ids.resize(count)
    for tile_id in range(count):
        var p: Vector3 = world.topology.tile_centers[tile_id].normalized()
        var best_score: float = -2.0
        var best_id: int = -1
        for plate_index in range(result.size()):
            var score: float = p.dot(result[plate_index])
            if score > best_score:
                best_score = score
                best_id = plate_index
        ids[tile_id] = best_id
    world.tile_data.plate_id = ids

    # Pick a small set of ancient continental nuclei from relatively high
    # original terrain. Spread them apart so continents don't all cluster.
    var nucleus_count: int = clampi(int(round(float(target_plates) * 0.25)), 2, 12)
    var nuclei := PackedVector3Array()
    for nucleus_index in range(nucleus_count):
        var best_candidate: int = -1
        var best_value: float = -INF
        for attempt in range(1024):
            var candidate: int = rng.randi_range(0, count - 1)
            var p: Vector3 = world.topology.tile_centers[candidate].normalized()
            var proximity_penalty: float = 0.0
            for other in nuclei:
                # Suppress nearby nucleus seeds. Old high terrain is preferred.
                proximity_penalty = maxf(proximity_penalty, maxf(0.0, p.dot(other)))
            var height_score: float = world.terrain.get_elevation(candidate) / 5000.0
            var value: float = height_score - proximity_penalty * 1.5
            if value > best_value:
                best_value = value
                best_candidate = candidate
        nuclei.append(world.topology.tile_centers[best_candidate].normalized())

    # Rank continuous, spatially correlated scores, then select the requested
    # fraction. This avoids making crust type a synonym for ocean coverage.
    var scores := PackedFloat32Array()
    scores.resize(count)
    for tile_id in range(count):
        var p: Vector3 = world.topology.tile_centers[tile_id].normalized()
        var best_proximity: float = -2.0
        for nucleus in nuclei:
            best_proximity = maxf(best_proximity, p.dot(nucleus))
        var height_bias: float = clampf(world.terrain.get_elevation(tile_id) / 5000.0, -1.0, 1.0)
        scores[tile_id] = best_proximity + 0.08 * height_bias

    var sorted_scores: PackedFloat32Array = scores.duplicate()
    sorted_scores.sort()
    var continental_target: float = clampf(continental_fraction, 0.01, 0.99)
    var threshold_index: int = clampi(
        int(floor((1.0 - continental_target) * float(count))), 0, count - 1
    )
    var cutoff: float = sorted_scores[threshold_index]

    var types := PackedByteArray()
    types.resize(count)
    for tile_id in range(count):
        types[tile_id] = WorldTileData.CRUST_CONTINENTAL if scores[tile_id] >= cutoff else WorldTileData.CRUST_OCEANIC
    world.tile_data.crust_type = types
    return result


# Farthest-candidate seed placement (small number of plates, cheap setup).
static func _separated_directions(rng: RandomNumberGenerator, count: int) -> PackedVector3Array:
    var seeds := PackedVector3Array()
    for plate_index in range(count):
        var best_position := Vector3.UP
        var best_separation: float = -INF
        for attempt in range(128):
            var p: Vector3 = _random_direction(rng)
            var nearest_dot: float = -2.0
            for existing in seeds:
                nearest_dot = maxf(nearest_dot, p.dot(existing))
            var separation: float = -nearest_dot
            if separation > best_separation:
                best_separation = separation
                best_position = p
        seeds.append(best_position)
    return seeds


static func _random_direction(rng: RandomNumberGenerator) -> Vector3:
    var y: float = rng.randf_range(-1.0, 1.0)
    var theta: float = rng.randf_range(0.0, TAU)
    var radial: float = sqrt(maxf(0.0, 1.0 - y * y))
    return Vector3(radial * cos(theta), y, radial * sin(theta))
