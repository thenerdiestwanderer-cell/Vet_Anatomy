import argparse, gzip, re, json
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
from skimage.measure import marching_cubes
import trimesh

def run(path,out):
    out=Path(out); out.mkdir(parents=True,exist_ok=True)
    with open(path,'rb') as f:
        assert f.readline().startswith(b'NRRD')
        h={}
        for line in f:
            if not line.strip(): break
            if b':' in line and not line.startswith(b'#'):
                k,v=line.decode().split(':',1); h[k.strip()]=v.strip()
        assert h['type']=='short' and h['encoding']=='gzip' and h['endian']=='little'
        assert h['space']=='left-posterior-superior' and 'data file' not in h
        a=np.frombuffer(gzip.decompress(f.read()),dtype='<i2').reshape(tuple(map(int,h['sizes'].split()))[::-1])
    d=np.array([[float(i) for i in t.split(',')] for t in re.findall(r'\(([^)]+)\)',h['space directions'])]); o=np.array([float(i) for i in h['space origin'].strip('()').split(',')])
    step=np.linalg.norm(d,axis=1)[::-1]
    mask=np.zeros(a.shape,bool)
    for k,s in enumerate(a):
        lab,n=ndi.label(s>-350); sizes=np.bincount(lab.ravel()); sizes[0]=0
        body=np.zeros(s.shape,bool)
        for i in np.flatnonzero(sizes>=80):
            comp=ndi.binary_fill_holes(lab==i)
            if ndi.distance_transform_edt(comp,sampling=step[1:]).max()>=4: body|=comp
        mask[k]=body & (s>=350)
    lab,n=ndi.label(mask); sizes=np.bincount(lab.ravel()); sizes[0]=0
    clean=sizes[lab]>=80
    np.savez_compressed(out/'bone_candidates.npz',mask=clean,directions=d,origin=o)
    del lab
    field=ndi.gaussian_filter(clean.astype(np.float32),sigma=(.35,.7,.7))
    v,f,_,_=marching_cubes(np.pad(field,1),.43); v-=1
    xyz=v[:,::-1]@d+o
    mesh=trimesh.Trimesh(vertices=xyz,faces=f,process=False); mesh.fix_normals(); mesh.export(out/'bone_candidates.stl')
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    ids=np.linspace(90,min(175,len(a)-1),12,dtype=int) if len(a)>90 else np.linspace(0,len(a)-1,12,dtype=int)
    fig,axes=plt.subplots(3,4,figsize=(15,11))
    for ax,k in zip(axes.flat,ids):
        ax.imshow(a[k],cmap='gray',vmin=-100,vmax=200)
        if clean[k].any(): ax.contour(clean[k],levels=[.5],colors=['cyan'],linewidths=.45)
        ax.set_title(f'Slice {k}: soft-tissue window'); ax.axis('off')
    fig.tight_layout(); fig.savefig(out/'review_slices.png',dpi=125); plt.close(fig)
    report=dict(shape_zyx=list(a.shape),spacing_zyx_mm=step.tolist(),raw_candidate_voxels=int(mask.sum()),retained_voxels=int(clean.sum()),component_count=int((sizes>=80).sum()),vertices=len(v),faces=len(f),status='Candidate only; contrast may remain; no named bone or muscle labels validated')
    (out/'audit.json').write_text(json.dumps(report,indent=2)); print(json.dumps(report,indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser(); p.add_argument('nrrd'); p.add_argument('out'); args=p.parse_args(); run(args.nrrd,args.out)
