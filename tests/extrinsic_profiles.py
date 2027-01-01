"""Rebuild normalized section profiles from the pinned MusculoskeletalDog SKN files."""
import json
from pathlib import Path
import sys

import numpy as np

# Orient the first principal axis toward the insertion in MuJoCo coordinates.
# The iliopsoas model joins the two bellies before the separate free tendon.
matches = {
    'biceps-femoris': ('biceps_femoris', 2, -1),
    'semitendinosus': ('semitendinosus', 2, -1),
    'semimembranosus': ('semimembranosus', 2, -1),
    'gracilis': ('gracilis', 2, -1),
    'sartorius_cranial': ('sartorius', 2, -1),
    'sartorius_caudal': ('sartorius', 2, -1),
    'pectineus': ('pectineus', 2, -1),
    'adductor': ('adductor_magnus', 2, -1),
    'biceps-brachii': ('biceps_brachii', 2, -1),
    'brachialis': ('brachialis', 2, -1),
    'triceps-brachii_long': ('triceps_brachii_long', 2, -1),
    'triceps-brachii_lateral': ('triceps_brachii_lateral', 2, -1),
    'triceps-brachii_medial': ('triceps_brachii_medial', 2, -1),
    'quadriceps-femoris_rectus-femoris': ('rectus_femoris', 2, -1),
    'quadriceps-femoris_vastus-lateralis': ('vastus_lat', 2, -1),
    'quadriceps-femoris_vastus-medialis': ('vastus_med', 2, -1),
    'quadriceps-femoris_vastus-intermedius': ('vastus_intermedius', 2, -1),
    'anconeus': ('anconeus', 2, -1),
    'triceps-brachii_accessory': ('triceps_brachii_accessory', 2, -1),
    'supinator': ('supinator', 2, -1),
    'pronator-teres': ('pronator_teres', 2, -1),
    'Latissimus dorsi': ('latissimus_dors', 0, 1),
    'Omotransversarius': ('omotransversarius', 2, -1),
    'Psoas major': ('psoas_major', 0, -1),
    'Iliacus': ('iliacus', 0, -1),
    'Psoas minor': ('psoas_minor', 0, -1),
    'Superficial gluteal': ('gluteus_superficialis_major', 1, 1),
}


def sections(path, component, orientation, trim):
    if path.name == 'm_triceps_brachii_lateral_R.skn':
        path = path.with_name('m_tricepsbrachii_lateral_R.skn')
    n, uv, count, _ = np.fromfile(path, '<i4', 4)
    p = np.fromfile(path, '<f4', 3*n, offset=16).reshape(-1, 3).astype(float)*1000
    faces = np.fromfile(path, '<i4', 3*count, offset=16+12*n+8*uv).reshape(-1, 3)
    p[:, 1] *= -1 if path.stem.endswith('_R') else 1
    axis = np.linalg.svd(p-p.mean(0), full_matrices=False)[2][0]
    if axis[component]*orientation < 0:
        axis *= -1
    a = p[faces.ravel()]
    b = p[faces[:, [1, 2, 0]].ravel()]
    extent = p @ axis
    profile = []
    for u in np.arange(1, 20)/20:
        level = extent.min()+u*(np.ptp(extent)-trim)
        x, y = a @ axis-level, b @ axis-level
        mask = (x <= 0) & (y > 0)
        ring = a[mask]+(b[mask]-a[mask])*(x[mask]/(x[mask]-y[mask]))[:, None]
        dist = ((ring[:, None]-ring[None, :])**2).sum(-1)
        i, j = np.unravel_index(dist.argmax(), dist.shape)
        width = np.sqrt(dist[i, j])
        depth = np.ptp(ring @ np.cross((ring[i]-ring[j])/width, axis))
        profile.append([width, depth])
    assert np.min(profile) > 0
    return profile / np.max(profile, axis=0)


if __name__ == '__main__':
    app = (Path(__file__).parents[1] / 'app.R').read_text()
    for name, (skin, component, sign) in matches.items():
        trim = 13.5 if name in ('Psoas major', 'Iliacus') else 0
        suffix = '(2)' if name == 'sartorius_cranial' else ''
        data = [sections(Path(sys.argv[1])/f'm_{skin}_{side}{suffix}.skn', component, sign, trim)
                for side in 'LR']
        profile = np.rint(np.mean(data, axis=0).T*100).astype(int).tolist()
        row = f"  '{name}':"+json.dumps(profile, separators=(',', ':'))+','
        if '--print' in sys.argv:
            print(row)
        else:
            assert row in app, f'Unexpected profile for {name}'
            print(name, 'matched both source skins')
