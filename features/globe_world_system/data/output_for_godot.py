
import json
from pathlib import Path
import numpy as np

from fullerene import generate_fullerene, validate_mesh

FREQUENCY = 2
RADIUS = 100.0

# Create frequency-specific output folder.
OUTPUT_DIR = Path(f"fullerene_{FREQUENCY}")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

mesh = generate_fullerene(FREQUENCY, radius=RADIUS)

vertices = np.asarray(mesh["vertices"], dtype=float)
faces = [list(map(int, face)) for face in mesh["faces"]]

# 1. Calculate normalized spherical tile centers.
tile_centers = []

for face in faces:
    center = vertices[face].mean(axis=0)
    center = center / np.linalg.norm(center) * RADIUS
    tile_centers.append(center.tolist())

# 2. Calculate adjacency using shared edges.
neighbors = [set() for _ in faces]
edge_owner = {}

for tile_id, face in enumerate(faces):
    for i in range(len(face)):
        a = face[i]
        b = face[(i + 1) % len(face)]

        edge = (min(a, b), max(a, b))

        if edge in edge_owner:
            other_id = edge_owner[edge]
            neighbors[tile_id].add(other_id)
            neighbors[other_id].add(tile_id)
        else:
            edge_owner[edge] = tile_id

# 3. Export all reference geometry.
output = {
    "radius": RADIUS,
    "frequency": FREQUENCY,
    "vertices": vertices.tolist(),
    "faces": faces,
    "tile_centers": tile_centers,
    "neighbors": [
        sorted(list(n)) for n in neighbors
    ]
}

OUTPUT = OUTPUT_DIR / "topology.json"

with open(OUTPUT, "w") as f:
    json.dump(output, f, separators=(",", ":"))

print("Mesh validation:", validate_mesh(mesh))
print(f"Exported {len(faces):,} tiles")
print(f"Saved to: {OUTPUT.resolve()}")
