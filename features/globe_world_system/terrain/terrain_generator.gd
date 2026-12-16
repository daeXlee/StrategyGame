class_name TerrainGenerator
extends RefCounted

# Deterministic, continuous elevation sampled by a unit Vector3 anywhere
# on the sphere. No per-tile terrain geometry is stored.
const GENERATOR_VERSION: int = 1

var world_seed: int
var continental_noise: FastNoiseLite
var regional_noise: FastNoiseLite


func _init(initial_seed: int = 12345) -> void:
	world_seed = initial_seed
	continental_noise = FastNoiseLite.new()
	continental_noise.seed = world_seed
	continental_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	continental_noise.frequency = 0.65
	continental_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	continental_noise.fractal_octaves = 3
	continental_noise.fractal_gain = 0.52

	regional_noise = FastNoiseLite.new()
	regional_noise.seed = world_seed + 104729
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


func sample_color(sphere_position: Vector3) -> Color:
	var height_m: float = sample_elevation(sphere_position)
	if height_m < -1800.0:
		return Color(0.06, 0.18, 0.39)
	if height_m < -200.0:
		return Color(0.11, 0.30, 0.52)
	if height_m < 0.0:
		return Color(0.19, 0.43, 0.61)
	if height_m < 150.0:
		return Color(0.72, 0.69, 0.46)
	if height_m < 1000.0:
		return Color(0.31, 0.55, 0.30)
	if height_m < 2100.0:
		return Color(0.48, 0.46, 0.32)
	if height_m < 3200.0:
		return Color(0.58, 0.56, 0.53)
	return Color(0.92, 0.93, 0.92)
