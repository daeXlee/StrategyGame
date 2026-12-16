class_name ElevationPalette
extends RefCounted

# Switch between the original eight discrete terrain colors and the newer
# smooth/interpolated elevation palette. Only affects elevation map mode.
# Set true for the original colors; false for the newer varied colors.
const USE_CLASSIC_TILE_COLORS: bool = false

# Original color stops from TerrainGenerator.sample_color().
# These are discrete bands: no interpolation between colors.
const CLASSIC_HEIGHTS: Array[float] = [
	-1800.0, -200.0, 0.0, 150.0, 1000.0, 2100.0, 3200.0
]
const CLASSIC_COLORS: Array[Color] = [
	Color(0.06, 0.18, 0.39),
	Color(0.11, 0.30, 0.52),
	Color(0.19, 0.43, 0.61),
	Color(0.72, 0.69, 0.46),
	Color(0.31, 0.55, 0.30),
	Color(0.48, 0.46, 0.32),
	Color(0.58, 0.56, 0.53),
	Color(0.92, 0.93, 0.92)
]

# Newer varied elevation palette with smoothly interpolated colors.
const HEIGHTS: Array[float] = [
	-11000.0, -6000.0, -4000.0, -2000.0, -200.0, 0.0,
	200.0, 1000.0, 2000.0, 4000.0, 6000.0, 9000.0
]
const COLORS: Array[Color] = [
	Color("#111E53"),  # Deep trench
	Color("#233B83"),  # Abyssal ocean
	Color("#3568A2"),  # Deep ocean
	Color("#5994BB"),  # Continental slope
	Color("#99C7D5"),  # Continental shelf
	Color("#D6D7A2"),  # Sea level
	Color("#A5BF75"),  # Lowland
	Color("#72995C"),  # Upland
	Color("#A28B65"),  # Highlands
	Color("#816C62"),  # Mountains
	Color("#C3B6A6"),  # High mountains
	Color("#F4F3EF")   # Highest peaks
]


static func get_color(elevation_m: float) -> Color:
	if is_nan(elevation_m):
		return Color.TRANSPARENT

	if USE_CLASSIC_TILE_COLORS:
		return _get_classic_color(elevation_m)
	return _get_varied_color(elevation_m)


static func _get_classic_color(elevation_m: float) -> Color:
	for i in range(CLASSIC_HEIGHTS.size()):
		if elevation_m < CLASSIC_HEIGHTS[i]:
			return CLASSIC_COLORS[i]
	return CLASSIC_COLORS[CLASSIC_COLORS.size() - 1]


static func _get_varied_color(elevation_m: float) -> Color:
	if elevation_m <= HEIGHTS[0]:
		return COLORS[0]

	for i in range(1, HEIGHTS.size()):
		if elevation_m <= HEIGHTS[i]:
			var weight: float = (elevation_m - HEIGHTS[i - 1]) / (HEIGHTS[i] - HEIGHTS[i - 1])
			return COLORS[i - 1].lerp(COLORS[i], weight)

	return COLORS[COLORS.size() - 1]
