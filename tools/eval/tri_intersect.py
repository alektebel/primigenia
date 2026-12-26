"""Triangle-set intersection, reusable by the whole-body self-collision checker (numpy only).

    from tri_intersect import intersect
    count, worst = intersect(tris_a, tris_b)

Inputs: tris_a, tris_b = numpy arrays of shape (N, 3, 3) and (M, 3, 3): N / M triangles, each three xyz vertices, in ONE common frame (world).
Returns (count, worst): `count` = number of (a, b) triangle pairs that really cross (an edge of one passes through the face of the other,
Moeller-Trumbore on the six edges of each pair; triangles that only touch within `eps` do not count), `worst` = the deepest penetration found,
in the same units as the input: for a crossing pair, how far the triangle of A sticks through the plane of B's triangle on its shorter side
(min of the largest distances on the two sides of the plane). Pairs are pre-filtered by bounding boxes and processed in chunks.
"""
import numpy as np


def _seg_tri(p0, p1, a, b, c, eps):
    """Segments p0->p1 against triangles (a,b,c), all (K,3). True where the open segment crosses the triangle."""
    d = p1 - p0
    e1, e2 = b - a, c - a
    h = np.cross(d, e2)
    det = np.einsum("ij,ij->i", e1, h)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = p0 - a
    u = inv * np.einsum("ij,ij->i", s, h)
    q = np.cross(s, e1)
    v = inv * np.einsum("ij,ij->i", d, q)
    t = inv * np.einsum("ij,ij->i", e2, q)
    return ok & (u > eps) & (v > eps) & (u + v < 1 - eps) & (t > eps) & (t < 1 - eps)


def intersect(tris_a, tris_b, eps=1e-4, chunk=200000):
    A = np.asarray(tris_a, float).reshape(-1, 3, 3)
    B = np.asarray(tris_b, float).reshape(-1, 3, 3)
    if len(A) == 0 or len(B) == 0:
        return 0, 0.0
    amin, amax = A.min(1), A.max(1)
    bmin, bmax = B.min(1), B.max(1)
    count = 0
    worst = 0.0
    for i0 in range(0, len(A), 256):
        ia = np.arange(i0, min(i0 + 256, len(A)))
        ov = ((amin[ia][:, None, :] <= bmax[None]) & (amax[ia][:, None, :] >= bmin[None])).all(2)
        ai, bi = np.nonzero(ov)
        ai = ia[ai]
        for k in range(0, len(ai), chunk):
            x, y = A[ai[k:k + chunk]], B[bi[k:k + chunk]]
            hit = np.zeros(len(x), bool)
            for (p, q) in ((0, 1), (1, 2), (2, 0)):
                hit |= _seg_tri(x[:, p], x[:, q], y[:, 0], y[:, 1], y[:, 2], eps)
                hit |= _seg_tri(y[:, p], y[:, q], x[:, 0], x[:, 1], x[:, 2], eps)
            if not hit.any():
                continue
            x, y = x[hit], y[hit]
            n = np.cross(y[:, 1] - y[:, 0], y[:, 2] - y[:, 0])
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            dist = np.einsum("kvj,kj->kv", x - y[:, :1], n)
            depth = np.minimum(dist.max(1), -dist.min(1))
            depth = np.maximum(depth, 0)
            count += int(hit.sum())
            worst = max(worst, float(depth.max()))
    return count, worst
