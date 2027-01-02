# Canine anatomy lab preview

Use R 4.0+ with Shiny and a WebGL2 browser. From the checkout run `source("app.R", encoding="UTF-8")` and choose **Anatomy lab**. The single-file app can also run from a raw GitHub URL. Keep third-party model files, local images and review records outside this repository. For private, noncommercial evaluation.

## What to explore

Choose **Muscles → Rebuilt muscles and tendons only** or set `options(vet.rebuilt=TRUE)` before sourcing the app. This view retains the skeleton, fitted limb units (including modified atlas bellies), shoulder and heel candidates, extrinsic muscles and modeled tendon paths. Untouched muscles are hidden. Some tendons appear disconnected where the corresponding source belly is hidden. Clear the checkbox to return to the normal atlas. Source review takes precedence.

The rebuilt view pairs existing tendon paths with 18 fitted bellies. Each side includes biceps brachii, brachialis, the long, medial and lateral triceps heads, rectus femoris and the three vasti. The accessory triceps was already present. Use **Major thoracic limb muscles** or **Major pelvic limb muscles** to narrow the list. Tendon paths stay selectable separately.

The fitted copies use the registered Vet Atlas surface and 19 relative sections measured on the two MusculoskeletalDog skins. The long triceps uses the unnumbered skin. The right lateral head uses the upstream spelling `m_tricepsbrachii_lateral_R.skn`. The fit adjusts cross-sectional size by at most 9% and 1.5 mm before a separate medial contour correction on the long triceps clears ribs 2 and 3. The color transition estimates the junction. Existing bone contacts, guide points and the colored boundary require independent review. A contact test cannot identify a tuberosity or establish a tendon footprint.

### Hindlimb muscle to tendon transitions

Set `options(vet.rebuilt="junctions")` before sourcing the app to open the left biceps femoris. The muscle group menu offers eight close-ups per side. Each view starts with bones on for the selected hindlimb. Uncheck Bones to see the isolated soft tissues.

The [thigh references below](#caudal-and-medial-thigh) guided 14 transitions on each side. The rebuilt surface tapers toward the tendon and the biceps patellar and semitendinosus tibial roots widen near the belly. Widening the gracilis root produced a fold, so its fan spreads on the belly alone. Reach, width, contour and color are modeling estimates. Neither the superficial screenshots nor the comparative models establish the exact boundary in this dog. Independent review is pending.

### Calf and heel

Use the Gastrocnemius and Superficial digital flexor views on either side with the hindlimb preview enabled. The same [reference set](#caudal-and-medial-thigh) informs the calf. NC State and Minnesota describe the accessory contributions, the paired gastrocnemius heads and the flexor crossing the heel. The RVC segmentation separates the heads while MusculoskeletalDog groups them. The fitted Vet Atlas retains both heads. Greyhound proportions and the supplied lateral view help assess the silhouette. The [ultrasound study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6131973/) informs the broad surface transition. The flare and convergence point are estimates. The flexor continues beyond the calcaneus.

### Caudal and medial thigh

The biceps femoris comparison uses the sources below. The lateral patellar contribution fans out near the belly. Its isolated strip approximates continuity with fascia lata and the lateral stifle fascia. A discrete tendon footprint on the patella has not been verified. The caudal fibers enter a separate crural fascial contribution that narrows toward the heel. Only these functional portions are modeled. The greyhound segmentation separates upper and lower biceps regions, while MusculoskeletalDog includes a tendon skin. Neither supplies a measured width for this animal. The tibial expansion remains unresolved.

Select **Thigh** in the rebuilt view. Each side has eight additional fitted bellies. Biceps femoris contributes a lateral sheet toward the patella, semitendinosus and gracilis have separate tibial attachments, and all three preserve their heel anchors. Semimembranosus has femoral and tibial attachments. Cranial sartorius approaches the patella, while caudal sartorius retains its source tibial end. Pectineus has a thin femoral path. The adductor remains a single unit. The overlay does not resolve every fascial slip, pelvic origin or adductor subdivision. The new estimates do not enter the source atlas audit.

| Resource | Comparison |
|---|---|
| [NC State caudal and medial thigh](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-2-muscles-of-the-pelvis-and-thigh-caudal-and-medial-thigh/) | Two semimembranosus endpoints, the two sartorius parts and the thin pectineus tendon. |
| [NC State lateral thigh](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/) | Lateral fascia lata blending into the biceps contribution. |
| [NC State crus](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-5-muscles-of-the-crus-craniolateral-and-caudal-groups/) | Lateral biceps and medial semitendinosus and gracilis paths. |
| [Minnesota proximal pelvic limb](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-proximal-pelvic-limb/) | Adductor deep to gracilis. Combined adductor representation limits subdivision review. |
| [Minnesota distal pelvic limb](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-3-distal-pelvic-limb/) | Three minor heel contributions alongside gastrocnemius and superficial digital flexor. |
| [Canine and equine fascia study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6875949/) | Canine lateral biceps and medial gracilis fascia at the stifle. Only a narrow functional portion is represented. |
| [Greyhound pelvic architecture](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644771/) | Relative biceps femoris bulk and differences among hamstrings. Breed-specific sizes were not transferred. |
| [RVC greyhound models](https://doi.org/10.6084/m9.figshare.7240529.v2) | Separate sartorius surfaces and one adductor surface in the segmentation archive. Used for comparison only. |
| [Vet Atlas](https://github.com/Ketbome/vet-atlas) | Rest-pose bone and muscle geometry. Original gaps guided review of the distal attachments. |
| [MusculoskeletalDog](https://github.com/vittorione94/MusculoskeletalDog) | Relative profiles. The more cranial, shorter numbered sartorius skin supplies the cranial estimate. Magnus is a proxy for the combined adductor. |
| User-supplied lateral dog screenshots | Qualitative silhouette and patellar region. They cannot establish deep medial footprints. The private hindlimb Word guide was unavailable. |

The automated checks cover the end rings and shafts of all fourteen new paths, heel anchor continuity, and camera framing. They cannot establish anatomical correctness.

### Evidence for the upper arm and quadriceps

These sources support different questions across the batch. They do not independently validate model coordinates.

| Resource | Use and limitation |
|---|---|
| Private forelimb mock practical | Check the olecranon target, elbow actions and nerve assignments. |
| Private small-animal musculoskeletal slides | Check all four triceps heads and the opposite shoulder actions of biceps and long triceps. |
| Private forelimb neurovascular slides | Check the musculocutaneous supply of the elbow flexors and radial supply of triceps. No nerve geometry added. |
| User-supplied labeled shoulder and arm view | Compare visible biceps, brachialis and triceps layering qualitatively. A projected view cannot set attachment depth. |
| [NC State arm dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/) | Distinguish the two canine flexor insertion branches and triceps attachment. |
| [NC State cranial thigh dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-2-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/) | Distinguish pelvic and femoral origins and the patellar attachment. |
| [Minnesota proximal forelimb](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-3-proximal-limb/) | Check the common triceps tendon and the deeper accessory head. |
| [Minnesota proximal pelvic limb](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-proximal-pelvic-limb/) | Check the medial and lateral vasti around intermedius and rectus femoris cranial to it. |
| [Greyhound thoracic limb study](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644772/) | Biceps and brachialis have different fascicle lengths. A common elbow action cannot establish the same fiber pattern. |
| [Greyhound pelvic limb study](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644771/) | The four quadriceps heads have distinct architectural measurements. Do not impose greyhound dimensions on the atlas. |
| [Vet Atlas](https://github.com/Ketbome/vet-atlas) | Registered source surfaces and baseline bone contacts, including the original triceps rib crossings. |
| [MusculoskeletalDog](https://github.com/vittorione94/MusculoskeletalDog) | Relative cross-sectional profiles for each fitted belly. |

Run `python tests/browser.py rebuilt /tmp/rebuilt.json` against the running app with ATLAS_URL and CHROMIUM set to check visibility and isolation.

### Exploring the atlas

Select a bone or muscle in the atlas before opening **Anatomy lab** to inspect that surface in Review. For a grouped gastrocnemius, Review opens the medial head on the selected side. Choose a specific head in the atlas source review to open it directly. Move selects a joint in the corresponding region when available. Its example pair can differ from the selected muscle. Opening the left calf CT comparison from Dissect keeps your section, hidden surfaces and local photo in the underlying lab until you close it.

- **Review** shows a muscle or candidate alongside its target bones or adjacent tendon segments. Choose **Check atlas** to examine the loaded rest geometry and **Save report** for the full JSON. The first check uses [three-mesh-bvh 0.8.3](https://github.com/gkjohnson/three-mesh-bvh/tree/v0.8.3). Allow a minute or more on slower machines.
- **Extrinsic** shows estimated muscle and tendon courses for both sides of the neck, trunk and pelvis. Choose a muscle or trace an individual part.
- **Fibers** isolates each available head. The 115 original surfaces retain their positions. Short line segments follow the estimated direction field, with a smooth color transition driven by the fourth fiber attribute. Candidates without that field have no synthetic fibers. The fascia lata region in Move uses a named source surface. Separate aponeurosis geometry remains unavailable in Move.
- **Move** uses the [pinned MusculoskeletalDog model](https://github.com/vittorione94/MusculoskeletalDog/tree/2e87897e78cc99ecfcab930869a5b68c0fb1605a). Select either side, adjust the joint, or play a cycle. XML joint frames and SKN weights drive the bones and soft tissue. Rust and teal identify examples of opposing actions. The rust readout measures change in straight endpoint distance. It omits wrapping, muscle force and activation. The three gaits illustrate timing without contact dynamics or clinical calibration.
- **Dissect** supports click selection, removal, undo, transparency, approximate depth groups and three clipping planes. A cut exposes open surfaces. The CT control opens the existing [comparison](COMPARISON.md) for three left calf segmentations. There is no diagnostic slice stack.
- **Study** covers attachments, actions, nerves, selected arterial examples, regional clinical context, and self-tests. Tendon segments use continuity and function questions. **Compare a specimen photo** reads JPEG, PNG and WebP images directly, or from a ZIP or DOCX. It reads archives up to 512 MiB and embedded images up to 32 MiB each. The browser drops its references when you clear or close the lab. It does not submit the file to Shiny, retain labels from a Word layout or register photos to 3D coordinates.

The study cards are provisional. Compare the dog-specific sections in the [NC State dissection guide](https://ncstate.pressbooks.pub/unit2musculoskeletal/) and [Minnesota lab guide](https://open.lib.umn.edu/dogcatanatomylabguide/). A regional artery list does not establish each muscle's blood supply. Treat origins, insertions, layers and branch assignments as review targets.

## Deep elbow and forearm additions

Open **Anatomy lab → Review** and select a left or right anconeus, accessory head of triceps brachii, supinator or pronator teres. The first two extend the elbow. Compare the supinator on the cranial proximal radius with the pronator teres on the medial radius. Use **Dissect** to remove overlying muscles.

The four pairs use 19 cross-sections from each side of [MusculoskeletalDog](https://github.com/vittorione94/MusculoskeletalDog/tree/2e87897e78cc99ecfcab930869a5b68c0fb1605a). The mean normalized width and thickness profiles are reproducible with `tests/extrinsic_profiles.py`. Atlas dimensions, routes, attachment widths and the accessory head's tendon transition are estimates. Check [NC State's canine elbow](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/) and [forearm dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__-2/). The anconeus samples only its lateral origin. The separate triceps attachment preview still covers three original heads. The source checklist and Move rig remain unchanged.

Each surface is counted once under Atlas. Check neighboring muscles for overlap, especially at the humeral neck and the proximal radius. Bone clearance alone cannot establish the correct depth or footprint.

## Assess the model in R

Run `source("app.R", encoding="UTF-8", keep.source=TRUE)` from the checkout. For the raw GitHub version use the same arguments with the raw URL. Open **Anatomy lab → Assess**. The first visit checks the geometry and loads the movement reference. Allow time for the scan. If the movement download fails, the other groups remain available. Reopen Assess to retry. Use the default model for review. A change to the heel or shoulder landmarks requires reopening the default model.

1. Start at **Extrinsic junctions → Latissimus dorsi (left) · end**. Rotate the model, choose **See through belly** to inspect the taper underneath the traced surface, then compare **Start** and **End**. **Swap side** opens the other side where a matching part exists. Each side and end has its own record.
2. Choose **Compare a specimen photo** to open a local image, ZIP or DOCX. Verify the species, side, view and layer. Follow the attachment from the muscle belly into its tendon or sheet. Compare shape and course with a separate specimen or dissection. A reference used to build a part can help with orientation. It cannot independently validate that part.
3. Choose **Looks right** for a visual impression, or **Needs correction** and record the specific landmark and discrepancy. For example, describe whether the tendon reaches the wrong digit or the transition extends past a named bone. Use **Independently confirmed** only after checking the actual surface and resolving flags. Record the reviewer, date, stable source and figure or specimen ID, specific landmarks and findings. Attest to the comparison. The app cannot judge whether the evidence is adequate.
4. Press **Record assessment** for each structure. Choose **Next pending** to move through the current group. **Progress by group → Next atlas flag** cycles through the flagged source entries. Only independent confirmations count toward the six separate 96% requirements. A progress total measures documentation coverage. Changing a decision to **Pending** and recording it removes that entry.
5. Choose **Save review file** before quitting. Verify the JSON download. Use **Resume** on the same version to reopen the file. Photos are excluded. Notes stay in the current browser tab until you download a file. Keep the file private. A different app or atlas revision invalidates the file. Conflicting decisions require reconciliation before combining reviews.

The assessment covers available surfaces only. The original atlas checklist still identifies omissions. Movement entries show the pinned rest surfaces. Check relevant joint behavior in **Move** as well. Software checks, a general statement of approval and teaching notes do not verify the anatomical landmarks on a particular model.

### Review priorities for the current rest model

| Area | Observed on the model | What to check independently |
| --- | --- | --- |
| Heel | At the first section past half the gastrocnemius trunk length, its shortest opposing diameter was about 4.07 mm on both sides. The superficial digital flexor measured about 1.83 mm at the nearest center height, within 0.31 mm. | [Greyhound dissection and ultrasound](https://pubmed.ncbi.nlm.nih.gov/16229435/) found 2.4–3.2 mm thickness at mid-tendon. Check the cross-section level, scan plane, tendon grouping and animal size. The reconstructed wrap and trunk have different paths. These are review priorities without a diagnostic cutoff. |
| Stifle | In the model's lateral projection, patellar ligament endpoints span 25.83 mm and the two patellar tendon contact points span 15.38 mm. Their ratio is 1.68. Using vertical bone extrema changes the estimate to 1.40. | Verify both patellar poles and the tibial tuberosity on a matched projection. The [measurement protocol](https://pmc.ncbi.nlm.nih.gov/articles/PMC10257465/) and [weight-group study](https://pubmed.ncbi.nlm.nih.gov/31756752/) illustrate the effect of landmark definitions and subject size. The model estimates do not establish patellar alignment. |
| Elbow | Both ulnar slips end on the proximal ulna. Contact alone does not locate the ulnar tuberosity. | Follow both heads relative to the medial coronoid process and radial head using a separate specimen. See the [canine biceps and brachialis cadaver study](https://pubmed.ncbi.nlm.nih.gov/20422120/). |

## Extrinsic muscles and related pelvic attachments

### Open a tendon directly

On the first page select **Tendon close-up**. In R, setting `options(vet.tendons=TRUE)` before sourcing the app opens that same view at startup. The two shortcuts in **Extrinsic** take you to the latissimus dorsi at the humerus and the psoas major at the common iliopsoas tendon. Both retain the selected side. Switch **Muscle–tendon interface** to **See through the belly** to inspect the internal contact. **Assess** has the review form.

For a left dorsolateral view of the latissimus origin, set `options(vet.tendons="back")` before sourcing the app, or select **Extrinsic → Latissimus dorsi → Start junction**. The thin sheet represents the functional thoracolumbar fascia. The vertebrae provide context for the dorsal midline. The sheet extent and muscle boundary are estimates on this skeleton. The two sides remain separate for selection. Individual caudal rib slips are unresolved. Select **End junction** to inspect the humeral tendon.

**Review → Original surfaces** and **Fibers** show the selected atlas structure. An isolated triceps head in these views is an intrinsic muscle. **Move** displays the separate MusculoskeletalDog simulation. The extrinsic reconstruction appears in **Extrinsic** and the corresponding **Assess** entries.

Open **Anatomy lab → Extrinsic** and choose a region, side and muscle. **Trace a part** isolates an individual head, slip or the common iliopsoas tendon. **Zoom to start** and **Zoom to end** follow the course in model order. **Fit view** returns to the full course. With **Skeleton** set to **Auto**, the app hides bone in tight close-ups of serratus, rhomboideus and quadratus lumborum. **Fit view** and the start and end course views restore the regional skeleton. Choose a manual skeleton option to keep regional bones, attachment bones or soft tissue alone throughout.

### Inspect the interface

1. Select **Latissimus dorsi** and choose **End junction**. Turn on **Trace estimated junctions** to follow the uneven line where the flat tendon meets the belly.
2. In **Muscle–tendon interface**, choose **See through the belly**. The ivory sheet extends under the red muscle beyond the traced line. Compare **Reveal tendon and attachment sheets** with **Muscle belly alone** to inspect both sides of the same internal contact.
3. On the hindlimb select **Iliopsoas**, then **Psoas major** or **Iliacus**. Choose **End junction**. Each belly converges on the same short tendon, which remains visible unless you isolate muscle alone. Selecting the free tendon itself shows its modeled length and disables the belly controls.
4. Use **Start junction** to inspect the opposite end. A single part reports the near and far limits of the surface line in millimetres along the modeled centerline from that end. This range describes an oblique boundary. The internal extension is recorded separately.

### What to look for

| Region | Parts on each side | Comparison |
| --- | ---: | --- |
| Dorsal shoulder | 5 | Cervical and thoracic trapezius reach the scapular spine. The three rhomboideus parts reach the dorsal border. |
| Neck and arm | 4 | The two cleidocephalicus parts meet cleidobrachialis at a fibrous intersection. Omotransversarius runs from the atlas toward the acromion. |
| Chest and back | 5 | Compare the two superficial pectoral parts at the humeral crest with deep pectoral paths toward the two tubercles. Follow the flat latissimus insertion to the medial humerus. |
| Muscular sling | 13 | Follow five cervical and eight rib slips of serratus ventralis to the medial scapula. |
| Hip flexor | 3 | Psoas major and iliacus meet a short common tendon at the medial approach to the lesser trochanter. |
| Lumbar support | 2 | Psoas minor ends near the iliopubic eminence. Quadratus lumborum approaches the iliac crest. Neither crosses the hip. |
| Adjacent sacral attachments | 2 | Compare the superficial gluteal aponeurosis at the third trochanter with the piriformis tendon at the greater trochanter. |

The thoracic limb has a muscular sling. The pelvic limb has a bony connection at the sacroiliac joint. The pelvic view separates the direct lumbar contribution to the hip flexor from the sublumbar stabilizers and adjacent gluteal muscles.

### Canine shoulder and hip landmarks

In **Study**, select an atlas muscle to see the origin, insertion and sources. In **Extrinsic**, trace one part to distinguish its modeled path from the anatomical target. In **Assess**, compare the same side and switch between **Start** and **End**. A muscle can meet a shared tendon well before the tendon reaches bone.

| Muscle | Origin to look for | Distal attachment to follow |
| --- | --- | --- |
| Latissimus dorsi | Broad thoracolumbar fascia over the last seven or eight thoracic and the lumbar spines, with slips at the last two or three ribs | Follow the flat tendon toward the axilla. It joins teres major at the teres major tuberosity on the proximal medial shaft of the humerus. |
| Teres major | Caudal angle and adjacent proximal caudal scapular border, with fibers from subscapularis | From the medial side, follow the fibers into the latissimus tendon at the same tuberosity. |
| Teres minor | Infraglenoid tubercle and distal third of the caudal scapular border. Thin aponeurotic fibers extend farther along the border. | Look deep to deltoideus beside infraspinatus. Follow the separate attachment to the teres minor tuberosity beside the proximal end of the tricipital line on the lateral humerus. |
| Psoas major | Ventral lumbar bodies and transverse processes, including the L2 and L3 transverse processes. Follow the additional L3–L7 connections via the aponeurosis shared with quadratus lumborum. | Joins iliacus in the common iliopsoas tendon at the lesser trochanter, just distal to the hip joint on the medial femur. |
| Iliacus | Smooth ventral ilium between the arcuate line and lateral border | Follow its contribution to the common tendon. In the ventromedial ultrasound view, iliacus lies deep to the tendon and psoas major superficial to it. |

**Humeral comparison.** In **Extrinsic → Latissimus dorsi → Compare insertions**, the center of the fitted latissimus rim and the teres major guide point are approximately 12.1 mm apart on each side at default settings. This is a model discrepancy, not a measured separation in a dog. [MusculoskeletalDog models](https://github.com/vittorione94/MusculoskeletalDog/tree/2e87897e78cc99ecfcab930869a5b68c0fb1605a/musculoskeletal_dog/models) supply a latissimus skin and a teres major terminal site on the upper arm in both Millard and Sigmoid. Neither defines a separate latissimus terminal site. In the Millard bind pose, subtract the humerus geom position from the ipsilateral teres major terminal site in upper-arm coordinates. The nearest latissimus skin vertex with upper-arm weight above 0.5 is about 1.18 mm away bilaterally. This proximity cannot establish the shared tendon footprint or supply coordinates for a different skeleton.

**Model limitations.** The extrinsic latissimus and atlas teres major candidate have separate terminal patches. Their contact farther up the arm does not demonstrate a shared insertion. The extrinsic psoas major uses one L2 anchor. L3 is visible for comparison and the lumbar aponeurosis is missing. Both hip bellies join the modeled tendon, but the exact footprint on this femur and the limits of the muscle fibers remain unverified. The movement model is a different dog.

**Compare the shoulder.** Open **Tendon close-up → Compare muscles**. Switch **Shoulder layers** without rotating to trace the underlying teres major in teal. **Compare insertions** looks at the medial humerus. Use **Compare muscles** again before selecting the purple teres minor for a lateral view. The layer controls use the current atlas candidates. Their outlines and their attachment levels need independent review.

**Evidence for placement**

- [Evans and de Lahunta, *Guide to the Dissection of the Dog*, 8th ed.](https://shop.elsevier.com/books/guide-to-the-dissection-of-the-dog/evans/978-0-323-39165-8), chapter 2. Compare figures 2-14 and 2-16 for latissimus and teres major, 2-13 and 2-16 for teres minor, and 2-49 through 2-51 and 2-57 for iliopsoas. The book describes a broader lumbar origin than the current L2 anchor.
- [Shahar and Milgram, 2005](https://pubmed.ncbi.nlm.nih.gov/15562505/) measured forelimb origins and insertions in four dogs using bone-based coordinate systems. The abstract establishes the method. Transferring coordinates requires matching the bone frames and scale. The shared tendon description comes from the [NC State teres major dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/) and [Edge-Hughes, 2004, conference proceedings, Anatomy](https://caninefitness.com/docs/Teres-Major.pdf).
- [Pavletic and colleagues, canine flap case report, Discussion](https://avmajournals.avma.org/view/journals/javma/246/2/javma.246.2.226.xml) describes the caudal rib fascia. [NC State, Latissimus dorsi](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-3-extrinsic-thoracic-limb-muscles-mm/) identifies the main fascial origin and humeral target.
- [Paiva, 1946](https://revistas.usp.br/rfmvusp/en/article/view/62166) dissected 101 canine forelimbs. The paper studies the **scapular origin** of teres minor, including the aponeurosis and short tendon. The [NC State teres minor dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/) identifies its humeral insertion and the surrounding muscles.
- [Cannon and Puchalski, 2008](https://pubmed.ncbi.nlm.nih.gov/18720772/) checked ultrasound localization with dye and dissection in five canine cadavers. L3 and the common insertion were consistently identifiable. L2 was harder to image. [Sack et al., 2023, introduction](https://pmc.ncbi.nlm.nih.gov/articles/PMC10291697/) describes the additional lumbar connections. The study of 72 agility dogs focused on injuries.
- [Todd-Donato et al., Figure 2A–C](https://avmajournals.avma.org/view/journals/ajvr/87/4/ajvr.25.11.0404.xml) compares ultrasound, dissection and MRI. Use the transverse MRI for the lesser trochanter and the oblique plane to follow the curved tendon. The [NC State pelvic dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/) locates the iliacus origin and places the distal iliopsoas between pectineus medially and rectus femoris laterally.

### Evidence and limits

- [NC State thoracic limb dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-3-extrinsic-thoracic-limb-muscles-mm/) describes each of the eight groups. In dogs the superficial pectorals attach to the proximal humerus. The original imported surface extends into the forearm. The new reconstruction stops at the humeral crest. The original atlas also lacks a rhomboideus entry.
- [NC State pelvis and thigh dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/) describes the iliopsoas convergence and the two gluteal insertion targets. The model uses the approximate level of the greater trochanter for the end of the superficial gluteal belly. An aponeurosis continues toward the third trochanter.
- [Canine iliopsoas ultrasound](https://pmc.ncbi.nlm.nih.gov/articles/PMC12983956/) reported a median tendon length of 13.5 mm (range 2.3–32.1 mm) in dogs screened as presumptively normal. The model uses that median as a guide to the free segment. The fitted curve measures about 13.7 mm on each side. Observer agreement was limited. The chosen length and insertion width remain estimates for this skeleton.
- [Greyhound forelimb architecture](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644772/) and [pelvic limb architecture](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644771/) provide context for muscle belly shape and fascicle length. They do not locate the individual junctions in this dog.
- [Psoas minor attachment](https://onlinepethealth.com/what-do-we-really-know-about-iliopsoas-strain/), [quadratus lumborum relations](https://pmc.ncbi.nlm.nih.gov/articles/PMC8532639/) and [canine sublumbar anatomy](https://pubmed.ncbi.nlm.nih.gov/32014397/) inform the pelvic support paths.

The model has 33 muscle parts per side and two free iliopsoas tendons. Each muscle part has a closed belly and two closed connective ends. The 132 contact zones include short direct attachments, fibrous intersections, raphes, fascial sheets and tendons. Each zone has a tapered inner surface shared by the two adjoining tissues. The line traces its outer edge. Fascia appears only where it provides attachment, transmits force or holds a tendon in position. For example, the latissimus dorsi takes origin from the thoracolumbar fascia. There is no decorative covering.

The reconstruction uses relative width and thickness from six paired [MusculoskeletalDog](https://github.com/vittorione94/MusculoskeletalDog/tree/2e87897e78cc99ecfcab930869a5b68c0fb1605a) rest skins. They correspond to latissimus dorsi, omotransversarius, psoas major, iliacus, psoas minor and superficial gluteal. The profile script samples 19 planes perpendicular to each skin's long axis. In each section it measures the largest chord and the span perpendicular to it, normalizes each series to its own peak and averages the sides. The hip flexor profiles reserve 13.5 mm for the modeled common tendon. The renderer blends the profiles with the atlas sections, limits expansion and preserves the fitted end rings. Other muscles retain atlas-based sections. Differences in animal size, breed, pose and segmentation can still affect these estimates.

The model treats a flat sheet, a cord and a direct attachment differently. Sheet thickness tapers more than width, cords narrow on both axes and direct attachments keep a short cuff. The estimated junction line follows the visible surface. The fine strands are a visual aid. The test suite checks the outer surface and the buried contact together for intersecting nonadjacent triangles within each reconstructed muscle part.

The app starts from hand-placed sections in the pinned skeleton's rest frame. It looks for a rise in section area in a limited region near each attachment. Broad sheets and short direct attachments use separate estimates. Staggered fiber endings, depth and width are modeled. None has been segmented from a specimen. Broad origins and multi-level attachments are simplified. Tight spacing between the source scapula and ribs limits the cranial rib slips to short dorsal paths. The model omits individual fascial planes, dynamic wrapping and muscle-to-muscle clearance checks. **Review**, **Dissect**, **Study** and **Move** retain their original datasets. The original atlas checklist still reports the missing source rhomboideus.

**Check atlas** exports the `extrinsic` records and their `interfaces`. Each bone end fits a center and 32 rim positions to the selected bone. The fit projects along the direction of approach, narrowing the rim when needed. At shared intersections the check compares 33 corresponding positions. The shaft check excludes triangles touching the terminal rings for assigned bones. Other bones are tested against the complete mesh. Each internal surface has 352 triangles. The check compares the opposing faces, measures the trace distance and tests for bone crossings. Gaps over 0.05 mm, collapsed faces, missing expected connections and unexpected bone crossings raise flags. These checks measure construction and continuity. Only independent anatomical evidence can establish the landmark and tissue extent.

## Muscle–tendon junctions and origins

In **Review → Tendon attachments**, choose **Forelimb origins and junctions** or **Hindlimb origins and junctions**, then choose a side and a structure. **Zoom to junction** focuses the red-to-ivory transition. Turn **Trace estimated junction** off to see the surface underneath. **Zoom to origin** shows the selected connection in teal. **Fit view** shows the whole unit. Switch off **Show estimated paths** to compare against the original surface. From a paw insertion, **Zoom to junction** opens that muscle's origin view.

This preview covers seven forearm and nine lower hindlimb muscles or heads per side. The 40 origin connections represent sample locations on broad attachments. Their width, thickness, course and exact bone footprints are estimates. Bones and muscle bellies can still overlap in the source. A continuous connection can be in the wrong anatomical place.

### Evidence for the transition

The [canine cadaver study of 68 thoracic limbs](https://pmc.ncbi.nlm.nih.gov/articles/PMC10561507/) measured tendons from the myotendinous junction to insertion. Table 2 reports the following lengths. The shorter and longer radial tendons share the same imported muscle surface.

| Tendon | Mean ± SD in mm |
| --- | --- |
| Radial carpal extensor to metacarpal II | 137.9 ± 17.8 |
| Radial carpal extensor to metacarpal III | 90.8 ± 13.0 |
| Common digital extensor to II | 191.5 ± 19.0 |
| Common digital extensor to III | 242.5 ± 24.2 |
| Common digital extensor to IV | 254.7 ± 24.6 |
| Common digital extensor to V | 209.3 ± 20.7 |

For each side, the app approximates the olecranon-to-styloid distance using the extrema of the ulna in the pinned pose. It scales the published lengths and SD by this distance divided by the study mean of 214.6 mm. It subtracts the modeled length of the distal slip and follows the remaining distance proximally along section centers. Surface position interpolates between slips. The contour marks the midpoint of an illustrative blend. On one face of each of these two bellies the visible tendon extends up to 9 mm farther proximally. This display estimate leaves the reference lengths unchanged. It does not separate individual fascicles. The scaled SD describes specimen variation. It is separate from the rendering width.

For the other fourteen muscles or heads per side, the starting level follows the taper of the imported or fitted belly. The [thoracic limb](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644772/) and [pelvic limb](https://pmc.ncbi.nlm.nih.gov/articles/PMC2644771/) greyhound dissections report muscle belly, fascicle and tendon lengths separately. The short fibularis longus belly and long digital flexor tendons illustrate why one common cutoff would be misleading. Those studies give context for proportions. The taper settings in `app.R` are manual fits to this atlas. No study supplied exact coordinates for this individual.

[Canine gastrocnemius ultrasound](https://pmc.ncbi.nlm.nih.gov/articles/PMC6131973/) shows superficial and central aponeuroses. The [comparative canine fascia study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6875949/) describes regional differences in fascial layers. The blend represents muscle approaching tendon and a surface sheet where applicable. It does not reconstruct a separate fascia layer or internal fiber insertions. The long caudal band on the lateral deep flexor reflects the broad tendinous expansion described in the NC State guide.

### Origin landmarks

| Muscle or head | Region used for the preview | Limit |
| --- | --- | --- |
| Radial carpal extensor | Lateral supracondylar crest of humerus | Shared belly |
| Common digital extensor | Lateral humeral epicondyle | Four distal slips |
| Lateral digital extensor, forelimb | Lateral humeral epicondyle | One trunk joins the common digital extensor through three slips to III–V |
| Abductor digiti I longus | Craniolateral ulna | Crosses over both radial extensor tendons toward metacarpal I |
| Ulnaris lateralis | Lateral humeral epicondyle | Accessory carpal bone and base of metacarpal V |
| Radial carpal flexor | Medial humeral epicondyle and medial radius | Palmar bases of metacarpals II and III |
| Ulnar carpal flexor | Medial humeral epicondyle and olecranon | Two origins on a single imported belly |
| Long digital extensor | Femoral extensor fossa, approaching via lateral proximal tibia | Tibial groove and tendon sheath need review |
| Cranial tibial | Cranial border of proximal tibia | Broad attachment sampled once |
| Fibularis longus | Adjacent proximal tibia and fibula | Lateral collateral ligament contribution omitted |
| Lateral digital extensor, hindlimb | Proximal lateral fibula | Small belly retained at its native distal taper |
| Lateral deep digital flexor | Caudolateral tibia and proximal fibula | Interosseous membrane omitted |
| Medial deep digital flexor | Caudal proximal tibia | Broad attachment sampled once |
| Superficial digital flexor | Lateral femoral supracondylar tuberosity | Shares the origin region with the lateral gastrocnemius |
| Medial and lateral gastrocnemius | Corresponding femoral supracondylar tuberosities | Fabellar relationships need review |

Landmarks follow the canine sections of the [NC State forearm](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__-2/) and [crus](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-5-muscles-of-the-crus-craniolateral-and-caudal-groups/) dissection guides. The [lateral digital extensor entry](https://vetomica.com/library/canis/s/lateral-digital-extensor-pelvic-limb) provides a secondary reference for the proximal fibula. The [source generator](https://github.com/Ketbome/vet-atlas/blob/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/scripts/build-dog-muscular.ts#L1137-L1219) explains the simplified forearm geometry.

The exported `junctions` records contain model Y coordinates in millimetres, scaled SD where available, visualization half-width and contour count. The six refitted heel components also report the maximum gap across 24 proximal rim vertices each. The original atlas audit remains available independently. The movement model and fiber fields keep their own source geometry.

## Inspect the tendon attachments

To open the left carpus and forepaw directly, set `options(vet.tendons="forepaw")` before sourcing the app. Set `options(vet.tendons=NULL)` to restore the usual starting view. The atlas loads only the skeletal and muscular files. Some ribs include costal cartilage in the original mesh.

In **Muscles**, **Estimated carpus and forepaw tendons** and **Estimated hock and hind paw tendons** start on. Each also controls its own estimates in Dissect and Study. Turn one off to see the original distal strands. The experimental shape control restores the source superficial flexor route in Muscles. A manual heel edit disables the hind paw estimate for that side so the model cannot mix two heel positions. Fibers, the source scan and model comparison retain the original meshes. Move uses its own rig.

In **Review**, choose a region and side under **Tendon attachments**. Choose an individual path to highlight it in teal. **Zoom to insertion** centers the camera on its estimated bony attachment or tendon junction. In **Hock and hind paw**, switch between **Dorsal** and **Plantar**. Gold shows extensors and other hock tendons. Rust shows the digital flexors. Selecting a single path fades adjacent paths. **Fit view** restores the path view. Toggle **Show estimated paths** to compare with the source at the same camera angle. Switch back to **Original surfaces** or select a structure to leave the preview. These estimates apply to the rest pose. They leave the original meshes, fiber fields and independent movement rig intact.

| Region | Proposed connections per side | What needs review |
| --- | --- | --- |
| Carpus and forepaw | Radial extensor and flexor to opposite faces of metacarpal bases II and III, common extensor to II–V, lateral extensor joining III–V, long abductor to metacarpal I, ulnar flexor to the accessory carpal region, ulnaris lateralis to that region and metacarpal V | Check the dewclaw, carpal grooves, branching levels and individual footprints |
| Hock and hind paw | Long digital extensor and both digital flexors to digits II–V, lateral extensor to the slip for V, medial deep flexor to the common trunk, cranial tibial to the medial metatarsal bases and fibularis longus to the tarsus and plantar metatarsus | Tarsal turn, flexor layers, branching levels, individual bone identity and digit V |
| Elbow flexors | Biceps brachii and brachialis each have radial and ulnar branches | Tuberosity locations, relative sizes and course of the brachialis between biceps slips |
| Triceps | Three modeled heads converge into a common tendon at the olecranon | Head contributions and footprint. There is no separate accessory surface |
| Stifle | Four heads join the quadriceps tendon at the patellar base. The patellar ligament runs from the apex to the tibial tuberosity | Footprint shape, tendon width and patellar tracking |
| Heel | Gastrocnemius, biceps femoris, semitendinosus, gracilis and two retinacular attachments | The grouped tarsus lacks an isolated calcaneus. The flexor cap continues past the heel |

The [Vet Atlas generator](https://github.com/Ketbome/vet-atlas/blob/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/scripts/build-dog-muscular.ts#L1056-L1135) models the elbow flexors toward the radius. MusculoskeletalDog groups the forearm bones for the simulated endpoints. The [NC State thoracic limb guide](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/) describes the canine radial and ulnar insertions and the common triceps tendon. Its [pelvic limb guide](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/) describes the patellar chain. These sources inform the proposed connections. Mesh proportions, local surface extrema and nearest triangle projections estimate the coordinates. The scan cannot determine whether those coordinates match a specimen.

The [source forearm generator](https://github.com/Ketbome/vet-atlas/blob/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/scripts/build-dog-muscular.ts#L1137-L1220) supplies a single distal tube for each of the three modeled antebrachial muscles. The preview keeps the proximal portions, closes the last complete section above the wrist and adds four estimated muscle bellies and fits fifteen distal paths per side. The guide points are specific to the atlas rest pose. The app disables the preview if the source topology or landmarks are incompatible. The forepaw digital flexors are still missing. Flexor carpi radialis acts on the wrist.

Follow the dog sections of [NC State's forearm dissection](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__-2/) and the thoracic limb chapter of *Guide to the Dissection of the Dog*. The four common digital extensor slips stay close together across the carpus, lateral to the radial extensor pair. They fan out distal to the extensor retinaculum. The paths reflect this restraint without a separate wrist covering. Trace the long abductor obliquely over both radial extensor tendons to the base of the separate first metacarpal beside the dewclaw. Ulnaris lateralis, also called extensor carpi ulnaris, flexes the canine carpus and abducts the paw. The chosen attachment points and branch levels still need specimen review.

The [source hindlimb generator](https://github.com/Ketbome/vet-atlas/blob/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/scripts/build-dog-muscular.ts#L1413) provides the rest surfaces. The [NC State crus dissection guide](https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-5-muscles-of-the-crus-craniolateral-and-caudal-groups/) informs the 17 paths on each side. The long extensor crosses the dorsal hock and the two modeled deep flexor heads join on the plantar side. Both divide toward distal phalanges. The superficial flexor continues from the existing heel cap to the middle phalanges. The model represents its divisions as a fan and omits the digital sheaths. The branch to III carries each common trunk. The tarsal and metatarsal bones are grouped, so the medial bases and fourth tarsal region are approximate.

Each branch inserting directly on a phalanx targets a connected piece traced from a landmark on the phalanges mesh. The hind paw has four distal targets and four middle targets across seven pieces. On digit V the middle and distal regions share one surface. The tests check relative positions in that region, but the mesh cannot verify the boundary. The scan checks each terminal rim against its assigned piece, tests for contact with other phalanges and checks for shaft crossings within each paw. At a deliberate branch it checks the child shaft against its parent after excluding the fitted terminal rim. Distinct pieces and a close geometric fit do not confirm clinical digit identity or the exact extensor process.

**Check atlas** preserves the source findings and adds an `attachments` section to the report. It checks 132 new segments and 12 existing heel paths. For the 258 fitted ends it records the largest vertex distance on each rim in millimetres. For the 14 head-to-trunk joins it measures nearest surface separation. The app flags gaps over 0.05 mm, zero-area faces and intersections between skeletal triangles and the shaft. Shaft checks exclude caps and faces touching the terminal rings. Contact is built into the geometry, and these checks cannot rule out containment, near-end clipping or soft tissue overlap.

## Interpreting geometry checks

The initial inventory has 115 skeletal entries, 115 original soft tissues, six generated shoulder candidates and 20 generated calcaneal components. Count sided entries separately. Grouped bones count once. The additional forelimb checklist identifies missing groups outside that inventory. A complete file inventory does not imply a complete dog.

The scan dequantizes geometry into world millimetres, checks muscle–bone and soft tissue–soft tissue triangle intersections, measures nearest surface distances to mapped targets, and compares reflected bounding-box centers. Intersection tests can include intended contact and can miss complete containment without surface crossings. A zero distance cannot establish the correct landmark. Bilateral agreement can result from mirroring a single source.

Review flags use exploratory thresholds of 5 mm for mapped bone gaps and reflected center offsets and 1 mm for modeled connections. Indirect attachments through a separate tendon or fascia, broad lumbar context and the gliding flexor cap have contextual distances. Inspect their modeled links separately. These thresholds are engineering choices. They carry no clinical sensitivity or specificity claim.

New atlas downloads use [Vet Atlas bdd9439](https://github.com/Ketbome/vet-atlas/tree/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb). Existing cached files are preserved. See [model provenance and licenses](COMPARISON.md). The greyhound segmentations also informed the atlas and cannot independently validate it.

## Release procedure

Use the existing [regression instructions](COMPARISON.md) for the 11 interaction groups, 822 surfaces, two path models and the comparison smoke test. Run those checks on the same revision and require clean results. For the new suite, start a fresh instance of that checkout on port 3847 or set `ATLAS_URL`. Use the pinned Millard XML and its assets. Python dependencies are Playwright with Chromium, Pillow, NumPy and MuJoCo. The generation and browser steps can use different Python environments.

```sh
python tests/integration.py
python tests/assessment.py
python tests/extrinsic_profiles.py ../MusculoskeletalDog/musculoskeletal_dog/assets/skins
python tests/oracle.py ../MusculoskeletalDog/musculoskeletal_dog/models/dog_muscles_Millard.xml ../cases.json 1395533388
python tests/release.py ../cases.json ../qa-result
python tests/confirmation.py ../qa-result
```

The integration test drives the visible controls without injecting code. It checks bilateral extrinsic selection and rendering, cycles through all sixteen attachment views, switches between source and estimate, and checks cleanup on entering Move. It simulates one failed movement download and one failed CT surface request, then checks retry behavior, mobile return, local photo cleanup and selection across views. The expected failures are confined to the test browser. Screenshots go to `../integration-captures` unless you set `CAPTURES`.

Choose one fresh random 32-bit seed before a future release run, save it and use it to reproduce failures. The example seed reproduces this preview. Use a new output directory. The browser suite injects assertions into a local response. The app itself exposes no test interface.

Each family has 300 fixed, independently sampled scenarios under its generator. One scenario passes only when all its assertions pass. The six generators cover rotated contact and separation, fiber fields and shading, simultaneous joint poses, layer and section operations, quiz selection and grading, and extrinsic viewing. The extrinsic checks vary the region, group, side, part, tissue layer, trace, bone display, camera aspect and chosen end. The full course must fit inside the camera frustum. Separate checks cover all 132 junctions, including trace visibility, the 66 close-ups and the manual skeleton override. Review also compares indexed distances to direct triangle searches for displaced points sampled from the fitted tendon rims. Move compares a sampled vertex from each of 262 skins in every pose with MuJoCo within 0.01 mm. A pose counts once. The other regressions and screenshots contribute no observations to the statistical bounds.

Require a one-sided exact binomial lower bound of at least 96% **in each family**. Bonferroni divides 0.05 by six for 95% simultaneous coverage under independent draws within each family. At 300 trials, 296 passes meet the rule and 295 do not. This describes scenario reliability under the test generators on this setup. It cannot estimate performance on a population of animals, browsers or users.

The assessment browser test checks all selectable entries, save and restore, the mobile layout and exclusion of private note text from Shiny messages. The test uses temporary synthetic data and deletes it on exit.

### Independent anatomy requirement

To check one complete review file against the corresponding QA run, use `python tests/confirmation.py ../qa-result /private/path/assessment.json`. This reads the browser export directly and leaves the separate CSV unchanged. Use one file containing the combined decisions. The checker rejects duplicates, unknown entries, incomplete confirmations and mismatched revisions. The app uses the same SHA-256 input as the QA run, comprising the UTF-8 app source and both atlas files. Use unchanged LF line endings for a portable file. The check without a JSON argument uses the CSV workflow below.

The confirmation script creates a private CSV on first use. It fails closed until there is evidence for at least 262 of the 272 atlas entries, 127 of the 132 additional attachment segments, 31 of 32 junctions, 66 of 68 extrinsic and related components, 127 of 132 extrinsic contact zones and 408 of the 425 movement surfaces. Each group must reach 96% separately. The 12 heel paths already count in the atlas. Use the default heel landmarks for release checks. Reference-only CT inputs and duplicate display modes are excluded. The revision field binds the ledger to the app and the two loaded atlas files. The movement archive revision is pinned in the app.

For each confirmed row, record an independent specimen or dissection reference with a stable locator, the specific landmarks checked on this geometry, reviewer and date. Review identity, side, shape, and applicable attachments and course. Resolve flags and disagreements. Set `independent` to `yes` and `decision` to `confirmed` only after that assessment. The script checks record completeness and counts. A reviewer must establish that the evidence is genuinely independent and adequate. Study text, simulation agreement, solver outputs and repeated views cannot establish this on their own. Keep the pull request in draft while either requirement is unmet.

## Results for bc4ba54

The preview launched from the GitHub raw URL in R. Chromium ran the fixed sample with seed 1882961574. Each of the five groups passed 300/300, with a lower bound of 98.48% per group. The largest sampled position error against MuJoCo was 0.000247 mm rounded up. The ZIP and Word image picker passed with generated test archives.

The existing suite passed 1,119 interaction scenarios, 41,800 surface renders, 25,400 path evaluations and the comparison smoke check. These regression counts are separate from the statistical sample.

The rest scan recorded 582 intersecting surface pairs and 44 bone gaps over 5 mm across 39 entries. All 40 modeled continuity comparisons had contact to the reported precision. The forelimb checklist found 10 absent groups. Review the left biceps brachii and brachialis at the ulna first. Their minimum gaps were 5.223 mm and 8.159 mm respectively. The left triceps long head also merits inspection at 4.18 mm despite falling below the flag threshold.

**Hold main.** Independent confirmations are 0/256 in the atlas and 0/425 in the movement model. These are counts of documented evidence, not counts of incorrect structures.

## Integration rerun

A clean cache start downloaded both GLBs, the movement archive and the greyhound CT archive from the published preview. The corrected build passed the cross-view browser test, including recovery from the two simulated network errors. Additional checks covered both shoulder and source audit exports, six original calf selections, experimental previews, isolation, hide and undo, and loading a local STL before opening comparison.

The rerun used seed 1550035501. Each family again passed 300/300. The maximum sampled vertex error against MuJoCo was below 0.000244 mm. The exported rest geometry report matched the previous report byte for byte. The independent confirmation requirement remains unmet.

## Tendon attachment results before the forepaw correction

At seed 2794200979 all five software families passed 300/300. The one-sided simultaneous lower bound was 98.48% per family. The regression runs passed 44,600 renders (100 per surface), 25,400 path evaluations and 1,119 interaction scenarios. Comparison and cross-view integration passed.

The 40 attachment paths had no flagged shaft crossings or gaps. Across 896 rim vertices the maximum distance to a fitted surface was less than 0.001 mm. All 14 head-to-trunk joins had contact to the reported precision. In a separate browser test, displacing one rim vertex and forcing a shaft through the tarsus produced both expected warnings. Removing the right radius from the test also raised a missing-landmark error.

The 39 original entries with flags remain visible for comparison. No independent confirmations were available for the atlas, movement model or 28 new segments. Keep the preview in draft.

## Carpus and forepaw results

With seed 1533938955 the five software families passed 300/300 each, with a simultaneous lower bound of 98.48% per family. All 46,600 surface renders, 25,400 movement path evaluations, 1,119 interaction cases, comparison checks and cross-view integration passed. Each of the 14 new paths and six updated forearm previews was rendered from 100 directions.

The scan flagged none of the 54 candidate paths. All 448 sampled forepaw rim vertices were within 0.001 mm of their fitted surfaces. In a separate negative test, routing digit V to digit IV produced a group distance below 0.001 mm but a distance of 18.7 mm from the assigned component. The new check reported the wrong phalanx. All 256 original atlas records matched the preceding scan, including 39 flagged entries.

Independent confirmations remain at zero for all three inventories. Keep the pull request in draft.

## Hock and hind paw results

Seed 2416973191 gave 300/300 passes in each of Review, Fibers, Move, Dissect and Study. The simultaneous lower bound was 98.48% per family. The regressions passed all 51,600 renders, 25,400 movement path evaluations, 1,119 interaction cases, the comparison checks and all sixteen attachment views.

The scan flagged none of the 88 paths. All 1,088 sampled vertices around the ends of the 34 hind paw paths were within 0.001 mm of their assigned surfaces. The 256 source records matched the forepaw scan, including its 39 entries flagged for review.

When a test substituted digit IV's path for digit V, every grouped distance was below 0.001 mm. The individual target checks caught all four errors. The gaps on the hind paw were 9.51 mm for the long extensor, 13.99 mm for the deep flexor and 8.92 mm for the superficial flexor. The forepaw extensor gap was 18.70 mm.

**Hold main.** Independent confirmations remain at 0/256 atlas entries, 0/76 additional attachment segments and 0/425 movement surfaces.

## Bilateral junction and origin results

Seed 3652233907 gave 300/300 passes in each of the five software families with a simultaneous lower bound of 98.48% per family. The regressions passed 55,600 renders, 25,400 path evaluations, 1,119 interaction cases, the comparison checks and all sixteen attachment views.

All 118 paths passed the geometric checks. The 30 origin connections had maximum sampled rim gaps below 0.001 mm. The six proximal heel adjustments also passed this tolerance. The endpoints of the 88 prior paths and all 256 source records matched the hind paw report. Its 39 source flags remain visible. The broader limb audit found 11 source origin distances over 5 mm outside the new fits. Priorities include superficial pectorals, gracilis, caudal sartorius, tensor fasciae latae, popliteus and the right superficial gluteal. Confirm fascial and indirect attachments before interpreting these distances.

**Hold main.** No independent confirmations were recorded in any of the four groups.

## Forearm and carpal tendon results

Seed 2852900314 passed 300/300 scenarios in each of the six software families. The simultaneous lower bound was 98.41% per family, rounded down. The separate regressions passed 79,800 renders, 25,400 movement path evaluations, 1,127 interaction cases and all sixteen attachment views. The movement rig is unchanged.

The scan flagged none of the 144 attachment paths. Bilateral checks covered slip order and spread, abductor depth over both radial tendons, the first metacarpal target and clearance of the new bellies from nearby bones and selected muscles. The four deliberate wrong-digit substitutions all triggered warnings. The atlas retains 39 distance or symmetry flags.

**Hold main.** All six groups still have zero independent confirmations for this revision. The reference anatomy and the software checks cannot establish the exact footprints or junctions in this dog.
