# Canine model comparison

Run `source("app.R")` with R 4.0+ and a WebGL2 browser. Choose **Compare models** next to Bones and Muscles. The first comparison downloads about 18 MiB from GitHub. **Add greyhound CT** downloads the 431 MiB original Figshare archive once and opens the left hindlimb. Allow about 1 GiB of temporary free space. The app stores reference files under `~/Documents/Vet_Anatomy_Lab_Simple`. A first download can pause the local Shiny session.

Drag to rotate all views together, scroll to zoom, or use **Caudal** to compare the gastrocnemius heads from behind. **Reset view** returns to a lateral view. Each source fills its own panel by default. **Shared scale** uses the same pixels per source metre after converting the specimen from millimetres. The camera still centers each model independently. Pose, breed, scan coverage and modeling conventions differ. Do not infer attachment accuracy from visual agreement.

## Sources and limits

- [Vet Atlas](https://github.com/Ketbome/vet-atlas) supplies the existing GLBs. Comparison uses the original atlas surfaces without experimental app overlays or shape edits. Some structures include modeled tendons. The original atlas may use a previously cached version.
- [MusculoskeletalDog](https://github.com/vittorione94/MusculoskeletalDog/tree/2e87897e78cc99ecfcab930869a5b68c0fb1605a) by Vittorio La Barbera and collaborators provides the Millard model manifest. The viewer reads 163 referenced bone STLs and 262 muscle material surfaces in the static rest pose. The latter include fascia and tendon pieces and differ from the 127 simulated muscle paths. The app does not run MuJoCo dynamics. See the [paper](https://arxiv.org/abs/2506.23768) and [MIT license](https://github.com/vittorione94/MusculoskeletalDog/blob/main/LICENSE).
- [John Hutchinson, Royal Veterinary College, reconstructed greyhound hindlimb](https://doi.org/10.6084/m9.figshare.7240529.v2), CC BY 4.0. The viewer reorients, rescales and colors three original left hindlimb STL segmentations. The archive ends before the full distal tendon paths. [Vet Atlas uses these same segmentations](https://github.com/Ketbome/vet-atlas/blob/main/scripts/lib/greyhound-hindlimb.ts), so this comparison shows how adaptation changes geometry. Independent anatomical validation still requires a separate specimen or dissection reference.

Private evaluation only. Third-party assets retain their own license terms. The repository contains code only. Keep downloaded model files out of Git.

## Browser regression check

In the checkout, start the app and run the test in a second terminal. The test exercises the optional CT download and saves screenshots outside the checkout.

```sh
Rscript -e 'options(shiny.port=3847, shiny.launch.browser=FALSE); source("app.R")'
```

```sh
python -m pip install playwright pillow
python -m playwright install chromium
CAPTURES=../captures python check_comparison.py
```

Set `CHROMIUM` to an existing Chromium executable or `ATLAS_URL` for another local port. The test checks the current surface inventory, nonblank panels, controls, laterality, mobile layout and return to the atlas. Inventory changes upstream may require a new review. These checks cover rendering and interaction only.

## Muscle and tendon stress tests

With the local app running as above, use Playwright 1.62 and Chromium for the browser checks. The test runner inserts assertions into the local page response for that session only. It grants the local app access to its Shiny WebSocket. Allow the CT download to finish on the first run.

```sh
python tests/browser.py groups ../groups.json
python tests/browser.py surfaces ../surfaces.json
```

- **Groups** exercises each of the 11 filters at 100 camera aspect ratios (119 for All muscles, one for every selectable entry). Each case checks selection, isolation, focus, skeleton visibility, hiding and restoration, including ownership of generated tendon components. The test also checks that the layer buttons start disabled and attempts to open Muscles immediately.
- **Surfaces** checks the geometry of all 115 atlas surfaces, 6 shoulder reconstructions, 20 calcaneal components, 106 attachment segments, 68 extrinsic and related components, 66 muscle bellies, 66 sets of connective ends, 66 illustrative fascial covers, 6 forearm previews, 20 hindlimb previews including the two plantar continuations, 6 fitted heel components, 12 experimental previews, 262 MusculoskeletalDog surfaces and 3 greyhound segmentations. It checks the 1.5 mm preview displacement limit and restoration of the original surfaces. For each surface, it renders 100 distinct directions to a WebGL target. Each 96 by 96 pixel silhouette must have at least one foreground pixel and leave its border clear. This isolates the geometry from material, lighting and occlusion. A thin surface can pass even if it is hard to see from some angles.

To exercise the upstream muscle paths separately, check out the same GitHub revision as the viewer. Run the following in a Python environment with MuJoCo support.

```sh
python -m pip install mujoco==3.17.0 numpy==2.6.0
git clone https://github.com/vittorione94/MusculoskeletalDog.git ../MusculoskeletalDog
git -C ../MusculoskeletalDog checkout --detach 2e87897e78cc99ecfcab930869a5b68c0fb1605a
python tests/paths.py ../MusculoskeletalDog/musculoskeletal_dog/models ../paths.csv
```

The path test evaluates 127 paths per variant (Millard and Sigmoid) at rest and in 99 seeded joint configurations. It checks finite outputs, path lengths against waypoint distances and agreement with actuator lengths and velocities. Both variants use the same sampled joint states. These synthetic poses test numerical behavior. They do not establish physiological movement, gait stability, collision clearance or anatomical accuracy. Each reported case counts once regardless of the number of assertions it contains.
