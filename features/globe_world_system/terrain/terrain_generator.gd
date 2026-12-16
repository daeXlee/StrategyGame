class_name TerrainGenerator
extends RefCounted

# Deterministic, continuous elevation sampled by a unit Vector3 anywhere
# on the sphere. No per-tile terrain geometry is stored.
const GENERATOR_VERSION: int = 1

var seed: int
var continental_noise: FastNoiseLite
var regional_noise: FastNoiseLite


func _init(world_seed: int = 12345) -> void:
    seed = world_seed

    continental_noise = FastNoiseLite.new()
    continental_noise.seed = seed
    continental_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    continental_noise.frequency = 0.65
    continental_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    continental_noise.fractal_octaves = 3
    continental_noise.fractal_gain = 0.52

    regional_noise = FastNoiseLite.new()
    regional_noise.seed = seed + 104729
    regional_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    regional_noise.frequency = 3.5
    regional_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    regional_noise.fractal_octaves = 3
    regional_noise.fractal_gain = 0.5


# Elevation in illustrative meters relative to sea level (0 m).
# Use unit sphere directions, not latitude/longitude, to avoid seams.
func sample_elevation(sphere_position: Vector3) -> float:
    var p: Vector3 = sphere_position.normalized()
    var continental: float = continental_noise.get_noise_3dv(p * 4.0)
    var regional: float = regional_noise.get_noise_3dv(p * 4.0)
    return continental * 3400.0 + regional * 650.0 - 250.0
