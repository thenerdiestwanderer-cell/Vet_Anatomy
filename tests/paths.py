"""Exercise the two upstream MuJoCo variants independently of the static viewer."""
import csv
import sys
from pathlib import Path
import mujoco as mj
import numpy as np


def check(path, writer):
    model = mj.MjModel.from_xml_path(str(path))
    data = mj.MjData(model)
    n = model.ntendon
    names = [model.tendon(i).name for i in range(n)]
    assert n == model.nu == model.na == len(set(names)) == 127
    assert all(model.actuator(i).name == names[i] for i in range(n))
    assert np.all(model.actuator_trntype == mj.mjtTrn.mjTRN_TENDON)
    assert np.array_equal(model.actuator_trnid[:, 0], np.arange(n))
    joints = np.flatnonzero(model.jnt_limited)
    assert len(joints) == 73 and np.all(model.jnt_type[joints] == mj.mjtJoint.mjJNT_HINGE)
    lo, hi = model.jnt_range[joints].T
    rng = np.random.default_rng(71337)
    lengths = []
    failures = [[] for _ in names]
    for case in range(100):
        mj.mj_resetData(model, data)
        # One rest pose plus varied joint positions, velocities and excitations.
        if case:
            data.qpos[model.jnt_qposadr[joints]] = rng.uniform(lo, hi)
            data.qvel[model.jnt_dofadr[joints]] = rng.uniform(-1, 1, len(joints))
            data.ctrl[:] = rng.uniform(0, 1, n)
            data.act[:] = rng.uniform(0, 1, n)
        mj.mj_forward(model, data)
        assert not data.warning.number.any(), (case, data.warning.number)
        lengths.append(data.ten_length.copy())
        coordinates = data.wrap_xpos.reshape(-1, 3)
        for i, (start, count) in enumerate(zip(data.ten_wrapadr, data.ten_wrapnum)):
            points = coordinates[start:start+count]
            # A wrapped path may be longer than the chords joining its contact sites.
            chord = np.linalg.norm(np.diff(points, axis=0), axis=1).sum()
            values = [data.ten_length[i], data.ten_velocity[i], data.actuator_force[i],
                      data.actuator_length[i], data.actuator_velocity[i], data.act_dot[i]]
            if not (count >= 2 and np.isfinite(values).all() and
                    0 < chord <= data.ten_length[i] + 1e-8 and
                    abs(data.actuator_length[i] - data.ten_length[i]) < 1e-8 and
                    abs(data.actuator_velocity[i] - data.ten_velocity[i]) < 1e-8):
                failures[i].append(case)
    for name, values, bad in zip(names, np.array(lengths).T, failures):
        writer.writerow([path.stem, name, 100-len(bad), len(bad), min(values), max(values), bad])
        if bad:
            print(name, bad[:6])
    count = sum(map(len, failures))
    print(path.stem, n*100-count, 'passed,', count, 'failed')
    return count


if __name__ == '__main__':
    with open(sys.argv[2], 'w', newline='') as out:
        report = csv.writer(out)
        report.writerow(['model', 'path', 'passed', 'failed', 'min_m', 'max_m', 'failed_cases'])
        errors = sum(check(Path(sys.argv[1]) / f'dog_muscles_{variant}.xml', report)
                     for variant in ['Millard', 'Sigmoid'])
    sys.exit(bool(errors))
