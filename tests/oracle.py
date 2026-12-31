"""Make reproducible joint and skin test cases from the unmodified Millard XML."""
import json
import sys
from pathlib import Path

import mujoco as mj
import numpy as np

model = mj.MjModel.from_xml_path(sys.argv[1])
out = Path(sys.argv[2])
seed = int(sys.argv[3])
rng = np.random.default_rng(seed)
d = mj.MjData(model)
scene = mj.MjvScene(model, maxgeom=4000)
opt = mj.MjvOption()
opt.skingroup[:] = 1
camera = mj.MjvCamera()
mj.mjv_defaultFreeCamera(model, camera)
joints = [model.joint(template.format(s)).id for s in 'LR'
          for template in ('elbow_{}', 'knee_{}', 'ankle_{}', 'hip_{}_extend',
                           'hip_{}_abduct', 'shoulder_{}_extend')]
names = [mj.mj_id2name(model, mj.mjtObj.mjOBJ_SKIN, i) for i in range(model.nskin)]
skins = [i for i, name in enumerate(names) if name != 'skin']
assert len(skins) == 262 and len(set(names)) == 263
cases = []
for trial in range(300):
    q = rng.uniform(*model.jnt_range[joints].T)
    d.qpos[model.jnt_qposadr[joints]] = q
    mj.mj_forward(model, d)
    mj.mjv_updateScene(model, d, opt, None, camera, mj.mjtCatBit.mjCAT_ALL, scene)
    index = rng.integers(model.skin_vertnum[skins])
    vertices = scene.skinvert.reshape(-1, 3)[scene.skinvertadr[skins] + index]
    # Convert source coordinates to the atlas convention.
    xyz = vertices[:, [1, 2, 0]] * [-1, 1, -1]
    assert np.isfinite(xyz).all() and not d.warning.number.any()
    cases.append(dict(angles={model.joint(j).name: a for j, a in zip(joints, np.degrees(q))},
                      index=index.tolist(), xyz=xyz.round(8).tolist()))
out.write_text(json.dumps(dict(seed=seed, names=[names[i] for i in skins], cases=cases),
                          separators=(',', ':')))
print(len(cases), 'MuJoCo poses,', len(skins), 'skin samples per pose')
