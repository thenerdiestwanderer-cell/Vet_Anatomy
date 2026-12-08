# Canine CT musculoskeletal prototype

Independent research prototype. Do not integrate into app.R without review. Only bones, skeletal muscles and associated tendons are in scope. Input volume and all derived meshes stay local pending rights review because this repository is public.

## Run
```sh
python3 -m pip install numpy scipy scikit-image trimesh matplotlib
python3 reconstruct.py /path/to/scan.nrrd output
```
Supports attached gzip, little-endian signed-short, LPS NRRD volumes as supplied. Slice overlays are intended for the current scan (zero-based indices 90–175). Preserves physical coordinates. Thresholds and components are candidates, not named anatomy. CT contrast and artifacts may remain. No muscle segmentation has been completed.

## Validation resources
- Greyhound CT with manual muscle segmentation and 39 musculotendon units: https://doi.org/10.3389/fbioe.2018.00162 ; https://figshare.com/projects/Limb_Kinematics_Kinetics_and_Muscle_Dynamics_During_the_Sit-to-Stand_Transition_in_Greyhounds_data/55904
- Canine thigh MRI segmentation benchmark (45 scans, 7 labeled muscles): https://doi.org/10.3389/fninf.2013.00027 ; confirm actual data access and reuse terms.
- NC State canine pelvic limb CT/MRI atlas: https://pubmed.ncbi.nlm.nih.gov/22360713/
- Beagle OpenSim attachment geometry: https://simtk.org/projects/dogmodel ; https://doi.org/10.1038/s41598-021-90058-0
- University of Minnesota dissection and cadaver planar anatomy: https://vanat.ahc.umn.edu/WebSitesCarn.html ; https://vanat.ahc.umn.edu/cadavSlabs/index.html

## Review gate
Separate bones manually, align atlas to individual bony landmarks rather than blindly transplant geometry, trace visible muscle boundaries in source CT, compare origins/insertions and neighboring structures against dissection and independent atlas, and label inferred portions. Never present a muscle or tendon as CT-derived if not resolved. Laterality must be verified against scan orientation and specimen. No scientific validation or clinical use claimed.
