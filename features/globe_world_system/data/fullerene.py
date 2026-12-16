
from collections import Counter
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull


def normalize(v):
    """Normalize vectors along the last axis."""
    lengths = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(lengths, 1e-15)


def create_icosahedron():
    """Return unit icosahedron vertices and triangular faces."""
    phi = (1.0 + np.sqrt(5.0)) / 2.0

    vertices = np.array([
        (-1,  phi,  0), ( 1,  phi,  0),
        (-1, -phi,  0), ( 1, -phi,  0),
        ( 0, -1,  phi), ( 0,  1,  phi),
        ( 0, -1, -phi), ( 0,  1, -phi),
        ( phi,  0, -1), ( phi,  0,  1),
        (-phi,  0, -1), (-phi,  0,  1),
    ], dtype=float)

    vertices = normalize(vertices)
    faces = ConvexHull(vertices).simplices.copy()

    # Consistent outward-facing triangle winding.
    for i, face in enumerate(faces):
        a, b, c = vertices[face]
        if np.dot(np.cross(b - a, c - a), a + b + c) < 0:
            faces[i, 1], faces[i, 2] = (
                faces[i, 2], faces[i, 1]
            )

    return vertices, faces


def subdivide_icosahedron(frequency):
    """
    Subdivide each icosahedron triangle into frequency**2
    triangles, then project the new vertices onto a unit sphere.

    Returns:
        vertices: (10*n*n + 2, 3) array
        triangles: (20*n*n, 3) integer array
    """
    n = int(frequency)
    if n < 1:
        raise ValueError("frequency must be at least 1")

    base_vertices, base_faces = create_icosahedron()

    vertices = []
    vertex_map = {}
    triangles = []

    def get_vertex(point):
        point = normalize(np.asarray(point, dtype=float))
        # Weld shared vertices on adjacent base triangles.
        key = tuple(np.round(point, 9))

        if key not in vertex_map:
            vertex_map[key] = len(vertices)
            vertices.append(point)

        return vertex_map[key]

    for face in base_faces:
        a, b, c = base_vertices[face]
        grid = {}

        # Triangular barycentric grid.
        for i in range(n + 1):
            for j in range(n + 1 - i):
                point = a + (b - a) * (i / n) + (c - a) * (j / n)
                grid[i, j] = get_vertex(point)

        # Triangulate the local grid.
        for i in range(n):
            for j in range(n - i):
                triangles.append([
                    grid[i, j],
                    grid[i + 1, j],
                    grid[i, j + 1],
                ])

                if i + j <= n - 2:
                    triangles.append([
                        grid[i + 1, j],
                        grid[i + 1, j + 1],
                        grid[i, j + 1],
                    ])

    return np.asarray(vertices), np.asarray(triangles, dtype=int)


def build_dual_mesh(vertices, triangles, radius=1.0):
    """
    Construct the spherical polygonal dual.

    Each triangle center becomes a dual vertex.
    Each original vertex produces a pentagonal or
    hexagonal dual face.
    """
    if radius <= 0:
        raise ValueError("radius must be positive")

    # A triangle's centroid, projected onto the sphere.
    centers = normalize(
        vertices[triangles].mean(axis=1)
    ) * radius

    # Find all triangle centers incident to each vertex.
    incident = [[] for _ in range(len(vertices))]

    for tri_id, tri in enumerate(triangles):
        for vertex_id in tri:
            incident[vertex_id].append(tri_id)

    cells = []

    for vertex_id, tri_ids in enumerate(incident):
        direction = vertices[vertex_id]

        # Construct a local tangent-plane coordinate system.
        helper = np.array([1.0, 0.0, 0.0])
        if abs(np.dot(direction, helper)) > 0.9:
            helper = np.array([0.0, 1.0, 0.0])

        u = normalize(np.cross(direction, helper))
        v = np.cross(direction, u)

        points = centers[tri_ids]
        angles = np.arctan2(
            points @ v,
            points @ u,
        )

        ordered = np.asarray(tri_ids)[np.argsort(angles)]
        cells.append(ordered.tolist())

    return centers, cells


def generate_fullerene(frequency, radius=1.0):
    """Generate a Goldberg-style spherical tile mesh."""
    vertices, triangles = subdivide_icosahedron(frequency)
    tile_vertices, cells = build_dual_mesh(
        vertices, triangles, radius
    )

    return {
        "vertices": tile_vertices,
        "faces": cells,
        "radius": radius,
        "frequency": frequency,
    }


def validate_mesh(mesh):
    """Check topology counts and expected polygon sizes."""
    vertices = mesh["vertices"]
    faces = mesh["faces"]

    sizes = Counter(len(face) for face in faces)

    assert len(faces) == 10 * mesh["frequency"]**2 + 2
    assert sizes[5] == 12, f"Expected 12 pentagons: {sizes}"
    assert sizes[6] == len(faces) - 12
    assert all(len(face) in (5, 6) for face in faces)

    radii = np.linalg.norm(vertices, axis=1)
    assert np.allclose(radii, mesh["radius"], atol=1e-7)

    # Each dual edge must belong to exactly two cells.
    edge_uses = Counter()
    for face in faces:
        for i, a in enumerate(face):
            b = face[(i + 1) % len(face)]
            edge = tuple(sorted((a, b)))
            edge_uses[edge] += 1

    assert all(count == 2 for count in edge_uses.values()), (
        "Mesh is not a closed two-manifold."
    )

    return {
        "vertices": len(vertices),
        "faces": len(faces),
        "pentagons": sizes[5],
        "hexagons": sizes[6],
        "edges": len(edge_uses),
    }


def export_obj(mesh, filename):
    """Export the polygon mesh as a Wavefront OBJ file."""
    path = Path(filename)

    with path.open("w", encoding="utf-8") as f:
        for x, y, z in mesh["vertices"]:
            f.write(f"v {x:.9f} {y:.9f} {z:.9f}\n")

        for face in mesh["faces"]:
            # OBJ uses 1-based indices.
            indices = " ".join(str(i + 1) for i in face)
            f.write(f"f {indices}\n")


if __name__ == "__main__":
    frequency = 32

    mesh = generate_fullerene(frequency, radius=100.0)
    stats = validate_mesh(mesh)

    print("Mesh statistics:")
    for key, value in stats.items():
        print(f"  {key}: {value}")

    export_obj(mesh, f"fullerene_{frequency}.obj")
    print(f"Exported fullerene_{frequency}.obj")
