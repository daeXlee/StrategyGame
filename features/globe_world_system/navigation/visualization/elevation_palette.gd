class_name ElevationPalette
extends RefCounted

# Visual-only mapping from elevation in meters to an elevation-map color.
# No terrain state lives here. Both 2D and 3D renderers use GlobeWorld.
# Palette stops are nonuniform: closer near sea level and further apart
# at extreme elevations. This changes appearance, not terrain generation.

const HEIGHTS = [
    -11000.0, -6000.0, -4000.0, -2000.0, -200.0, 0.0,
    200.0, 1000.0, 2000.0, 4000.0, 6000.0, 9000.0
]

const COLORS = [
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

    if elevation_m <= HEIGHTS[0]:
        return COLORS[0]

    for i in range(1, HEIGHTS.size()):
        if elevation_m <= HEIGHTS[i]:
            var weight: float = (elevation_m - HEIGHTS[i - 1]) / (HEIGHTS[i] - HEIGHTS[i - 1])
            return COLORS[i - 1].lerp(COLORS[i], weight)

    return COLORS[COLORS.size() - 1]
