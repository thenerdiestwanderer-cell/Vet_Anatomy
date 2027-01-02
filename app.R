# Vet Anatomy Lab V0.12 | anatomy review preview (R 4.0+)
# For private, noncommercial evaluation only; model licensing is mixed.
if (!requireNamespace('shiny', quietly=TRUE)) install.packages('shiny', repos='https://cloud.r-project.org')
if (!requireNamespace('shiny', quietly=TRUE)) stop('Shiny is required.')
library(shiny)
local({
  folder <- path.expand('~/Documents/Vet_Anatomy_Lab_Simple')
  dir.create(folder, recursive=TRUE, showWarnings=FALSE)
  valid <- function(path) {
    if (!file.exists(path) || is.na(file.info(path)$size) || file.info(path)$size < 20) return(FALSE)
    con <- file(path, 'rb'); on.exit(close(con))
    identical(readBin(con, 'raw', 4L), charToRaw('glTF'))
  }
  get_model <- function(name, required=FALSE) {
    target <- file.path(folder, name)
    if (valid(target)) return(TRUE)
    tmp <- tempfile(fileext='.glb'); on.exit(unlink(tmp))
    ok <- tryCatch({
      code <- download.file(paste0('https://raw.githubusercontent.com/Ketbome/vet-atlas/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/public/models/dog/', name), tmp, mode='wb', quiet=TRUE)
      identical(as.integer(code), 0L) && valid(tmp) && file.copy(tmp, target, overwrite=TRUE)
    }, error=function(e) { message(conditionMessage(e)); FALSE })
    if (!ok && required) stop('Could not download skeletal.glb. Check internet access and try again.')
    ok
  }
  get_model('skeletal.glb', TRUE)
  muscle_ok <- get_model('muscular.glb')
  if ('vet_osteology_model' %in% names(shiny::resourcePaths())) shiny::removeResourcePath('vet_osteology_model')
  shiny::addResourcePath('vet_osteology_model', folder)
  # Serve a complete, versioned module set locally on subsequent runs.
  cache_modules <- function() {
    files <- c('build/three.module.js', paste0('examples/jsm/', c(
      'controls/OrbitControls.js', 'loaders/GLTFLoader.js', 'loaders/STLLoader.js',
      'libs/meshopt_decoder.module.js', 'libs/fflate.module.js', 'utils/BufferGeometryUtils.js')))
    base <- 'https://cdn.jsdelivr.net/npm/three@0.170.0/'
    prefix <- 'three-0.170.0/'
    for (file in files) {
      dest <- file.path(folder, paste0(prefix, file))
      if (file.exists(dest) && file.size(dest) > 0) next
      dir.create(dirname(dest), recursive=TRUE, showWarnings=FALSE)
      tmp <- tempfile(tmpdir=dirname(dest))
      on.exit(unlink(tmp), add=TRUE)
      if (download.file(paste0(base, file), tmp, mode='wb', quiet=TRUE) != 0L ||
          !file.rename(tmp, dest)) stop('Could not save ', file)
    }
    paste0('./vet_osteology_model/', prefix)
  }
  modules <- tryCatch(cache_modules(), error=function(e) 'https://cdn.jsdelivr.net/npm/three@0.170.0/')
  # Optional collision checks. The atlas still works offline without the module.
  bvh <- 'three-mesh-bvh-0.8.3.js'
  tmp <- tempfile(tmpdir=folder)
  if (!file.exists(file.path(folder, bvh))) tryCatch({
    if (download.file('https://cdn.jsdelivr.net/npm/three-mesh-bvh@0.8.3/build/index.module.js',
                      tmp, mode='wb', quiet=TRUE) == 0L) file.rename(tmp, file.path(folder, bvh))
  }, error=function(e) message(conditionMessage(e)), finally=unlink(tmp))
  # Fetch comparison assets only on request. Keep the original atlas cache intact.
  revision <- '2e87897e78cc99ecfcab930869a5b68c0fb1605a'
  sources <- list(
    dog=list(url=paste0('https://codeload.github.com/vittorione94/MusculoskeletalDog/zip/', revision),
             file=paste0('dog-', revision, '.zip')),
    specimen=list(url='https://ndownloader.figshare.com/files/13368233', file='greyhound-13368233.zip')
  )
  specimen_files <- c('LateraLGastroc.stl','MedialGastroc.stl','FlexorDigitorumSuperficialis 8_001.stl')
  comparison_files <- function(id) {
    src <- sources[[id]]
    path <- file.path(folder, src$file)
    entries <- if (id == 'dog') paste0('MusculoskeletalDog-', revision, '/musculoskeletal_dog/models/dog_muscles_Millard.xml') else
      paste0('Mimics models/MuscleModels/', specimen_files)
    valid_archive <- function(f) file.exists(f) && tryCatch(
      all(entries %in% unzip(f, list=TRUE)$Name), error=function(e) FALSE)
    if (!valid_archive(path)) {
      tmp <- tempfile(tmpdir=folder, fileext='.zip')
      on.exit(unlink(tmp), add=TRUE)
      old <- options(timeout=max(600, getOption('timeout')))
      on.exit(options(old), add=TRUE)
      if (download.file(src$url, tmp, mode='wb', quiet=TRUE) != 0L || !valid_archive(tmp) ||
          !file.copy(tmp, path, overwrite=TRUE)) stop('Could not cache the source archive.')
    }
    if (id == 'dog') return(src$file)
    index <- unzip(path, list=TRUE)
    expected <- index$Length[match(entries, index$Name)]
    if (!isTRUE(all(file.size(file.path(folder, specimen_files)) == expected)))
      unzip(path, files=entries, exdir=folder, junkpaths=TRUE, overwrite=TRUE)
    if (!isTRUE(all(file.size(file.path(folder, specimen_files)) == expected))) stop('Missing greyhound meshes.')
    specimen_files
  }
  server <- function(input, output, session) {
    observeEvent(input$comparisonSource, {
      id <- input$comparisonSource
      req(id %in% names(sources))
      reply <- tryCatch(list(files=as.list(comparison_files(id))),
                        error=function(e) list(error=conditionMessage(e)))
      session$sendCustomMessage('comparisonFiles', c(list(id=id), reply))
    })
  }
  flags <- paste0('window.vetAvailable={muscular:', if (muscle_ok) 'true' else 'false', '};')
  js <- r"---(
(async()=>{
 const $=id=>document.getElementById(id),host=$('view'),status=$('status'),menu=$('structure');
 try{
 const THREE=await import('three');
 const {OrbitControls}=await import('three/addons/controls/OrbitControls.js');
 const {GLTFLoader}=await import('three/addons/loaders/GLTFLoader.js');
 const {STLLoader}=await import('three/addons/loaders/STLLoader.js');
 const {MeshoptDecoder}=await import('three/addons/libs/meshopt_decoder.module.js');
 const renderer=new THREE.WebGLRenderer({antialias:true});
 renderer.setPixelRatio(Math.min(window.devicePixelRatio,2));renderer.setClearColor(0xf3f5f6);host.appendChild(renderer.domElement);
 const scene=new THREE.Scene(),camera=new THREE.PerspectiveCamera(40,1,.001,100);
 const controls=new OrbitControls(camera,renderer.domElement);controls.enableDamping=true;
 scene.add(new THREE.HemisphereLight(0xffffff,0x687583,2.1));
 for(const p of [[-2,3,2],[2,2,-3]]){const l=new THREE.DirectionalLight(0xffffff,2);l.position.set(...p);scene.add(l);}
 let atlasDirty=true;
 const invalidateAtlas=()=>{atlasDirty=true;};
 controls.addEventListener('change',invalidateAtlas);
 for(const id of ['compareDialog','lab'])$(id).addEventListener('close',invalidateAtlas);
 const resize=()=>{invalidateAtlas();const w=host.clientWidth,h=host.clientHeight;if(w&&h){renderer.setSize(w,h);camera.aspect=w/h;camera.updateProjectionMatrix();}};
 new ResizeObserver(resize).observe(host);resize();
 renderer.setAnimationLoop(()=>{
  if($('compareDialog').open||$('lab').open)return;
  controls.update();
  if(atlasDirty){renderer.render(scene,camera);atlasDirty=false;}
 });
 const names={skeletal:'Skeleton',muscular:'Musculature'};
 const categories={bones:'Bones',sesamoids:'Sesamoid bones'};
 const tabs={skeletal:Object.keys(categories),muscular:[]};
 const colors={skeletal:0xe4d9c0,muscular:0xb65248};
 const mats=Object.fromEntries(Object.entries(colors).map(([id,color])=>[id,new THREE.MeshStandardMaterial({color,roughness:.82})]));
 const muscleHighlight=new THREE.MeshStandardMaterial({color:0x0eac8d,roughness:.65});
 const layers=new Map(),loading=new Map();let active='skeletal',selected='',request=0,busy=false;
 const enabled=new Set(tabs.skeletal);
 const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);

 // Region membership is based on the source mesh names, not inferred geometry.
 const priority={
  obturators:/^obturator-(internus|externus)(?:_|$)/i,
  hip:/^(obturator|gluteus|gemell|quadratus-femoris|iliopsoas|tensor-fasciae-latae|piriformis)/i,
  thigh:/^(quadriceps-femoris|rectus-femoris|vastus|biceps-femoris|semitendinosus|semimembranosus|sartorius|gracilis|pectineus|adductor)/i,
  crus:/^(gastrocnemius|popliteus|tibialis|fibularis|peroneus|extensor-digitorum-(longus|lateralis(?!-thoracic))|flexor-digitorum-(superficialis|profundus)-pelvic)/i,
  shoulder:/^(supraspinatus|infraspinatus|subscapularis|deltoid|teres|coracobrachialis|serratus-ventralis|pectorales|latissimus-dorsi|trapezius|rhomboideus|brachiocephalicus|omotransversarius)/i,
  arm:/^(biceps-brachii|triceps-brachii|brachialis|anconeus|tensor-fasciae-antebrachii)/i,
  forearm:/^(ulnaris-lateralis|extensor-carpi|flexor-carpi|extensor-digitorum-(communis|lateralis-thoracic)|flexor-digitorum-(superficialis|profundus)-thoracic|pronator|supinator|abductor-digiti|extensor-pollicis)/i
 };
 const slug=key=>key.replace(/^dog_muscular_/,'');
 const priorityGroup=key=>Object.keys(priority).some(g=>priority[g].test(slug(key)));
 // Experimental cross-section deformation: original vertices only; no subdivision.
 // Width is a transverse dimension, not a uniform scale of the whole model.
 function profile(key){const k=slug(key);
  // Preserve CT-derived obturators until their attachment surfaces can be registered and checked.
  if(/^obturator-(internus|externus)(?:_|$)/i.test(k))return null;
  if(/^flexor-digitorum-superficialis-pelvic/i.test(k))return {width:.22,depth:-.10,cap:.0015};
  if(/^gastrocnemius/i.test(k))return {width:.16,depth:.03,cap:.0015};
  if(/^(biceps-femoris|gracilis|semitendinosus)/i.test(k))return {width:.18,depth:-.06,cap:.0015};
  if(/^(quadriceps-femoris|rectus-femoris|vastus)/i.test(k))return null; // quadriceps attachment geometry retained until patellar insertion audit
  if(/^(tibialis-cranialis|fibularis|extensor-digitorum-(longus|lateralis)|flexor-digitorum-profundus-pelvic)/i.test(k))return null; // preserve narrow digital pathways until distal tendon segmentation is available
  return null;
 }
 function volumeCandidate(g,key,worldScale){
  const cfg=profile(key),p=g.getAttribute('position'),n=p.count;
  if(!cfg||n<12||!Number.isFinite(worldScale)||worldScale<=0)return null;
  const f=Object.entries(g.attributes).find(([k,v])=>/fibre|fiber/i.test(k)&&v.itemSize===4)?.[1];
  const V=THREE.Vector3, pts=Array.from({length:n},(_,i)=>new V(p.getX(i),p.getY(i),p.getZ(i)));
  const c=pts.reduce((a,v)=>a.add(v),new V()).multiplyScalar(1/n);
  const bb=new THREE.Box3().setFromBufferAttribute(p),sz=bb.getSize(new V());
  let axis=new V();axis.setComponent([sz.x,sz.y,sz.z].indexOf(Math.max(sz.x,sz.y,sz.z)),1);
  for(let j=0;j<18;j++){const v=new V();for(const x of pts){const d=x.clone().sub(c);v.addScaledVector(d,d.dot(axis));}if(v.lengthSq()<1e-22)return null;axis=v.normalize();}
  const t=pts.map(x=>x.clone().sub(c).dot(axis)),lo=t.reduce((a,b)=>Math.min(a,b),Infinity),hi=t.reduce((a,b)=>Math.max(a,b),-Infinity),span=hi-lo;if(span<1e-6)return null;
  const u=t.map(x=>(x-lo)/span),B=16,bins=Array.from({length:B},()=>({c:new V(),n:0}));
  pts.forEach((x,i)=>{const b=bins[Math.min(B-1,Math.floor(u[i]*B))];b.c.add(x);b.n++;});
  bins.forEach(b=>{if(b.n)b.c.multiplyScalar(1/b.n);});
  const known=bins.map((b,i)=>b.n?i:-1).filter(i=>i>=0);
  for(let i=0;i<B;i++){if(bins[i].n)continue;const l=known.filter(j=>j<i).pop()??known[0],r=known.find(j=>j>i)??known[known.length-1];bins[i].c.copy(bins[l].c).lerp(bins[r].c,l===r?0:(i-l)/(r-l));}
  const centers=bins.map((b,i)=>b.c.clone().multiplyScalar(.6).addScaledVector(bins[Math.max(0,i-1)].c,.2).addScaledVector(bins[Math.min(B-1,i+1)].c,.2));
  const smooth=(a,b,x)=>{const v=Math.max(0,Math.min(1,(x-a)/(b-a)));return v*v*(3-2*v);};
  const out=g.clone(),dst=new Float32Array(n*3);let max=0,moved=0;
  for(let i=0;i<n;i++){
   const x=pts[i],t=u[i],h=Math.max(0,Math.min(B-1,t*B-.5)),j=Math.floor(h),k=Math.min(B-1,j+1);
   const center=centers[j].clone().lerp(centers[k],h-j),dir=centers[Math.min(B-1,k+1)].clone().sub(centers[Math.max(0,j-1)]);
   if(dir.lengthSq()<1e-12)dir.copy(axis);else dir.normalize();
   // Mediolateral width, orthogonal to local centerline; alternate direction if degenerate.
   let w=new V(1,0,0).addScaledVector(dir,-dir.x);if(w.lengthSq()<.08)w=new V(0,0,1).addScaledVector(dir,-dir.z);w.normalize();const d=new V().crossVectors(dir,w).normalize();
   const delta=x.clone().sub(center),ends=Math.abs(t-.5)*2;
   // _FIBRE.w is a source-estimated tendon weight, NOT a verified segmentation.
   // Without it, do not infer a tendon simply from proximity to an end.
   const weight=f?Math.max(0,Math.min(1,f.getW(i))):0;
   const pin=smooth(.045,.18,t)*smooth(.045,.18,1-t);
   const envelope=cfg.belly?pin*(1-smooth(.45,.95,ends))*.85:pin*smooth(.20,.75,weight);
   const move=w.clone().multiplyScalar(delta.dot(w)*cfg.width*envelope).addScaledVector(d,delta.dot(d)*cfg.depth*envelope);
   // GLB position coordinates are quantized and node-scaled. Cap in actual model metres.
   const localCap=cfg.cap/worldScale;
   if(move.length()>localCap)move.setLength(localCap);
   const y=x.clone().add(move);dst.set([y.x,y.y,y.z],i*3);const dist=move.length();max=Math.max(max,dist*worldScale);if(dist*worldScale>1e-7)moved++;
  }
  if(!moved){out.dispose();return null;}
  out.setAttribute('position',new THREE.BufferAttribute(dst,3));out.computeVertexNormals();out.computeBoundingBox();out.computeBoundingSphere();return {geometry:out,max,moved,weightSource:!!f};
 }

 let specimen=null,hiddenMuscles=new Set(),hideHistory=[];
 function clearSpecimen(){if(specimen){scene.remove(specimen);specimen.geometry.dispose();specimen.material.dispose();specimen=null;}$('specimenFile').value='';$('sourceNote').textContent='';}
 function applyCandidate(){let count=0,max=0,fail=0;const show=$('candidate').checked;
  for(const [key,meshes] of layers.get('muscular')?.groups||[]){if(!profile(key))continue;for(const m of meshes){if(!m.userData.baseGeometry)m.userData.baseGeometry=m.geometry;
   if(show&&m.userData.candidate===undefined){try{m.updateWorldMatrix(true,false);const s=m.getWorldScale(new THREE.Vector3());if(Math.max(s.x,s.y,s.z)-Math.min(s.x,s.y,s.z)>1e-6*Math.max(s.x,s.y,s.z))throw Error('Nonuniform scale: deformation skipped');m.userData.candidate=volumeCandidate(m.userData.baseGeometry,key,s.x);if(!m.userData.candidate)m.userData.candidate=false;}catch(e){fail++;console.warn('Surface candidate failed',key,e);}}
   if(show&&m.userData.candidate){m.geometry=m.userData.candidate.geometry;max=Math.max(max,m.userData.candidate.max);count++;}else m.geometry=m.userData.baseGeometry;}}
  $('editNote').textContent=show?count+' target meshes reshaped; maximum displacement '+(max*1000).toFixed(3)+' mm'+(fail?' · '+fail+' failed':'')+'. Original vertex counts; geometric ends pinned. Physical-scale displacement cap; experimental shape, not anatomy-validated.':'Original atlas surfaces; no extra vertices.';
 }
 const directions={left:[-1,0,0],right:[1,0,0],cranial:[0,0,-1],caudal:[0,0,1],dorsal:[0,1,.0001],ventral:[0,-1,-.0001]};
 let direction=new THREE.Vector3(...directions.left);
 function label(id){return id.replace(/^dog_(skeletal|muscular)_/,'').replace(/_L(?=_|$)/,' (left)').replace(/_R(?=_|$)/,' (right)').replace(/[-_]/g,' ').replace(/^./,s=>s.toUpperCase());}
 function isSesamoid(id){return /patella|sesamoid|fabell/i.test(id);}
 async function load(id){
  if(layers.has(id))return layers.get(id);
  if(loading.has(id))return loading.get(id);
  const promise=(async()=>{const gltf=await loader.loadAsync('vet_osteology_model/'+id+'.glb');const root=gltf.scene,groups=new Map();let n=0;const audit={before:0,after:0,meshes:0,failed:[]};const cache=new Map();
   root.traverse(m=>{if(m.isMesh){if(id==='muscular'){const n=m.geometry.getAttribute('position').count;audit.before+=n;audit.after+=n;audit.meshes++;}const key=m.name||'unnamed_'+(++n);if(!groups.has(key))groups.set(key,[]);groups.get(key).push(m);m.userData.key=id+'|'+key;m.userData.layer=id;m.userData.originalMaterial=m.material;m.visible=false;}});
   if(!groups.size)throw Error('No geometry found in '+id);if(id==='muscular')console.info('Original muscle vertex audit',audit);scene.add(root);const layer={root,groups,audit};layers.set(id,layer);return layer;})();
  loading.set(id,promise);try{return await promise;}finally{loading.delete(id);}
 }

 // V0.9: specimen-informed, editable surface-attached candidates. Not segmented from photographs.
 const shoulderSpecs={
  'subscapularis':{rings:80,sides:50,origin:[.55,.47],edgeA:[.83,.22],edgeB:[.77,.76],end:[.89,.46],medial:true,wide:[.95,1,.83,.48,.19,.11,.08],depth:[.10,.20,.23,.21,.13,.065,.035],bow:.065},
  'teres-major':{rings:70,sides:50,origin:[.73,.87],edgeA:[.92,.92],edgeB:[.54,.90],end:[.73,.69],medial:true,wide:[.65,.81,1,.74,.39,.18,.09],depth:[.09,.20,.31,.29,.17,.07,.035],bow:.12},
  'teres-minor':{rings:50,sides:50,origin:[.27,.86],edgeA:[.46,.91],edgeB:[.16,.86],end:[.79,.73],medial:false,wide:[.68,.80,.54,1,.55,.20,.13],depth:[.04,.065,.11,.28,.20,.08,.04],bow:.055}
 };
 const shoulderRecords=new Map(), markers=new THREE.Group();scene.add(markers);
 const markerMat=new THREE.MeshStandardMaterial({color:0x13a999,roughness:.5});
 const V3=()=>new THREE.Vector3();
 function boneMesh(name,side){return layers.get('skeletal')?.groups.get('dog_skeletal_'+name+'_'+side)?.[0];}
 function worldSurface(mesh){
  mesh.updateWorldMatrix(true,false);const a=mesh.geometry.getAttribute('position');
  const pts=Array.from({length:a.count},(_,i)=>new THREE.Vector3().fromBufferAttribute(a,i).applyMatrix4(mesh.matrixWorld));
  return {mesh,pts,box:new THREE.Box3().setFromPoints(pts)};
 }
 function seedPoint(surface, yz, outward){
  const {box,pts}=surface,sz=box.getSize(V3()),c=box.getCenter(V3());
  const y=box.min.y+sz.y*yz[0],z=box.min.z+sz.z*yz[1];
  const x=outward>0?box.max.x:box.min.x;
  let best=null,score=Infinity;
  for(const p of pts){const dy=(p.y-y)/Math.max(sz.y,1e-8),dz=(p.z-z)/Math.max(sz.z,1e-8),dx=(p.x-x)/Math.max(sz.x,1e-8);
   const d=dy*dy+dz*dz+.12*dx*dx;if(d<score){score=d;best=p;}}
  return best.clone();
 }
 function closestSurface(surface,p){
  // Exact closest point on the transformed triangles, rather than snapping to a bounding box.
  const index=surface.mesh.geometry.index,pts=surface.pts,tri=new THREE.Triangle(),out=V3(),best=V3();
  let min=Infinity;const n=index?index.count:pts.length;
  for(let i=0;i+2<n;i+=3){const a=pts[index?index.getX(i):i],b=pts[index?index.getX(i+1):i+1],c=pts[index?index.getX(i+2):i+2];
   tri.set(a,b,c);tri.closestPointToPoint(p,out);const d=p.distanceToSquared(out);if(d<min){min=d;best.copy(out);}}
  return best;
 }
 function seedShoulder(name,side){
  const spec=shoulderSpecs[name],sb=boneMesh('scapula',side),hb=boneMesh('humerus',side);
  if(!sb||!hb)throw Error('Missing source bones '+side);
  const scap=worldSurface(sb),hum=worldSurface(hb),other=boneMesh('scapula',side==='L'?'R':'L');
  if(!other)throw Error('Missing contralateral scapula');
  const lateral=Math.sign(scap.box.getCenter(V3()).x-worldSurface(other).box.getCenter(V3()).x);
  if(!lateral)throw Error('Could not establish medial/lateral orientation');
  const outward=spec.medial?-lateral:lateral;
  return {name,side,scap,hum,outward,points:[seedPoint(scap,spec.origin,outward),seedPoint(scap,spec.edgeA,outward),seedPoint(scap,spec.edgeB,outward),seedPoint(hum,spec.end,outward)],manual:[false,false,false,false]};
 }
 function shoulderKey(rec){return 'dog_muscular_'+rec.name+'_candidate_'+rec.side;}
 function sampleProfile(values,t){let x=t*(values.length-1),i=Math.min(values.length-2,Math.floor(x)),f=x-i;return THREE.MathUtils.lerp(values[i],values[i+1],f);}
 function buildShoulder(rec){
  const sp=shoulderSpecs[rec.name], [a,b,c,d]=rec.points, normal=new THREE.Vector3(rec.outward,0,0);
  const span=a.distanceTo(d),scapSize=rec.scap.box.getSize(V3()).length();
  if(span<scapSize*.035||b.distanceTo(c)<scapSize*.015)throw Error('Attachment points too close; adjust landmarks.');
  const originWidth=Math.min(b.distanceTo(c)*.50,scapSize*.28), w0=c.clone().sub(b).normalize();
  const originMid=b.clone().add(c).multiplyScalar(.5);
  // Two internal guide points keep the belly on the selected anatomical side; these are hypotheses.
  const g1=a.clone().lerp(d,.23).lerp(originMid,.35).addScaledVector(normal,scapSize*sp.bow);
  const g2=a.clone().lerp(d,.66).addScaledVector(normal,scapSize*sp.bow*.85);
  const curve=new THREE.CatmullRomCurve3([a,g1,g2,d],false,'centripetal');
  const pos=[],colors=[],idx=[], muscle=new THREE.Color(0xaa5145), tendon=new THREE.Color(0xe5d8bf);
  const N=sp.rings,M=sp.sides;
  for(let i=0;i<N;i++){
   const t=i/(N-1),center=curve.getPoint(t),axis=curve.getTangent(t).normalize();
   let w=w0.clone().addScaledVector(axis,-w0.dot(axis));
   if(w.lengthSq()<1e-8){w=normal.clone().cross(axis);if(w.lengthSq()<1e-8)w=new THREE.Vector3(0,0,1).cross(axis);}w.normalize();
   let depth=axis.clone().cross(w).normalize();if(depth.dot(normal)<0)depth.negate();
   // Scapular contour is retained across the broad attachment; taper toward each humeral insertion.
   const width=originWidth*sampleProfile(sp.wide,t), thick=originWidth*sampleProfile(sp.depth,t);
   const col=muscle.clone().lerp(tendon,Math.max(THREE.MathUtils.smoothstep(t,.76,.97),rec.name==='teres-minor'?.92*(1-THREE.MathUtils.smoothstep(t,.05,.36)):.25*(1-THREE.MathUtils.smoothstep(t,0,.13))));
   for(let j=0;j<M;j++){const th=2*Math.PI*j/M;
    const ridges=1+.035*Math.cos(3*th+.65*t)*Math.sin(Math.PI*t);
    let p=center.clone().addScaledVector(w,width*Math.cos(th)*ridges).addScaledVector(depth,thick*Math.sin(th)*(1+.12*Math.cos(th)));
    // All vertices at the two terminal rings are registered to actual source bone surfaces.
    if(i===0)p=closestSurface(rec.scap,p);
    if(i===N-1)p=closestSurface(rec.hum,p);
    pos.push(p.x,p.y,p.z);colors.push(col.r,col.g,col.b);
   }
  }
  for(let i=0;i<N-1;i++)for(let j=0;j<M;j++){const a=i*M+j,b=i*M+(j+1)%M,c=(i+1)*M+j,d=(i+1)*M+(j+1)%M;idx.push(a,b,c,b,d,c);}
  // No duplicate cap vertices: fan closure preserves the exact vertex target.
  for(let j=1;j<M-1;j++){idx.push(0,j+1,j);const k=(N-1)*M;idx.push(k,k+j,k+j+1);}
  const geo=new THREE.BufferGeometry();geo.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));geo.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));geo.setIndex(idx);geo.computeVertexNormals();geo.computeBoundingSphere();
  const mat=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.86,side:THREE.DoubleSide});
  const mesh=new THREE.Mesh(geo,mat),key=shoulderKey(rec),layer=layers.get('muscular');
  mesh.name=key;mesh.userData={key:'muscular|'+key,layer:'muscular',originalMaterial:mat,experimentalShoulder:true};
  // Generated positions are world coordinates; attach to scene rather than the atlas's scaled root.
  for(const old of layer.groups.get(key)||[]){scene.remove(old);old.geometry.dispose();old.userData.originalMaterial.dispose();}
  scene.add(mesh);layer.groups.set(key,[mesh]);mesh.visible=false;
  return mesh;
 }
 function shoulderNote(msg=''){
  const count=[...shoulderRecords.values()].reduce((n,r)=>n+(layers.get('muscular')?.groups.get(shoulderKey(r))?.[0]?.geometry.getAttribute('position').count||0),0);
  const checked=[...shoulderRecords.values()].reduce((n,r)=>n+r.manual.filter(Boolean).length,0);
  $('shoulderNote').textContent=count.toLocaleString()+' new vertices · '+checked+'/24 manually placed landmarks. '+msg+' Seeds are unverified anatomical estimates; terminal rings are projected onto bone triangles. No collision or volume validation.';
 }
 function makeShoulders(){
  if(!layers.has('muscular')){shoulderNote('Original muscle layer unavailable.');return;}
  const errors=[];
  for(const side of ['L','R'])for(const name of Object.keys(shoulderSpecs)){
   const id=name+'|'+side;if(shoulderRecords.has(id))continue;
   try{const rec=seedShoulder(name,side);buildShoulder(rec);shoulderRecords.set(id,rec);}catch(e){errors.push(id+': '+e.message);}
  }
  shoulderNote(errors.join('; '));fillMenu();update();
 }
 function activeShoulder(){return shoulderRecords.get($('shoulderMuscle').value+'|'+$('shoulderSide').value);}
 function clearMarkers(){invalidateAtlas();while(markers.children.length){const m=markers.children[0];markers.remove(m);m.geometry.dispose();}}
 function showMarkers(){
  clearMarkers();const r=activeShoulder();if(!r||!$('shoulderPick').checked||active!=='muscular')return;
  r.points.forEach((p,i)=>{const m=new THREE.Mesh(new THREE.SphereGeometry(r.scap.box.getSize(V3()).length()*.009,14,10),markerMat);m.position.copy(p);markers.add(m);});
 }
 function focusShoulder(){
  const r=activeShoulder();if(!r)return;
  const box=r.scap.box.clone().union(r.hum.box),center=box.getCenter(V3()),radius=box.getSize(V3()).length()/2;
  controls.target.copy(center);camera.position.copy(center).add(new THREE.Vector3(r.outward*radius*2.8,0,.001));camera.near=Math.max(radius/1000,.00001);camera.far=radius*20;camera.updateProjectionMatrix();controls.update();showMarkers();
 }
 function shoulderPick(ray){
  if(active!=='muscular'||!$('shoulderPick').checked)return false;
  const r=activeShoulder();if(!r)return true;
  const i=Number($('shoulderAnchor').value),bone=i===3?r.hum.mesh:r.scap.mesh;
  const hit=ray.intersectObject(bone,false)[0];
  if(!hit){shoulderNote('Click the requested scapula or humerus surface.');return true;}
  const old=r.points[i],oldManual=r.manual[i];r.points[i]=hit.point.clone();r.manual[i]=true;
  try{buildShoulder(r);fillMenu();update();showMarkers();shoulderNote('Landmark updated.');}catch(e){r.points[i]=old;r.manual[i]=oldManual;shoulderNote(e.message);}
  return true;
 }
 $('buildShoulder').onclick=()=>{makeShoulders();$('muscleGroup').value='shoulder';selected='';$('isolate').checked=false;fillMenu();update();focusShoulder();};
 $('shoulderMuscle').onchange=$('shoulderSide').onchange=()=>{showMarkers();focusShoulder();};
 $('shoulderPick').onchange=()=>{if($('shoulderPick').checked){$('cctPick').checked=false;clearCctMarkers();$('context').checked=true;update();focusShoulder();}else clearMarkers();};
 $('shoulderFocus').onclick=focusShoulder;
 $('shoulderExport').onclick=()=>{
  const rows=[...shoulderRecords.values()].map(r=>({muscle:r.name,side:r.side,points:r.points.map(p=>p.toArray()),manual:r.manual}));
  const blob=new Blob([JSON.stringify({version:'0.9',units:'atlas world coordinates',records:rows},null,2)],{type:'application/json'});
  const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='canine-shoulder-landmarks.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);
 };


 // V0.10: separate, reversible, specimen-informed common calcaneal tendon candidates.
 // Atlas axes verified in upstream builder: +Y dorsal, +Z caudal, X mediolateral.
 const cctRecords=new Map(), cctMarkers=new THREE.Group();scene.add(cctMarkers);
 const cctMaterial=new THREE.MeshStandardMaterial({color:0xe4d8bc,roughness:.78,side:THREE.DoubleSide});
 const cctMarkMaterial=new THREE.MeshStandardMaterial({color:0x16a58f,roughness:.55});
 const cctSources={
  gm:/^gastrocnemius_medial_[LR]$/i,gl:/^gastrocnemius_lateral_[LR]$/i,
  sdf:/^flexor-digitorum-superficialis-pelvic_[LR]$/i,
  bf:/^biceps-femoris(?:_[a-z-]+)*_[LR]$/i,
  st:/^semitendinosus(?:_[a-z-]+)*_[LR]$/i,gr:/^gracilis(?:_[a-z-]+)*_[LR]$/i
 };
 function isCctSource(key){return Object.values(cctSources).some(re=>re.test(slug(key)));}
 function isCctCandidate(key){return /^common-calcaneal-tendon_/i.test(slug(key));}
 function cctSurface(name,side){const m=boneMesh(name,side);if(!m)throw Error('Missing '+name+' '+side);return worldSurface(m);}
 function extreme(surface,dir){let best=null,max=-Infinity;for(const p of surface.pts){const v=p.dot(dir);if(v>max){max=v;best=p;}}if(!best)throw Error('Empty source surface');return best.clone();}
 function mix(a,b,t){return a.clone().lerp(b,t);}
 function offset(p,x=0,y=0,z=0){return p.clone().add(new THREE.Vector3(x,y,z));}
 function cctSourceAnchor(id,side,target){
  const layer=layers.get('muscular');let best=null,score=Infinity,source='',usedFibre=false;
  for(const [key,meshes] of layer.groups){
   if(!key.endsWith('_'+side)||!cctSources[id].test(slug(key)))continue;
   for(const mesh of meshes){
    mesh.updateWorldMatrix(true,false);
    const g=mesh.userData.baseGeometry||mesh.geometry,p=g.getAttribute('position');
    const fibre=Object.entries(g.attributes).find(([k,v])=>/fibre|fiber/i.test(k)&&v.itemSize===4)?.[1];
    const hasBelly=fibre&&Array.from({length:p.count},(_,i)=>fibre.getW(i)).some(w=>w<.5);
    for(let i=0;i<p.count;i++){
     if(hasBelly&&fibre.getW(i)>=.5)continue;
     const v=new THREE.Vector3().fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld),d=v.distanceToSquared(target);
     if(d<score){score=d;best=v;source=key;usedFibre=!!hasBelly;}
    }
   }
  }
  if(!best)throw Error('Missing source muscle: '+id+' '+side);
  return {p:best,source,usedFibre};
 }
 function cctSeed(side){
  const tar=cctSurface('tarsus',side),tibia=cctSurface('tibia',side),mt=cctSurface('metatarsus',side);
  const other=cctSurface('tarsus',side==='L'?'R':'L');
  const lat=Math.sign(tar.box.getCenter(V3()).x-other.box.getCenter(V3()).x);
  if(!lat)throw Error('Laterality unresolved');
  // The atlas tarsus is a grouped bone mesh. This caudodorsal seed is NOT a segmented tuber.
  const heel=extreme(tar,new THREE.Vector3(0,.5,1));
  const scale=tibia.box.getSize(V3()).length();
  if(!Number.isFinite(scale)||scale<1e-5)throw Error('Invalid tibia size');
  const r=Math.min(scale*.018,tar.box.getSize(V3()).x*.14);
  if(r<=1e-6)throw Error('Invalid tendon scale');
  const anchors={};
  for(const id of Object.keys(cctSources)){
   const target=offset(heel,id==='gm'||id==='st'||id==='gr'?-lat*r*2:id==='gl'||id==='bf'?lat*r*2:0,scale*(id==='bf'||id==='st'||id==='gr'?.42:.22),-r*2);
   anchors[id]=cctSourceAnchor(id,side,target);
  }
  const digits=boneMesh('phalanges-pelvic',side);
  return {side,tar,tibia,mt,digits:digits?worldSurface(digits):null,lat,heel,scale,r,anchors,manual:false};
 }
 // Closed, tapered elliptic sweep. Each segment keeps its own material/group.
 function cctSweep(points,widths,depths,{rings=64,sides=24,startSurface=null,endSurface=null}={}){
  const clean=points.filter((p,i)=>i===0||p.distanceToSquared(points[i-1])>1e-14);
  if(clean.length!==points.length||clean.length<2)throw Error('Coincident tendon waypoints');
  const curve=new THREE.CatmullRomCurve3(points,false,'centripetal'),pos=[],idx=[];
  for(let i=0;i<rings;i++){
   const t=i/(rings-1),center=curve.getPoint(t),axis=curve.getTangent(t).normalize();
   let w=new THREE.Vector3(1,0,0).addScaledVector(axis,-axis.x);
   if(w.lengthSq()<1e-8)w=new THREE.Vector3(0,0,1).addScaledVector(axis,-axis.z);w.normalize();
   const d=axis.clone().cross(w).normalize(),a=sampleProfile(widths,t),b=sampleProfile(depths,t);
   for(let j=0;j<sides;j++){
    const th=2*Math.PI*j/sides;
    const p=center.clone().addScaledVector(w,a*Math.cos(th)).addScaledVector(d,b*Math.sin(th));
    pos.push(p.x,p.y,p.z);
   }
  }
  // Blend each terminal footprint into the approaching shaft instead of
  // projecting a single ring across the final row of triangles.
  function seat(surface,first){
   const span=Math.max(2,Math.floor(rings*.32));
   for(let j=0;j<sides;j++){
    const at=i=>3*((first?i:rings-1-i)*sides+j);
    const rim=V3().fromArray(pos,at(0));
    const sample=rim.clone();
    if(first){
     // Project slightly into the source to separate samples near pointed muscle tips.
     const inward=rim.clone().sub(V3().fromArray(pos,at(1))).normalize();
     sample.addScaledVector(inward,.45*rim.distanceTo(points[0]));
    }
    const delta=closestSurface(surface,sample).sub(rim);
    for(let i=0;i<span;i++){
     const k=at(i);
     V3().fromArray(pos,k).addScaledVector(delta,1-THREE.MathUtils.smoothstep(i,0,span)).toArray(pos,k);
    }
   }
  }
  if(startSurface)seat(startSurface,true);
  if(endSurface)seat(endSurface,false);
  for(let i=0;i<rings-1;i++)for(let j=0;j<sides;j++){const a=i*sides+j,b=i*sides+(j+1)%sides,c=(i+1)*sides+j,d=(i+1)*sides+(j+1)%sides;idx.push(a,b,c,b,d,c);}
  for(let j=1;j<sides-1;j++){idx.push(0,j+1,j);const k=(rings-1)*sides;idx.push(k,k+j,k+j+1);}
  if(pos.some(v=>!Number.isFinite(v)))throw Error('Nonfinite tendon coordinates');
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setIndex(idx);g.computeVertexNormals();g.computeBoundingSphere();return g;
 }
 // A distance to the whole phalanges mesh can silently select another toe.
 // Trace each disconnected piece from a distal seed, then project only onto it.
 function connectedVertices(surface,seed){
  const {mesh,pts}=surface,idx=mesh.geometry.index;
  const neighbors=pts.map(()=>[]);
  for(let i=0;i<idx.count;i+=3){
   const a=idx.getX(i),b=idx.getX(i+1),c=idx.getX(i+2);
   neighbors[a].push(b,c);neighbors[b].push(c,a);neighbors[c].push(a,b);
  }
  const component=new Set([seed]);
  for(const i of component)for(const j of neighbors[i])component.add(j);
  return component;
 }
 function toeSurface(surface,tip,limit=.021){
  const {mesh,pts}=surface,idx=mesh.geometry.index;
  let seed=0;
  for(let i=0;i<pts.length;i++)if(pts[i].distanceToSquared(tip)<pts[seed].distanceToSquared(tip))seed=i;
  if(pts[seed].distanceTo(tip)>.002)throw Error('Unrecognized digital tip');
  const component=connectedVertices(surface,seed);
  const faces=[],others=[];
  for(let i=0;i<idx.count;i+=3){
   const list=component.has(idx.getX(i))?faces:others;
   for(let j=0;j<3;j++)list.push(pts[idx.getX(i+j)]);
  }
  const part=worldSurface(new THREE.Mesh(new THREE.BufferGeometry().setFromPoints(faces),pawMaterial));
  if(part.box.getSize(V3()).length()>limit)throw Error('Digital bones are fused');
  part.component=Math.min(...component);
  part.others=new THREE.Mesh(new THREE.BufferGeometry().setFromPoints(others),pawMaterial);
  return part;
 }
 // The imported distal strands are separate connected pieces. Keep only
 // the proximal muscle, including its original distal cross-section.
 // Round the ragged distal CT section into its tendon. Keep this
 // deformation local to the detached end of the retained muscle.
 function taperBelly(surface,anchor){
  const {pts,mesh,box}=surface,g=mesh.geometry,pos=g.attributes.position;
  const end=box.min.y,falloff=.023;
  const weights=pts.map(p=>1-THREE.MathUtils.smoothstep(p.y-end,0,falloff));
  const near=pts.map(()=>new Set());
  for(let i=0;i<g.index.count;i+=3)for(let j=0;j<3;j++){
   const a=g.index.getX(i+j),b=g.index.getX(i+(j+1)%3);
   near[a].add(b);near[b].add(a);
  }
  let smooth=pts;
  for(let pass=0;pass<4;pass++)smooth=smooth.map((p,i)=>{
   if(!weights[i])return p;
   const v=V3();
   for(const j of near[i])v.add(smooth[j]);
   return mix(p,v.divideScalar(near[i].size),weights[i]*.46);
  });
  const tip=Math.min(...smooth.map(p=>p.y));
  const center=new THREE.Box3().setFromPoints(smooth.filter(p=>p.y<tip+.004)).getCenter(V3());
  const stretch=anchor.y-tip;
  for(let i=0;i<smooth.length;i++){
   const p=smooth[i],dy=p.y-tip;
   if(dy>=falloff)continue;
   const w=1-THREE.MathUtils.smoothstep(dy,0,falloff);
   const scale=1-.46*w;
   const x=center.x+(p.x-center.x)*scale+w*(anchor.x-center.x);
   const z=center.z+(p.z-center.z)*scale+w*(anchor.z-center.z);
   pos.setXYZ(i,x,p.y+w*stretch,z);
  }
  g.computeVertexNormals();
  return worldSurface(mesh);
 }
 function proximalBelly(key,src){
  const idx=src.mesh.geometry.index;
  const seed=src.pts.indexOf(src.pts.reduce((a,b)=>a.y>b.y?a:b));
  const mask=connectedVertices(src,seed),points=[],faces=[],map=new Map();
  for(const i of mask){map.set(i,points.length);points.push(src.pts[i]);}
  for(let i=0;i<idx.count;i+=3)if(mask.has(idx.getX(i))){
   for(let j=0;j<3;j++)faces.push(map.get(idx.getX(i+j)));
  }
  if(points.length<950||Math.min(...points.map(p=>p.y))<.130)throw Error('Unrecognized distal muscle '+readable(key));
  const g=new THREE.BufferGeometry().setFromPoints(points);
  g.setIndex(faces);g.computeVertexNormals();
  return worldSurface(new THREE.Mesh(g,pawMaterial));
 }
 // Rest-pose estimates for the pinned Vet Atlas meshes. Coordinates are in
 // mm. Each side uses its own muscle surfaces and toe components.
 function hindPlan(meshes,side){
  const paths=[],sign=side==='L'?-1:1;
  const mm=([x,y,z])=>new THREE.Vector3(sign*x,y,z).multiplyScalar(.001);
  const muscle=id=>'dog_muscular_'+id+'_'+side;
  const bone=id=>'dog_skeletal_'+id+'_'+side;
  const surfaces=new Map();
  function surface(key){
   if(!meshes.has(key))throw Error('Missing '+readable(key));
   if(!surfaces.has(key))surfaces.set(key,worldSurface(meshes.get(key)));
   return surfaces.get(key);
  }
  function belly(id){
   const key=muscle(id);
   return {key,cut:proximalBelly(key,surface(key))};
  }
  function route(src,name,target,points,width,depth,tip,branch){
   const to=typeof target==='string'?bone(target):target.key;
   if(!branch&&name!=='lateral-digital-extensor')src.cut=taperBelly(src.cut,mm(points[0]));
   const start=branch?.surface||src.cut,distal=typeof target==='string'?surface(to):target.surface;
   // Only hind digit V has a shared middle/distal surface in this atlas.
   const landing=tip?toeSurface(distal,mm(tip),name.endsWith('-V') ? .023 : .021):distal;
   const pts=points.map(mm),origin=closestSurface(start,pts[0]),end=closestSurface(landing,pts.at(-1));
   if(origin.distanceTo(pts[0])>.004||end.distanceTo(pts.at(-1))>.003)throw Error('Unrecognized landmarks for '+name);
   pts[0]=origin;pts[pts.length-1]=end;
   const geometry=cctSweep(pts,width.map(x=>x*.001),depth.map(x=>x*.001),
    {rings:points.length*8,sides:16,startSurface:start,endSurface:landing});
   const key='hind_'+name+'_'+side;
   paths.push({key,name,from:src.key,to,origin,end,geometry,ring:16,stump:start.mesh,proximal:src.cut.mesh,
    startPath:branch?.key,endPath:typeof target!=='string',toe:tip?landing.mesh:null,others:landing.others,component:landing.component});
   return {key,surface:worldSurface(new THREE.Mesh(geometry,pawMaterial))};
  }
  const toes='phalanges-pelvic';
  const tips={II:[75.7,13,266.5],III:[80.7,2.5,256],IV:[84.2,2,260.5],V:[91,20.7,268.5]};
  const middle={II:[73,20,277],III:[79,11,269],IV:[87,9,273],V:[90,21,280]};
  // The long extensor crosses the dorsal hock as a bundle. The slip to
  // digit III carries the common portion down to the metatarsal bases.
  const edl=belly('extensor-digitorum-longus');
  const ext=(id,p,branch)=>route(edl,'long-digital-extensor-'+id,toes,p,
    branch?[.65,.92,.7,.8]:[1.1,1.85,1.6,.92,.75,.85],branch?[.4,.55,.42]:[.7,.98,.78,.48,.45],tips[id],branch);
  const dorsum=ext('III',[[81.5,134,286],[83,129,284],[81,118,288],[78,108,294],[78,95,296],[78,82,296],[78,68,295],
   [78,46,292],[78,29,289],[78,24,285],[79,18,277],[80,14,269],[80,10.8,262.5]]);
  ext('II',[[76,80,296.8],[73.8,76.5,297],[71,54,295],[70,39,292],[70,32,289],[71.5,28,283],[73,25.5,277],[75.8,24,270.5],[75.9,21.3,271.1]],dorsum);
  ext('IV',[[80,79,296.8],[82.3,75,297],[83,54,295],[84,37,294],[85.5,24,292],[85.3,20,283],[85.2,15,276],[86.3,12,269],[86.4,9,266.7]],dorsum);
  const lateral=ext('V',[[79,84,296.7],[83,76,297.5],[87,60,297.5],[89,44,296],[90,35,294],[91,29,289],[91,25.5,281],[91,23,272]],dorsum);
  route(belly('extensor-digitorum-lateralis'),'lateral-digital-extensor',lateral,
   [[84,177.9,278.3],[84,162,286],[85,140,298],[87,121,306],[90,107,306],[90,87,303],[90,74,300],[92,56,299],[92.6,43,296.3],[91,40,295.7]],
   [.88,1.13,.89,.67],[.55,.72,.57,.39]);
  route(belly('tibialis-cranialis'),'cranial-tibial','metatarsus',
   [[79,144,278],[76,134,279],[71,120,287],[67,108,295],[64,98,302],[64,85,306],[65,77,306],[68,74,306]],
   [1.3,1.7,1.45,1.27],[.81,.94,.84,.6]);
  const fib=belly('fibularis-longus');
  const turn=route(fib,'fibularis-longus-plantar','metatarsus',
   [[87,185,274],[87,174,279],[87,153,294],[88,133,306],[88,118,312],[90,104,313],[90,92,315],[88,85,318],[82,80,318],[77,76,316],[73,72,313],[72,72,308]],
   [1.4,1.3,1.08,.98],[.88,.8,.68,.55]);
  route(fib,'fibularis-longus-tarsal','tarsus',[[89.5,92,314],[89.5,89,310],[86.5,89,308]],[.6,.72,.83],[.45,.48,.41],null,turn);
  // The two modeled deep heads meet near the proximal metatarsus. Run
  // their shared trunk with III and branch plantarly at mid-metatarsus.
  const deep=belly('flexor-digitorum-profundus-pelvic_lateral');
  const flex=(id,p,branch)=>route(deep,'deep-flexor-'+id,toes,p,
   branch?[.68,.98,.92,.74]:[1.2,1.85,1.6,1.82,.95,.84],branch?[.51,.63,.46]:[.74,1.08,.9,.98,.56,.42],tips[id],branch);
  const plantar=flex('III',[[73.5,151,296],[72,140,303],[69,127,312],[68.7,116,319],[69,105,320],
   [70,93,319],[72,80,318],[76,69,316],[79,57,311],[79,41,307],[79,26,306],[79,15,304],
   [79,12.5,294],[79,8.6,281],[80,5,272],[80,2.6,266],[80,1.9,262],[80,4,261]]);
  flex('II',[[77.4,55,311],[74,48,309],[72,35,306],[71,24,306],[71,20,300],[72,17,286],[73,13,278],[75,11,272],[75,13.2,270]],plantar);
  flex('IV',[[80.7,54,311],[83,45,311],[85,30,310],[85,17,310],[85,12,304],[86,10,290],[87,5.7,280],[87,2.5,273],[87,1.0,268],[87,1,265.6],[87,3,265.4]],plantar);
  flex('V',[[80.5,58,312],[85,51,313],[89,40,312],[91,29,311],[91,21,305],[91,19,291],[91,14,283],[91,11.5,277],[91,11.6,274],[91,14.1,274]],plantar);
  route(belly('flexor-digitorum-profundus-pelvic_medial'),'medial-deep-flexor',plantar,
   [[68.5,151,294],[66,143,298],[63,127,307],[62,115,312],[63,100,314],[65,89,315],[67.5,79,317],[69.3,75,318],[71,75,318]],
   [1,1.08,.84,.7],[.65,.75,.54,.42]);
  // Continue from the distal lip of the existing superficial flexor cap.
  const sdf=belly('flexor-digitorum-superficialis-pelvic');
  const cap=surface(muscle('common-calcaneal-tendon_superficial-digital-flexor-wrap_candidate'));
  const heelStart=V3();
  for(let i=0;i<24;i++)heelStart.add(cap.pts[i]);
  sdf.cut=taperBelly(sdf.cut,heelStart.divideScalar(24).add(V3().set(0,-.0015,0)));
  const wrap={key:cap.mesh.name,surface:cap};
  const shallow=(id,p,branch)=>route(sdf,'superficial-flexor-'+id,toes,p,
   branch?[.72,.92,.89,.72]:[2.6,2.55,1.6,1,.88,.84],branch?[.5,.56,.43]:[.8,1,.82,.55,.43],middle[id],branch||wrap);
  const fan=shallow('III',[[76.6,121.6,331.6],[77,111,328],[77,95,325],[78,83,322],[78,69,319],
   [78,55,316],[78,37,312],[78,18,310],[77,10,303],[77,9,291],[77,6.7,282],[77.6,5,276],[78,7.2,274]]);
  shallow('II',[[75.3,79,322],[72.5,74,320],[70,55,314],[69,35,311],[69,22,310],[69,17,301],[70,16,289],[70,15,281],[71,17,279]],fan);
  shallow('IV',[[81,76,321.5],[83.5,71,319],[84,49,315],[84,29,314],[84,15,313],[84,9,306],[84,7,291],[84,3.5,280],[85,3.4,277],[85.5,6,277]],fan);
  shallow('V',[[80,82,323],[85,76,321],[89,61,318],[92,44,316],[94,30,314],[94,19,308],[94,18,292],[94,14,283],[92.5,16,281]],fan);
  for(const family of ['long-digital-extensor','deep-flexor','superficial-flexor']){
   const pieces=paths.filter(p=>p.name.startsWith(family+'-')).map(p=>p.component);
   if(new Set(pieces).size!==4)throw Error('Ambiguous hind digit targets');
  }
  const digital=paths.filter(r=>r.toe);
  if(new Set(digital.map(r=>r.component)).size!==7)throw Error('Unexpected hind phalanx layout');
  return paths;
 }
 // These four bellies are absent from the imported atlas. Each row gives
 // the centerline, half-width and half-depth in the same mm frame as pawPlan.
 const forearmFits={
  'extensor-digitorum-lateralis-thoracic':[
   [[86,241,162],[87,226,163],[87,205,165],[87,180,167],[86,152,169],[88,124,171],[91,108,171]],
   [1.4,3.1,3.4,2.6,1.65,1.12,1],[1.6,3.5,3.8,3.3,1.9,1.3,1]],
  'abductor-digiti-I-longus':[
   [[79,178,165],[81,163,169],[83,145,174],[84,129,177],[82,117,182]],
   [1,2.6,3.1,1.8,.9],[1,2.6,3.2,2.1,.66]],
  'ulnaris-lateralis':[
   [[84,241,155],[83,222,154],[82,195,155],[82,171,158],[81,142,159],[81,112,161]],
   [1.4,4.1,4.7,4,2.35,1.4],[1.7,4.1,4.8,4,2.2,1.5]],
  'flexor-carpi-radialis':[
   [[49,241,154],[52,223,153],[55,198,160],[58,174,164],[61,148,166],[63,112,168]],
   [1.6,4,4.8,3.7,1.8,1.3],[1.8,4.7,5.4,4.3,1.6,.9]]
 };
 // Forepaw guide points in mm on the pinned Vet Atlas rest pose. Reflect only
 // the guide, then fit each side to its own triangles. These are hypotheses.
 function pawPlan(meshes,side){
  const paths=[],sign=side==='L'?-1:1;
  const mm=([x,y,z])=>new THREE.Vector3(sign*x,y,-z).multiplyScalar(.001);
  const bone=name=>'dog_skeletal_'+name+'_'+side;
  const targets=new Map();
  function source(name){
   const key='dog_muscular_'+name+'_'+side,m=meshes.get(key);
   if(!m)throw Error('Missing '+readable(key));
   const surface=worldSurface(m),idx=m.geometry.index;
   // Preserve the proximal tube. Cap its last complete cross-section above
   // the carpus so the old distal geometry cannot pierce the new paths.
   const vertices=[],faces=[],map=new Map(),rim=new Set(),edges=[];
   const keep=i=>surface.pts[i].y>.106;
   function vertex(i){
    if(!map.has(i)){map.set(i,vertices.length);vertices.push(surface.pts[i]);}
    return map.get(i);
   }
   for(let i=0;i<idx.count;i+=3){
    const f=[idx.getX(i),idx.getX(i+1),idx.getX(i+2)],n=f.filter(keep).length;
    if(n===3)faces.push(...f.map(vertex));
    if(n===2){
     const j=f.findIndex(x=>!keep(x)),a=f[(j+1)%3],b=f[(j+2)%3];
     rim.add(a);rim.add(b);edges.push([vertex(a),vertex(b)]);
    }
   }
   if(rim.size!==18||edges.length!==18)throw Error('Unrecognized forearm mesh');
   const center=V3();
   for(const i of rim)center.add(surface.pts[i]);
   center.divideScalar(rim.size);
   const hub=vertices.length;vertices.push(center);
   for(const [a,b] of edges)faces.push(a,b,hub);
   const g=new THREE.BufferGeometry().setFromPoints(vertices);
   g.setIndex(faces);g.computeVertexNormals();
   const stump=new THREE.Mesh(g,pawMaterial);
   return {key,center,stump,cut:worldSurface(stump)};
  }
  function fitted(id){
   const [line,width,depth]=forearmFits[id],points=line.map(mm);
   const g=cctSweep(points,width.map(x=>x*.001),depth.map(x=>x*.001),{rings:64,sides:16});
   const stump=new THREE.Mesh(g,pawMaterial);
   return {key:'dog_muscular_'+id+'_candidate_'+side,center:points.at(-1),stump,cut:worldSurface(stump)};
  }
  function path(src,name,target,start,points,width,depth,tip,branch){
   const endPath=typeof target!=='string',to=endPath?target.key:bone(target);
   if(!endPath&&!targets.has(to)){
    if(!meshes.has(to))throw Error('Missing '+readable(to));
    targets.set(to,worldSurface(meshes.get(to)));
   }
   const surface=endPath?target.surface:targets.get(to),pts=points.map(mm);
   const endSurface=tip?toeSurface(surface,mm(tip),target==='metacarpus' ? .024 : .021):surface;
   const base=branch?.surface||src.cut;
   const origin=closestSurface(base,branch?mm(start):src.center.clone().add(mm(start)));
   if(branch&&origin.distanceTo(mm(start))>.003)throw Error('Unexpected branch at '+name);
   const anchor=pts.pop(),end=closestSurface(endSurface,anchor);
   if(end.distanceTo(anchor)>.003||origin.distanceTo(pts[0])>.020)throw Error('Unexpected forepaw landmarks for '+name);
   const geometry=cctSweep([origin,...pts,end],width.map(x=>x*.001),depth.map(x=>x*.001),
    {rings:points.length*10,sides:16,startSurface:base,endSurface});
   const key='paw_'+name+'_'+side;
   paths.push({key,name,from:src.key,to,origin,end,geometry,ring:16,stump:base.mesh,proximal:src.stump,
    startPath:branch?.key,endPath,toe:tip?endSurface.mesh:null,others:endSurface.others,component:endSurface.component});
   return {key,surface:worldSurface(new THREE.Mesh(geometry,pawMaterial))};
  }
  const ecr=source('extensor-carpi-radialis'),edc=source('extensor-digitorum-communis'),fcu=source('flexor-carpi-ulnaris');
  for(const [i,digit] of ['II','III'].entries()){
   const s=i?1:-1;
   path(ecr,'radial-extensor-MC-'+digit,'metacarpus',[s,0,0],[
    [77.5+s,98,186.5],[75+s*1.3,88,184],[72+s*1.7,79,180.55],
    [71+s*2.2,73,184.3],[71+s*2.7,69,185],[71+s*3,66,184]
   ],[.94,1,1.12,1.43],[.63,.72,.67,.54]);
  }
  path(fcu,'ulnar-flexor-accessory-carpal','carpus',[0,0,0],[
   [69.8,98,151.7],[70,88,150.9],[69.8,82.5,150.1],[69.5,79,150.5]
  ],[2.75,1.85,1.55,1.95],[1.96,1.32,1.04,.88]);
  // Four adjacent digital slips pass the dorsal wrist lateral to ECR.
  // Fan out beyond the retinaculum. Digit I is the dewclaw.
  const digits=[
   ['II',[64,16,232],[[73,57,189.5],[67,42,196],[64,36,202],[63,33,214],[61,27,223],[60,23,226]]],
   ['III',[67,6,232],[[76,57,188],[74,42,193],[73,27,201],[73,19,206],[71,13,215],[69,10,223],[66.9,7,229.3]]],
   ['IV',[75,10,231],[[79,57,184.5],[78,42,191],[78,27,198],[78.5,19,205],[78,15.6,216],[76,13,224],[75,11,228]]],
   ['V',[83.5,8.5,211.5],[[82,57,181],[82.5,42,183],[84,28,189],[85,21,194],[85.3,15,202],[84.7,11.5,206],[83.5,10,209]]]
  ];
  const common={};
  for(const [i,[id,tip,tail]] of digits.entries()){
   const j=i-1.5;
   common[id]=path(edc,'common-digital-extensor-'+id,'phalanges-thoracic',[j*.38,0,-j*1.08],[
    [84.55+j*1.18,99,186.6-j*.62],[82+j*1.28,89,184.6-j*.83],
    [80+j*1.36,79,181.9-j*.89],[79+j*1.68,69,184.5-j*1.62],...tail
   ],[.52,.62,.78,.75,.95],[.52,.46,.46,.49,.45],tip);
  }
  // The lateral extensor passes lateral to the common bundle. Its three
  // branches join the corresponding common slips, never a fourth toe.
  const lateral=fitted('extensor-digitorum-lateralis-thoracic');
  const main=path(lateral,'lateral-digital-extensor-IV',common.IV,[0,0,0],
   [[92,98,171],[92,90,171],[87,80,173],[85,70,176],[84,61,181],[83,51,189],[82,39,197],[81,29,204],[80,21,209],[79,18,213]],
   [1,.93,.88,.56,.49,.45],[.96,.89,.7,.39,.35,.32]);
  path(lateral,'lateral-digital-extensor-III',common.III,[83,63,181],
   [[81,57,187],[79,48,194],[78,37,201],[77,28,206],[75,21,210],[72,15,213]],
   [.37,.43,.46],[.29,.32,.32],null,main);
  path(lateral,'lateral-digital-extensor-V',common.V,[86,63,181],
   [[87,61,181],[87,56,181],[86,48,184],[87,36,191],[87,27,197],[86,21,202],[85,17,204]],
   [.38,.45,.48],[.28,.31,.33],null,main);
  // Project only onto the small separate first metacarpal, not the
  // adjoining carpal row or the much larger metacarpals II–V.
  path(fitted('abductor-digiti-I-longus'),'abductor-MC-I','metacarpus',[0,0,0],
   [[81,112,184.5],[80.8,107,190.5],[76,103,191],[70,95,188],[66,88,184],[64,82,182],[63,76,181],[63,72,180]],
   [.59,.72,.72,.9],[.48,.49,.54,.58],[65,74,176]);
  const ulnar=fitted('ulnaris-lateralis');
  const fifth=path(ulnar,'ulnaris-lateralis-MC-V','metacarpus',[0,0,0],
   [[82,101,162],[85,94,163],[88,85,164],[86,74,165],[85,65,166],[82,62,167]],
   [1.25,1.15,.92,1.12],[1,.94,.64,.68]);
  path(ulnar,'ulnaris-lateralis-accessory-carpal','carpus',[83,95,162],
   [[81,91,160],[79,87,158],[76,83,156],[74,80,154]],
   [.68,.85,1.11],[.46,.61,.7],null,fifth);
  const flexor=fitted('flexor-carpi-radialis');
  const radial=path(flexor,'radial-flexor-MC-III','metacarpus',[0,0,0],
   [[63,100,168],[62,90,168],[62,81,166],[65,74,165],[69,67,166],[72,63,170]],
   [1.25,1.16,.96,.7],[.76,.69,.55,.49]);
  path(flexor,'radial-flexor-MC-II','metacarpus',[63,78,166],
   [[62,73,167],[63,68,168],[65,64,170],[69,63,178]],
   [.54,.69,.81],[.36,.4,.47],null,radial);
  const toes=paths.filter(r=>r.toe&&r.to.endsWith('phalanges-thoracic_'+side));
  if(new Set(toes.map(r=>r.component)).size!==4)throw Error('Ambiguous digital targets');
  return paths;
 }
 // Landmark seeds in the pinned rest mesh, in mm. +X denotes lateral on
 // either side. Each patch is fitted to both the belly and the named bone.
 const originGuides={
  'extensor-digitorum-lateralis-thoracic':[
   ['humerus','Lateral epicondyle',[83,249,-161],[86,241,-162],1,[86,248,-161]]],
  'ulnaris-lateralis':[
   ['humerus','Lateral epicondyle',[83,249,-155],[84,241,-155],1.1]],
  'abductor-digiti-I-longus':[
   ['ulna','Craniolateral ulna',[75,180,-163],[79,178,-165],.63,[78,180,-162]]],
  'flexor-carpi-radialis':[
   ['humerus','Medial epicondyle',[51,252,-156],[49,241,-154],.94,[47,250,-155]],
   ['radius','Medial radial contribution',[63,188,-169],[60,174,-167],1.3]],
  'extensor-carpi-radialis':[
   ['humerus','Lateral supracondylar crest',[76,264,-163],[80,263,-172],1.9]],
  'extensor-digitorum-communis':[
   ['humerus','Lateral epicondyle',[84,250,-164],[85,244,-169],1.2,[86,248,-166]]],
  'flexor-carpi-ulnaris':[
   ['humerus','Humeral head · medial epicondyle',[50,250,-154],[52,249,-147],2],
   ['ulna','Ulnar head · olecranon',[54,258,-136],[53,252,-140],1.7]],
  'extensor-digitorum-longus':[
   ['femur','Extensor fossa',[80,268,206],[92,225,244],1.7,[83,262,207],[84,253,212],[83,246,220],[87,237,232]]],
  'tibialis-cranialis':[
   ['tibia','Cranial border of proximal tibia',[76,240,213],[93,226,227],2.65,[86,234,219]]],
  'fibularis-longus':[
   ['tibia','Lateral proximal tibia',[85,254,225],[94,235,244],1.8,[89,244,232]],
   ['fibula','Head of fibula',[75,251,236],[89,233,248],1.55,[83,245,240]]],
  'extensor-digitorum-lateralis':[
   ['fibula','Lateral proximal fibula',[77,237,239],[86,232,254],1.35,[80,235,248]]],
  'flexor-digitorum-profundus-pelvic_lateral':[
   ['fibula','Caudal proximal fibula',[75,224,249],[88,227,257],2],
   ['tibia','Caudolateral tibia',[65,216,247],[78,221,256],2,[69,217,254]]],
  'flexor-digitorum-profundus-pelvic_medial':[
   ['tibia','Caudal proximal tibia',[63,250,234],[80,247,244],1.75,[71,247,241]]],
  'flexor-digitorum-superficialis-pelvic':[
   ['femur','Lateral supracondylar tuberosity',[76,280,220],[81,273,235],1.65,[76,282,229]]],
  'gastrocnemius_lateral':[
   ['femur','Lateral supracondylar tuberosity',[81,279,218],[84,282,229],1.9]],
  'gastrocnemius_medial':[
   ['femur','Medial supracondylar tuberosity',[60,283,217],[69,285,226],1.8]]
 };
 function originsFor(key,cut,meshes){
  const side=key.slice(-1),id=stem(key),start=worldSurface(cut);
  const mm=([x,y,z])=>V3().set(side==='L'?-x:x,y,z).multiplyScalar(.001);
  return originGuides[id].map(([bone,title,seed,base,width,...via])=>{
   const to='dog_skeletal_'+bone+'_'+side,target=worldSurface(meshes.get(to));
   const origin=closestSurface(start,mm(base)),end=closestSurface(target,mm(seed));
   if(origin.distanceTo(mm(base))>.006||end.distanceTo(mm(seed))>.006)throw Error('Unrecognized origin '+title);
   const w=width*.001;
   const points=[origin,...via.reverse().map(mm),end];
   const geometry=cctSweep(points,[w*1.4,w*.84,w],[w*.55,w*.48,w*.55],
    {rings:32,sides:16,startSurface:start,endSurface:target});
   return {key:'origin_'+id+'-'+bone+'_'+side,from:key,to,name:title,origin,end,geometry,ring:16,stump:cut};
  });
 }
 // The atlas does not contain delineated junctions. Estimate a band on
 // each retained belly, independently of where its replacement mesh starts.
 // Forearm means and SD in mm, canine cadavers, PMC10561507 table 2.
 const foreLengths={
  'extensor-carpi-radialis':[[137.9,17.8],[90.8,13]],
  'extensor-digitorum-communis':[[191.5,19],[242.5,24.2],[254.7,24.6],[209.3,20.7]]
 };
 // Fraction of retained belly height from distal tip, band half-width
 // and superficial extension in mm. Local fits to the taper, not measured
 // coordinates. The lateral deep flexor has a broad caudal aponeurosis.
 const taperGuides={
  'extensor-digitorum-lateralis-thoracic':[.45,10,12],
  'abductor-digiti-I-longus':[.22,7,8],
  'ulnaris-lateralis':[.19,11,9],
  'flexor-carpi-radialis':[.45,11,12],
  'flexor-carpi-ulnaris':[.13,11,7],
  'tibialis-cranialis':[.25,12,10],
  'extensor-digitorum-longus':[.16,9,6],
  'extensor-digitorum-lateralis':[.10,5,3],
  'fibularis-longus':[.12,6,5],
  'flexor-digitorum-profundus-pelvic_lateral':[.17,10,32],
  'flexor-digitorum-profundus-pelvic_medial':[.14,10,10],
  'flexor-digitorum-superficialis-pelvic':[.10,12,17],
  'gastrocnemius_lateral':[.15,15,30],
  'gastrocnemius_medial':[.13,15,26]
 };
 function pathLength(r){
  const p=r.geometry.attributes.position,prev=V3(),center=V3(),v=V3();
  let length=0;
  for(let i=0;i<p.count;i+=r.ring){
   center.setScalar(0);
   for(let j=0;j<r.ring;j++)center.add(v.fromBufferAttribute(p,i+j));
   center.divideScalar(r.ring);
   if(i)length+=prev.distanceTo(center);
   prev.copy(center);
  }
  return length;
 }
 function junction(key,cut,branches,meshes){
  const id=stem(key),side=key.slice(-1),means=foreLengths[id];
  const {box,pts}=worldSurface(cut),height=box.max.y-box.min.y;
  const lateral=side==='L'?-1:1;
  // Follow the local center of the curved muscle. Using the bounding
  // box alone misplaces the slips where the forearm bends at the elbow.
  const n=Math.ceil(height/.005),sections=[],centers=[],distance=[0];
  for(let i=0;i<=n;i++){
   const y=box.min.y+height*i/n;
   const band=new THREE.Box3().setFromPoints(pts.filter(p=>Math.abs(p.y-y)<.006));
   if(band.isEmpty())throw Error('Discontinuous belly '+id);
   const c=band.getCenter(V3());c.y=y;
   centers.push(c);sections.push(band);
   if(i)distance.push(distance[i-1]+c.distanceTo(centers[i-1]));
  }
  const fit=taperGuides[id],levels=[],spreads=[];
  if(means){
   const ulna=worldSurface(meshes.get('dog_skeletal_ulna_'+side));
   const scale=extreme(ulna,V3().set(0,1,0)).distanceTo(extreme(ulna,V3().set(0,-1,0)))/.2146;
   means.forEach(([length,sd],i)=>{
    const r=branches[i],remaining=length*.001*scale-pathLength(r)+r.origin.y-box.min.y;
    const j=distance.findIndex(d=>d>=remaining);
    if(j<1)throw Error('Tendon estimate outside retained surface');
    levels.push(THREE.MathUtils.lerp(centers[j-1].y,centers[j].y,
     (remaining-distance[j-1])/(distance[j]-distance[j-1])));
    spreads.push(sd*scale);
   });
  }else levels.push(box.min.y+height*fit[0]);
  const half=(fit?.[1]||10)*.001,weight=[],rgb=[],trace=[];
  const red=new THREE.Color(0xa33326),pearl=new THREE.Color(0xf2dfb8);
  for(const p of pts){
   const u=THREE.MathUtils.clamp(n*(p.y-box.min.y)/height,0,n),i=Math.min(n-1,Math.floor(u));
   const b=new THREE.Box3(mix(sections[i].min,sections[i+1].min,u-i),mix(sections[i].max,sections[i+1].max,u-i));
   const c=mix(centers[i],centers[i+1],u-i);
   const x=(p.x-c.x)*lateral/Math.max(.0001,b.max.x-b.min.x);
   const z=(p.z-c.z)/Math.max(.0001,b.max.z-b.min.z);
   let level=levels[0];
   if(means){
    // The radial pair separate medially/laterally. Digital slips run
    // from cranial to caudal across the retained elliptical section.
    const across=levels.length===2?x:z;
    level=sampleProfile(levels,THREE.MathUtils.clamp(.5+across*1.42,0,1));
    // Carry a tongue of tendon up one face of the shared belly without
    // changing the length estimates or painting a transverse collar.
    level+=.009*THREE.MathUtils.smoothstep(levels.length===2?-z:x,0,.5);
   }else{
    const face=/^(tibialis|extensor-digitorum-longus)/.test(id)?-z:
     /^(fibularis|extensor-digitorum-lateralis)/.test(id)?x:z;
    level+=.001*fit[2]*THREE.MathUtils.smoothstep(face,-.12,.5);
   }
   const w=1-THREE.MathUtils.smoothstep(p.y-level,-half,half);
   weight.push(w);
   const color=red.clone().lerp(pearl,w);
   rgb.push(color.r,color.g,color.b);
  }
  // Trace the interpolated midpoint directly on the triangles. The line
  // is an inspection aid. It is not a segmented tissue plane.
  const idx=cut.geometry.index;
  for(let i=0;i<idx.count;i+=3)for(let j=0;j<3;j++){
   const a=idx.getX(i+j),b=idx.getX(i+(j+1)%3);
   if((weight[a]<.5)===(weight[b]<.5))continue;
   trace.push(mix(pts[a],pts[b],(.5-weight[a])/(weight[b]-weight[a])));
  }
  if(!trace.length||trace.length%2)throw Error('Missing junction contour');
  const bounds=new THREE.Box3().setFromPoints(trace);
  return {rgb,trace,bounds,levelsMm:levels.map(v=>v*1000),spreadsMm:spreads,
   halfWidthMm:half*1000,method:means?'Scaled cadaver lengths':'Estimated surface taper'};
 }
 // Refit only the proximal rings of the three existing heel components.
 // Retain their heel locations, distal branching and original audit meshes.
 function heelFit(key,cut,meshes){
  const name=key.includes('gastrocnemius')?'gastrocnemius-'+(key.includes('medial')?'medial':'lateral')+'-slip':
   key.startsWith(pelvicSdf)?'superficial-digital-flexor-wrap':null;
  if(!name)return null;
  const part='dog_muscular_common-calcaneal-tendon_'+name+'_candidate_'+key.slice(-1);
  const m=meshes.get(part),geometry=m.geometry.clone(),p=geometry.attributes.position;
  const surface=worldSurface(cut);
  // Flare only the fitted proximal slip. Keep the common trunk and flexor cap fixed.
  const flare=key.startsWith(pelvicSdf) ? .42 : .72;
  for(let i=0;i<12;i++){
   const center=V3(),v=V3();
   for(let j=0;j<24;j++)center.add(v.fromBufferAttribute(p,i*24+j));
   center.divideScalar(24);
   const scale=1+flare*(1-THREE.MathUtils.smoothstep(i,0,12));
   for(let j=0;j<24;j++){
    const k=i*24+j;
    v.fromBufferAttribute(p,k).sub(center).multiplyScalar(scale).add(center);
    p.setXYZ(k,v.x,v.y,v.z);
   }
  }
  for(let j=0;j<24;j++){
   const v=V3().fromBufferAttribute(p,j),next=V3().fromBufferAttribute(p,j+24);
   const query=v.clone().addScaledVector(v.clone().sub(next).normalize(),.0009);
   const delta=closestSurface(surface,query).sub(v);
   for(let i=0;i<12;i++){
    const k=i*24+j,pt=V3().fromBufferAttribute(p,k).addScaledVector(delta,1-THREE.MathUtils.smoothstep(i,0,12));
    p.setXYZ(k,pt.x,pt.y,pt.z);
   }
  }
  geometry.computeVertexNormals();geometry.computeBoundingSphere();
  return {part,geometry};
 }
 // Weld within one fitted muscle, after conversion to its final Float32
 // coordinates. Keep independent tissues separate even at shared attachments.
 function tissueMesh(pieces,inverse){
  const xyz=[],faces=[],rgb=[],seen=new Map(),v=V3();
  for(const [g,colors] of pieces){
   const pos=g.attributes.position,ids=[],color=Array.isArray(colors)?null:new THREE.Color(colors);
   for(let i=0;i<pos.count;i++){
    v.fromBufferAttribute(pos,i);
    if(inverse)v.applyMatrix4(inverse);
    const x=Math.fround(v.x),y=Math.fround(v.y),z=Math.fround(v.z),key=x+','+y+','+z;
    if(!seen.has(key)){
     seen.set(key,xyz.length/3);
     xyz.push(x,y,z);
     if(color)rgb.push(color.r,color.g,color.b);
     else rgb.push(colors[i*3],colors[i*3+1],colors[i*3+2]);
    }
    ids.push(seen.get(key));
   }
   const index=g.index.array;
   for(let i=0;i<index.length;i+=3){
    const a=ids[index[i]],b=ids[index[i+1]],c=ids[index[i+2]];
    if(a!==b&&b!==c&&a!==c)faces.push(a,b,c);
   }
  }
  const combined=new THREE.BufferGeometry();
  combined.setAttribute('position',new THREE.Float32BufferAttribute(xyz,3));
  combined.setAttribute('color',new THREE.Float32BufferAttribute(rgb,3));
  combined.setIndex(faces);combined.computeVertexNormals();
  return combined;
 }
 const paws=new Map(),pawMaterial=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.8,side:THREE.DoubleSide});
 // Atlas guide points in mm. Only section proportions come from the other dog.
 const elbowFits={
  'anconeus':['ulna',2.48,3.65,[[74,272,165],[78,263,157],[82,254,149],[75,249,139]]],
  'triceps-brachii_accessory':['ulna',4.57,5.12,[[66,343,206],[61,329,195],[62,317,179],[66,298,165],[65,283,148],[66,271,135]]],
  'supinator':['radius',4.69,1.97,[[81,248,165],[84,236,168],[79,229,173],[73,220,174],[68,208,172]]],
  'pronator-teres':['radius',3.0,3.6,[[51,244,166],[50,228,174],[58,207,172],[56,200,170],[62,180,172]]]
 };
 function buildElbow(){
  const layer=layers.get('muscular');
  for(const [id,[target,w,d,line]] of Object.entries(elbowFits))for(const side of ['L','R']){
   const key='dog_muscular_'+id+'_candidate_'+side;
   if(layer.groups.has(key))continue;
   const points=line.map(([x,y,z])=>new THREE.Vector3(side==='L'?-x:x,y,-z).multiplyScalar(.001));
   const startSurface=worldSurface(boneMesh('humerus',side)),endSurface=worldSurface(boneMesh(target,side));
   for(const [i,surface] of [[0,startSurface],[points.length-1,endSurface]]){
    const p=closestSurface(surface,points[i]);
    if(p.distanceTo(points[i])>.012)throw Error('Unexpected elbow landmark '+key);
    points[i]=p;
   }
   const profile=(axis,r)=>[18,...skinProfiles[id][axis],20].map(v=>v*r/100000);
   const rings=127,sides=36;
   const g=cctSweep(points,profile(0,w),profile(1,d),{rings,sides,startSurface,endSurface});
   // Only the accessory head has a long free tendon in this set.
   const colors=[],belly=new THREE.Color(0xad3929),tendon=new THREE.Color(0xefdcb8);
   for(let i=0;i<rings;i++){
    const t=i/(rings-1);
    const extent=id==='triceps-brachii_accessory'?THREE.MathUtils.smoothstep(t,.40,.63):0;
    const shade=belly.clone().lerp(tendon,extent);
    for(let j=0;j<sides;j++)colors.push(shade.r,shade.g,shade.b);
   }
   g.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
   const mat=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.82,side:THREE.DoubleSide});
   const m=new THREE.Mesh(g,mat);
   m.name=key;m.visible=false;
   m.userData={key:'muscular|'+key,layer:'muscular',originalMaterial:mat,elbowFit:true};
   scene.add(m);layer.groups.set(key,[m]);
  }
 }
 function buildPaws(){
  buildElbow();
  for(const region of ['paw','hind'])buildFeet(region);
 }
 function buildFeet(region){
  const toggle=$(region+'Preview');
  if(toggle.disabled||[...paws.values()].some(p=>p.region===region))return;
  const meshes=new Map();
  for(const layer of ['skeletal','muscular'])for(const [key,[m]] of layers.get(layer).groups)meshes.set(key,m);
  try{
   const plan=region==='paw'?pawPlan:hindPlan;
   const paths=['L','R'].flatMap(side=>plan(meshes,side));
   // Preserve the raw surfaces for Fibers, source comparison and review.
   const additions=[];
   for(const {from,proximal} of paths){
    if(meshes.has(from)||!Object.hasOwn(forearmFits,stem(from)))continue;
    const m=new THREE.Mesh(proximal.geometry,new THREE.MeshStandardMaterial({color:0xa33326}));
    m.name=from;m.visible=false;
    m.userData={key:'muscular|'+from,layer:'muscular',originalMaterial:m.material,forearmFit:true};
    meshes.set(from,m);additions.push(m);
   }
   const owners=new Set(paths.map(p=>p.from));
   if(region==='hind')for(const side of ['L','R'])for(const head of ['medial','lateral']){
    owners.add('dog_muscular_gastrocnemius_'+head+'_'+side);
   }
   for(const key of owners){
    const m=meshes.get(key),branches=paths.filter(p=>p.from===key),first=branches[0];
    const cut=first?(first.proximal||first.stump):proximalBelly(key,worldSurface(m)).mesh;
    const inverse=m.matrixWorld.clone().invert();
    const band=junction(key,cut,branches,meshes),origins=originsFor(key,cut,meshes);
    const tail=key.startsWith(pelvicSdf)?meshes.get(plantarPart+key.slice(-1)):null;
    if(tail===undefined)throw Error('Missing plantar continuation');
    const slips=branches.map(p=>[p.geometry,0xf2dfb8]);
    const tissue=[[cut.geometry,band.rgb],...(tail?[]:slips)];
    const fleshy=/tibialis|profundus|fibularis|lateralis/.test(key);
    const roots=origins.map(r=>[r.geometry,fleshy||r.to.includes('_radius_')?0xb9654a:0xf2dfb8]);
    const unmounted=tissueMesh(tissue,inverse);
    const combined=tissueMesh([...tissue,...roots],inverse);
    const proximal=cut.geometry.clone().applyMatrix4(inverse);
    proximal.setAttribute('color',new THREE.Float32BufferAttribute(band.rgb,3));
    const heel=heelFit(key,cut,meshes);
    if(heel){
     const part=meshes.get(heel.part);
     part.userData.baseGeometry=part.geometry;
     part.userData.owner=key;
    }
    m.userData.baseGeometry??=m.geometry;
    if(tail)tail.userData.baseGeometry=tail.geometry;
    paws.set(key,{region,branches,origins,band,heel,unmounted,proximal,combined,tail:tail?tissueMesh(slips):null});
   }
   // Publish new muscle identities only after both sides have been fitted.
   for(const m of additions){
    scene.add(m);layers.get('muscular').groups.set(m.name,[m]);
   }
  }catch(e){
   for(const [key,paw] of paws)if(paw.region===region)paws.delete(key);
   toggle.checked=false;toggle.disabled=true;
   $(region+'Status').textContent='Preview unavailable. '+e.message;
  }
 }
 const pelvicSdf='dog_muscular_flexor-digitorum-superficialis-pelvic_';
 const plantarPart='dog_muscular_common-calcaneal-tendon_superficial-digital-flexor-plantar-continuation_candidate_';
 function pawEnabled(region,side){
  return $(region+'Preview').checked&&!(region==='hind'&&cctRecords.get(side)?.manual);
 }
 function displayPaws(){
  for(const [key,paw] of paws){
   const m=layers.get('muscular').groups.get(key)[0];
   const side=key.slice(-1);
   const preview=pawEnabled(paw.region,side)&&!sourceReviewActive()&&(rebuiltOnly()||!(profile(key)&&$('candidate').checked));
   const original=$('candidate').checked&&m.userData.candidate?m.userData.candidate.geometry:m.userData.baseGeometry;
   m.geometry=preview?paw.combined:original;
   if(paw.heel){
    const part=layers.get('muscular').groups.get(paw.heel.part)[0];
    if(part.userData.baseGeometry)part.geometry=preview?paw.heel.geometry:part.userData.baseGeometry;
   }
   if(paw.tail){
    const tail=layers.get('muscular').groups.get(plantarPart+side)[0];
    if(tail.userData.baseGeometry)tail.geometry=preview?paw.tail:tail.userData.baseGeometry;
   }
   if(preview&&m.material!==muscleHighlight)m.material=pawMaterial;
  }
 }
 $('pawPreview').onchange=()=>{fillMenu();update();};
 $('hindPreview').onchange=$('pawPreview').onchange;
 function cctPlan(rec){
  const {heel:h,lat,scale:L,r,anchors:a,tar,mt,digits}=rec,med=-lat;
  const gastroJoin=mix(mix(a.gm.p,a.gl.p,.5),h,.43);
  const gastroFoot=closestSurface(tar,offset(h,0,r*.10,-r*.25));
  // Separate display footprints around the selected tuber. These are estimated,
  // not evidence that the accessory contributions remain histologically separate.
  const bfFoot=closestSurface(tar,offset(h,lat*r*.75,-r*.12,-r*.58));
  const stFoot=closestSurface(tar,offset(h,med*r*.70,r*.04,-r*.62));
  const grFoot=closestSurface(tar,offset(h,med*r*1.30,-r*.22,-r*.65));
  const wrap=offset(h,med*r*2.8,L*.14,-r*1.7),preCap=offset(h,med*r*.8,L*.045,r*2.1);
  const cap=offset(h,0,0,r*2.1),postCap=offset(h,0,-r*2.4,r*2.0);
  const mtTop=extreme(mt,new THREE.Vector3(0,1,.35)),mtBottom=extreme(mt,new THREE.Vector3(0,-1,.35));
  const plantarTop=offset(mtTop,0,0,r*1.5),plantarBottom=offset(mtBottom,0,0,r*1.35);
  const digitalEnd=digits?offset(extreme(digits,new THREE.Vector3(0,-.15,1)),0,0,r*.7):plantarBottom;
  const entries=[];
  function add(name,pts,w,d,endSurface=null){entries.push({name,pts,w:w.map(x=>x*r),d:d.map(x=>x*r),endSurface});}
  function branch(id,name,join,sideShift){
   const start=a[id].p,guide=offset(mix(start,join,.57),sideShift*r,0,r*.5);
   add(name,[start,guide,join],[.72,.62,.60],[.30,.46,.42]);
  }
  branch('gm','gastrocnemius-medial-slip',gastroJoin,med*.6);
  branch('gl','gastrocnemius-lateral-slip',gastroJoin,lat*.6);
  add('gastrocnemius-common-trunk',[gastroJoin,offset(mix(gastroJoin,h,.55),0,0,r*.55),gastroFoot],[1.1,1,.86],[.80,.71,.42],tar);
  // User-approved representation: three individually identifiable tendons
  // continue to the calcaneal surface; no separately rendered conjoined trunk.
  const lateralGuide=offset(h,lat*r*2.0,L*.26,-r*.9),medialGuide=offset(h,med*r*2.1,L*.24,-r*.65);
  const grGuide=offset(medialGuide,med*r*.65,0,0);
  add('biceps-femoris-tendon',[a.bf.p,mix(a.bf.p,lateralGuide,.45),lateralGuide,offset(bfFoot,lat*r*1.15,L*.065,r*.50),bfFoot],[1.05,.82,.54,.4,.33],[1.25,.85,.55,.32,.16],tar);
  add('semitendinosus-tendon',[a.st.p,mix(a.st.p,medialGuide,.5),medialGuide,offset(stFoot,med*r*.45,L*.065,-r*.28),stFoot],[.66,.52,.42,.37,.32],[.18,.22,.24,.22,.16],tar);
  add('gracilis-tendon',[a.gr.p,offset(mix(a.gr.p,grGuide,.5),med*r*.45,0,0),grGuide,offset(grFoot,med*r*.45,L*.052,-r*.25),grFoot],[.58,.48,.38,.35,.29],[.16,.20,.22,.20,.15],tar);
  // SDF begins deep/cranial, passes medially, then broadens into the superficial calcaneal cap.
  add('superficial-digital-flexor-wrap',[a.sdf.p,offset(mix(a.sdf.p,wrap,.5),med*r*1.0,0,-r*1.2),wrap,preCap,cap,postCap],[.61,.66,.72,1.18,1.42,1.05],[.35,.38,.36,.26,.24,.30]);
  // This distal portion is a common plantar pathway, not four verified digital insertions.
  const tail=[postCap,plantarTop,plantarBottom];
  if(digitalEnd.distanceToSquared(plantarBottom)>r*r*.1)tail.push(digitalEnd);
  add('superficial-digital-flexor-plantar-continuation',tail,[1.05,.83,.70],[.30,.29,.25]);
  // Retinacular slips are separate from the gliding tendon and contact either side of the grouped tarsal surface.
  for(const sign of [-1,1]){
   const edge=offset(cap,sign*r*1.1,0,0),foot=closestSurface(tar,offset(h,sign*r*2.2,-r*.8,-r*.3));
   add(sign===med?'sdf-medial-retinaculum':'sdf-lateral-retinaculum',[edge,offset(mix(edge,foot,.52),sign*r*.55,r*.18,r*.15),foot],[.53,.45,.42],[.18,.14,.12],tar);
  }
  return entries;
 }
 function buildCct(rec){
  const layer=layers.get('muscular'),built=[];
  try{
   for(const part of cctPlan(rec)){
    const startSurface=part.name==='biceps-femoris-tendon'?worldSurface(layer.groups.get(rec.anchors.bf.source)[0]):null;
    const geo=cctSweep(part.pts,part.w,part.d,{startSurface,endSurface:part.endSurface});
    const key='dog_muscular_common-calcaneal-tendon_'+part.name+'_candidate_'+rec.side;
    const mesh=new THREE.Mesh(geo,cctMaterial);mesh.name=key;mesh.visible=false;mesh.userData={key:'muscular|'+key,layer:'muscular',originalMaterial:cctMaterial,experimentalCct:true};
    built.push({key,mesh});
   }
  }catch(e){for(const x of built)x.mesh.geometry.dispose();throw e;}
  for(const {key,mesh} of built){for(const old of layer.groups.get(key)||[]){scene.remove(old);old.geometry.dispose();}scene.add(mesh);layer.groups.set(key,[mesh]);}
  return built.length;
 }
 function clearCctMarkers(){invalidateAtlas();while(cctMarkers.children.length){const m=cctMarkers.children[0];cctMarkers.remove(m);m.geometry.dispose();}}
 function cctActive(){return cctRecords.get($('cctSide').value);}
 function showCctMarker(){clearCctMarkers();const rec=cctActive();if(!rec||!$('cctPick').checked||active!=='muscular')return;const m=new THREE.Mesh(new THREE.SphereGeometry(rec.r*.7,16,12),cctMarkMaterial);m.position.copy(rec.heel);cctMarkers.add(m);}
 function cctNote(extra=''){
  const meshes=[...(layers.get('muscular')?.groups||[])].filter(([k])=>isCctCandidate(k)).flatMap(([,v])=>v);
  const count=meshes.reduce((n,m)=>n+m.geometry.getAttribute('position').count,0);
  const manual=[...cctRecords.values()].filter(r=>r.manual).length;
  const sources=[...cctRecords.values()].flatMap(r=>Object.values(r.anchors));
  $('cctNote').textContent=meshes.length+' candidate meshes · '+count.toLocaleString()+' vertices · '+manual+'/2 manually placed calcaneal landmarks · '+sources.filter(a=>a.usedFibre).length+'/'+sources.length+' source anchors with fibre-mask guidance. '+extra+' Original embedded tendon geometry is preserved; overlays may overlap. No collision or attachment-site validation.';
 }
 function makeCct(focus=true){
  if(!layers.has('muscular')){cctNote('Original muscles unavailable.');return;}
  const errors=[];
  for(const side of ['L','R']){if(cctRecords.has(side))continue;try{const r=cctSeed(side);buildCct(r);cctRecords.set(side,r);}catch(e){errors.push(side+': '+e.message);}}
  if(focus){$('muscleGroup').value='calcaneal';selected='';$('isolate').checked=false;}fillMenu();update();cctNote(errors.join('; '));if(focus)focusCct();
 }
 function focusCct(){
  const rec=cctActive();if(!rec)return;
  const box=rec.tar.box.clone().union(rec.tibia.box).union(rec.mt.box);
  for(const a of Object.values(rec.anchors))box.expandByPoint(a.p);
  const center=box.getCenter(V3()),radius=box.getSize(V3()).length()/2;
  controls.target.copy(center);camera.position.copy(center).add(new THREE.Vector3(rec.lat*radius*3,0,radius*.40));camera.near=Math.max(radius/1000,.00001);camera.far=Math.max(camera.far,radius*20);camera.updateProjectionMatrix();controls.update();showCctMarker();
 }
 function cctPick(ray){
  if(active!=='muscular'||!$('cctPick').checked)return false;
  const rec=cctActive();if(!rec)return true;
  const hit=ray.intersectObject(rec.tar.mesh,false)[0];if(!hit){cctNote('Click the actual calcaneal tuber on the tarsal mesh.');return true;}
  const old=rec.heel,manual=rec.manual;rec.heel=hit.point.clone();rec.manual=true;
  try{buildCct(rec);fillMenu();update();showCctMarker();cctNote('Calcaneal landmark updated.');}catch(e){rec.heel=old;rec.manual=manual;cctNote(e.message);}
  return true;
 }
 $('cctBuild').onclick=()=>makeCct(true);
 $('cctFocus').onclick=focusCct;
 $('cctSide').onchange=focusCct;
 $('cctPick').onchange=()=>{if($('cctPick').checked){$('shoulderPick').checked=false;clearMarkers();$('context').checked=true;update();focusCct();}else clearCctMarkers();};


 // Diagnostic mode: inspect untouched upstream geometry, never relabel a
 // muscle from appearance alone. This mode does not change normal display identities.
 function sourceReviewAccept(key,side,part){
  const k=slug(key);
  if(!k.endsWith('_'+side))return false;
  const ids=part==='all'?['gm','gl','sdf']:[part];
  return ids.some(id=>cctSources[id]?.test(k));
 }
 function sourceReviewActive(){return active==='muscular'&&$('sourceReview').checked;}
 function sourceReviewMatch(key){return sourceReviewAccept(key,$('sourceSide').value,$('sourcePart').value);}
 function sourceReviewStats(){
  const layer=layers.get('muscular'),side=$('sourceSide').value,rows=[];
  for(const [key,meshes] of layer?.groups||[]){
   if(!sourceReviewAccept(key,side,'all'))continue;
   const box=new THREE.Box3(),sum=V3();let count=0;
   for(const mesh of meshes){mesh.updateWorldMatrix(true,false);const p=(mesh.userData.baseGeometry||mesh.geometry).getAttribute('position');
    for(let i=0;i<p.count;i++){const v=V3().fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld);box.expandByPoint(v);sum.add(v);count++;}
   }
   rows.push({key,vertices:count,min:box.min.toArray(),max:box.max.toArray(),centroid:count?sum.multiplyScalar(1/count).toArray():null});
  }
  return {side,rows,missing:['gm','gl','sdf'].filter(id=>!rows.some(x=>cctSources[id].test(slug(x.key))))};
 }
 function sourceReviewReport(){
  const report=sourceReviewStats();
  $('sourceReviewNote').textContent=report.rows.map(x=>x.key+' — '+x.vertices+' vertices').join(' · ')+(report.missing.length?' · Missing original source entries: '+report.missing.join(', '):' · All three source names present. Names alone do not establish anatomical identity.');
  return report;
 }
 function sourceReviewChange(){
  if(!sourceReviewActive()){fillMenu();update();return;}
  $('candidate').checked=false;applyCandidate();$('shoulderPick').checked=false;$('cctPick').checked=false;clearMarkers();clearCctMarkers();clearSpecimen();
  selected='';$('isolate').checked=false;$('context').checked=true;fillMenu();update();sourceReviewReport();
  const box=new THREE.Box3();for(const meshes of targetGroups().values())for(const m of meshes)box.expandByObject(m);
  if(box.isEmpty())return;
  const side=$('sourceSide').value,tar=boneMesh('tarsus',side),fem=boneMesh('femur',side);
  if(tar)box.expandByObject(tar);
  const center=box.getCenter(V3()),radius=Math.max(box.getSize(V3()).length()/2,.005);
  const opposite=boneMesh('tarsus',side==='L'?'R':'L');
  const lat=tar&&opposite?Math.sign(worldSurface(tar).box.getCenter(V3()).x-worldSurface(opposite).box.getCenter(V3()).x):(side==='L'?-1:1);
  const v=THREE.MathUtils.degToRad(camera.fov),h=2*Math.atan(Math.tan(v/2)*camera.aspect),d=radius/Math.sin(Math.min(v,h)/2)*1.15;
  direction=new THREE.Vector3(lat||1,0,0);controls.target.copy(center);camera.position.copy(center).addScaledVector(direction,d);
  camera.near=Math.max(radius/1000,.00001);camera.far=d+10*radius;camera.updateProjectionMatrix();controls.update();
 }
 $('sourceReview').onchange=sourceReviewChange;
 $('sourceSide').onchange=sourceReviewChange;
 $('sourcePart').onchange=sourceReviewChange;
 $('sourceExport').onclick=()=>{
  if(active!=='muscular'||!layers.has('muscular'))return;
  const report=sourceReviewReport(),blob=new Blob([JSON.stringify(report,null,2)],{type:'application/json'});
  const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='canine-crus-source-audit-'+report.side+'.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);
 };

 // Source-inventory checks are not geometric or clinical validation.
 function renderAudit(){
  const bone=[...(layers.get('skeletal')?.groups.keys()||[])],muscle=[...(layers.get('muscular')?.groups.keys()||[])];
  const has=(keys,re)=>keys.some(k=>re.test(k));
  const bilateral=(keys,stem)=>['L','R'].every(side=>keys.includes(stem+'_'+side));
  const b='dog_skeletal_',m='dog_muscular_';
  const rows=[
   ['Skeletal mesh entries',bone.length+' loaded'],
   ['Cervical vertebrae',7===bone.filter(k=>/atlas$|axis$|vertebra-c7$|vertebrae-cervical_c[3-6]$/.test(k)).length?'7/7 entries':'Check inventory'],
   ['Thoracic vertebrae',bone.filter(k=>/vertebrae-thoracic_t[0-9]+$/.test(k)).length+'/13 entries'],
   ['Lumbar vertebrae',bone.filter(k=>/vertebra-l1$|vertebrae-lumbar_l[2-7]$/.test(k)).length+'/7 entries'],
   ['Ribs',bone.filter(k=>/ribs_[0-9]+_[LR]$/.test(k)).length+'/26 entries; cartilage may be merged'],
   ['Major limb bones',['scapula','humerus','radius','ulna','os-coxae','femur','patella','tibia','fibula'].filter(k=>bilateral(bone,b+k)).length+'/9 bilateral groups'],
   ['Carpus / tarsus / digits',has(bone,/dog_skeletal_(carpus|tarsus)_[LR]$/)?'Grouped geometry; individual bones not verified':'Review source'],
   ['Muscular mesh entries',muscle.length?muscle.length+' loaded':'Open Muscles to inspect'],
   ...(!muscle.length?[]:[
    ['Obturators', ['internus','externus'].filter(k=>bilateral(muscle,m+'obturator-'+k)).length+'/2 bilateral groups; retain original CT-derived shape'],
    ['Quadriceps heads',['rectus-femoris','vastus-lateralis','vastus-medialis','vastus-intermedius'].filter(k=>bilateral(muscle,m+'quadriceps-femoris_'+k)).length+'/4 bilateral heads'],
    ['Gastrocnemius heads',['medial','lateral'].filter(k=>bilateral(muscle,m+'gastrocnemius_'+k)).length+'/2 bilateral heads'],
    ['Triceps heads',['long','lateral','medial','accessory'].filter(k=>bilateral(muscle,m+'triceps-brachii_'+k)).length+'/4 bilateral heads'],
    ['Missing forelimb muscles (source only)',['subscapularis','teres-major','teres-minor','coracobrachialis','anconeus','flexor-carpi-radialis','pronator-teres','supinator','triceps-brachii_accessory'].filter(k=>!bilateral(muscle,m+k)).join(', ')||'None in this checklist'],
    ['Distal tendon coverage','Source hindlimb CT ends near tarsus; full digital insertions not represented'],
    ['Common calcaneal tendon','Composite pathway not verified; width preview is not a reconstruction']
   ])
  ];
  const el=$('auditRows');el.replaceChildren();for(const [name,value] of rows){const tr=document.createElement('tr');for(const str of [name,value]){const td=document.createElement('td');td.textContent=str;td.style.padding='5px 9px';tr.append(td);}el.append(tr);}
 }
 function availableCategory(id){return id==='bones'||[...(layers.get('skeletal')?.groups.keys()||[])].some(isSesamoid);}

 // Display identity is distinct from the internal geometry identity.
 // Group both gastrocnemius heads and their shared trunk exactly once per side.
 // Other existing anatomical mesh identities are left unchanged.
 function muscleDisplayKey(key){
  const k=slug(key),side=k.match(/_([LR])$/)?.[1];
  if(!side)return key;
  const stem=k.slice(0,-2);
  let name='';
  if(/^common-calcaneal-tendon_/.test(stem)){
   const part=stem.replace(/^common-calcaneal-tendon_/,'').replace(/_candidate$/,'');
   if(/^gastrocnemius-/.test(part))name='gastrocnemius';
   else if(/^biceps-femoris-/.test(part))name='biceps-femoris';
   else if(/^semitendinosus-/.test(part))name='semitendinosus';
   else if(/^gracilis-/.test(part))name='gracilis';
   else if(/^superficial-digital-flexor-|^sdf-/.test(part))name='flexor-digitorum-superficialis-pelvic';
  }else{
   if(/^gastrocnemius(?:_|$)/.test(stem))name='gastrocnemius';
   else if(/^biceps-femoris(?:_|$)/.test(stem))name='biceps-femoris';
   else if(/^semitendinosus(?:_|$)/.test(stem))name='semitendinosus';
   else if(/^gracilis(?:_|$)/.test(stem))name='gracilis';
   else if(/^flexor-digitorum-superficialis-pelvic(?:_|$)/.test(stem))name='flexor-digitorum-superficialis-pelvic';
  }
  return name?'dog_muscular_'+name+'_'+side:key;
 }
 function displayIdentity(id,key){return id+'|'+(id==='muscular'?muscleDisplayKey(key):key);}
 // Close-ups keep the belly and its separate tendon paths visible together.
 const junctionViews=new Map();
 function junctionBone(key,side){
  return key.endsWith('_'+side)&&/femur|patella|fabell|tibia|fibula|tarsus|pelvis|coxal|hip-bone/.test(key);
 }
 function addJunctionViews(){
  const group=document.createElement('optgroup');
  group.label='Estimated hindlimb junctions';
  for(const side of ['L','R'])for(const [name,pattern,x,y,z,dx,dz,d] of [
   ['Biceps femoris',/biceps-femoris/,75,269,238,1,.34,.29],
   ['Gracilis and semitendinosus',/gracilis|semitendinosus/,47,247,255,-1,.42,.26],
   ['Semimembranosus',/semimembranosus/,53,273,235,-1,-.25,.23],
   ['Quadriceps',/quadriceps/,65,298,191,.65,-1,.255],
   ['Cranial sartorius',/sartorius_cranial/,56,289,192,-1,-.42,.22],
   ['Pectineus',/pectineus/,43,363,217,-1,-.65,.235],
   ['Gastrocnemius',/gastrocnemius/,70,186,304,1,.68,.31],
   ['Superficial digital flexor',/flexor-digitorum-superficialis-pelvic|superficial-digital-flexor-|sdf-/,70,165,314,-1,.68,.32]
  ]){
   const sign=side==='L'?-1:1,key='junction-'+junctionViews.size;
   group.append(new Option(name+' ('+side+')',key));
   junctionViews.set(key,{side,pattern,center:V3().set(sign*x,y,z).multiplyScalar(.001),
    dir:V3().set(sign*dx,.08,dz).normalize(),distance:d});
  }
  $('muscleGroup').append(group);
 }
 function muscleMatchesFilter(key){
  const filter=$('muscleGroup').value,k=slug(muscleDisplayKey(key));
  const view=junctionViews.get(filter);
  if(view)return key.endsWith('_'+view.side)&&view.pattern.test(key);
  if(rebuilt.has(key)){
   if(priority.thigh.test(k))return ['all','hindlimb','thigh'].includes(filter);
   const group=/^(iliacus|psoas|common-iliopsoas|quadratus|superficial-gluteal|piriformis)/.test(k)?
    'hip':/^(flexors|triceps|biceps-brachii|brachialis)/.test(k)?'arm':'shoulder';
   return filter==='all'||filter===group||filter===(group==='hip'?'hindlimb':'forelimb');
  }
  if(filter==='calcaneal')return /^(gastrocnemius|biceps-femoris|semitendinosus|gracilis|flexor-digitorum-superficialis-pelvic)_[LR]$/.test(k);
  return filter==='all'||(filter==='hindlimb'?['hip','thigh','crus'].some(g=>priority[g].test(k)):filter==='forelimb'?['shoulder','arm','forearm'].some(g=>priority[g].test(k)):!!priority[filter]?.test(k));
 }
 function muscleVisible(full,selectedKey,isolated,hidden){
  return !hidden.has(full)&&(!isolated||!selectedKey||full===selectedKey);
 }
 function refreshMuscleManager(){
  const list=$('muscleList'),hiddenList=$('hiddenMuscleList'),layer=layers.get('muscular');
  const keys=[...(layer?.groups.keys()||[]),...rebuilt.keys()].filter(inMuscleView);
  const allEntries=new Set(keys.map(k=>displayIdentity('muscular',k)));
  const entries=[...new Set(keys.filter(muscleMatchesFilter).map(k=>displayIdentity('muscular',k)))].sort((a,b)=>displayLabel(a).localeCompare(displayLabel(b)));
  const hidden=[...hiddenMuscles].filter(k=>allEntries.has(k)).sort((a,b)=>displayLabel(a).localeCompare(displayLabel(b)));
  const previous=hiddenList.value;
  list.replaceChildren(new Option('Select a muscle',''));
  for(const key of entries)if(!hiddenMuscles.has(key))list.add(new Option(displayLabel(key),key));
  list.value=entries.includes(selected)&&!hiddenMuscles.has(selected)?selected:'';
  hiddenList.replaceChildren(new Option('Select a hidden muscle',''));
  for(const key of hidden)hiddenList.add(new Option(displayLabel(key),key));
  hiddenList.value=hidden.includes(previous)?previous:'';
  const ready=active==='muscular'&&!busy&&!specimen&&!sourceReviewActive(),has=ready&&!!list.value;
  list.disabled=!ready;hiddenList.disabled=!ready||!hidden.length;
  for(const id of ['soloMuscleBtn','removeMuscleBtn','focusMuscleBtn'])$(id).disabled=!has;
  $('restoreOneBtn').disabled=!ready||!hiddenList.value;
  $('showAllMusclesBtn').disabled=!ready;
  $('clearSoloMuscleBtn').disabled=!ready||!$('isolate').checked;
  $('undoHideBtn').disabled=!ready||!hideHistory.some(k=>hiddenMuscles.has(k));
  $('muscleManagerNote').textContent=entries.filter(k=>muscleVisible(k,selected,$('isolate').checked,hiddenMuscles)).length+' shown in region · '+hidden.length+' hidden across all regions'+($('isolate').checked&&selected?' · Isolated: '+displayLabel(selected):'');
 }
 function selectMuscle(key){if(active!=='muscular'||!targetGroups().has(key))return false;clearSpecimen();selected=key;update();return true;}
 function hideSelectedMuscle(){
  if(sourceReviewActive()||active!=='muscular'||!selected||!targetGroups().has(selected)||specimen)return;
  hiddenMuscles.add(selected);hideHistory.push(selected);selected='';$('isolate').checked=false;fillMenu();update();
 }
 function restoreMuscle(key){
  if(!hiddenMuscles.delete(key))return;hideHistory=hideHistory.filter(x=>x!==key);$('isolate').checked=false;fillMenu();update();
 }
 function restoreAllMuscles(){
  hiddenMuscles.clear();hideHistory=[];selected='';$('isolate').checked=false;fillMenu();update();
 }
 // Keep whole-body estimates out of the source atlas and its audits.
 const rebuilt=new Map();
 function rebuiltOnly(){return active==='muscular'&&$('rebuiltOnly').checked&&!sourceReviewActive();}
 // Estimated proximal reach and half-width (mm) of each distal fan.
 // Heel and stifle contributions can share a belly but follow different lines.
 const hindFans={
  'biceps-femoris':[54,23,34,11],gracilis:[36,15,27,9],
  semitendinosus:[32,9,25,7],semimembranosus:[26,10],
  sartorius_cranial:[23,7],pectineus:[13,4],
  'quadriceps-femoris_rectus-femoris':[42,13],
  'quadriceps-femoris_vastus-lateralis':[39,17],
  'quadriceps-femoris_vastus-medialis':[34,14],
  'quadriceps-femoris_vastus-intermedius':[29,11]
 };
 function hindJunction(g,profile,routes,centerAt){
  // Refine the fitted copy only. Weld each shared edge once so the new
  // transition has enough samples without cracking adjacent faces.
  const p=g.attributes.position,idx=g.index.array,points=[],faces=[],edges=new Map();
  for(let i=0;i<p.count;i++)points.push(V3().fromBufferAttribute(p,i));
  function middle(a,b){
   const key=Math.min(a,b)*p.count+Math.max(a,b);
   if(!edges.has(key))edges.set(key,points.push(mix(points[a],points[b],.5))-1);
   return edges.get(key);
  }
  for(let i=0;i<idx.length;i+=3){
   const a=idx[i],b=idx[i+1],c=idx[i+2],u=middle(a,b),v=middle(b,c),w=middle(c,a);
   faces.push(a,u,w,u,b,v,w,v,c,u,v,w);
  }
  const fans=routes.map(({origin,heel})=>{
   const [length,width]=heel?profile.slice(2):profile;
   const lead=centerAt(origin.y+length*.001).sub(origin);
   lead.y=length*.001;
   // A superficial sheet tracks the belly instead of diving into its center.
   lead.x*=.35;lead.z*=.65;
   return {origin,axis:lead.normalize(),length,width};
  });
  const smooth=THREE.MathUtils.smoothstep,red=new THREE.Color(0xaa3427),pearl=new THREE.Color(0xefdcb8);
  const rgb=[],delta=V3();
  for(const v of points){
   let blend=0,gap=Infinity;
   for(const {origin,axis,length,width} of fans){
    delta.subVectors(v,origin).multiplyScalar(1000);
    gap=Math.min(gap,delta.length());
    const along=delta.dot(axis),across=delta.addScaledVector(axis,-along).length();
    const spread=8+(width-8)*smooth(along,0,length*.5);
    const edge=Math.hypot(along/(along<0?12:length),across/spread);
    blend=Math.max(blend,1-smooth(edge,.48,1.16));
   }
   // Flatten the insertion into the contractile surface, preserving the
   // tendon seats and leaving the proximal origin unmodified.
   const inward=centerAt(v.y).sub(v).setY(0).normalize();
   v.addScaledVector(inward,.0007*blend*smooth(gap,12,22));
   rgb.push(...red.clone().lerp(pearl,blend).toArray());
  }
  const out=new THREE.BufferGeometry().setFromPoints(points);
  out.setIndex(faces);
  return tissueMesh([[out,rgb]]);
 }
 // Adapt the registered atlas belly to relative MusculoskeletalDog sections.
 // Retain the source origin and freeze the distal tissue around each route.
 function fitLimbBelly(mesh,profile,routes){
  const {pts,box}=worldSurface(mesh),span=box.max.y-box.min.y;
  const longHead=stem(mesh.name)==='triceps-brachii_long';
  const level=v=>(box.max.y-v.y)/span;
  const bins=Array.from({length:19},(_,i)=>{
   const ring=pts.filter(v=>Math.abs(level(v)-(i+1)/20)<.065);
   if(!ring.length)throw Error('Empty section in '+mesh.name);
   const center=new THREE.Box3().setFromPoints(ring).getCenter(V3());
   const radius=Math.sqrt(ring.reduce((sum,v)=>sum+(v.x-center.x)**2+(v.z-center.z)**2,0)/ring.length);
   return {center,radius};
  });
  const peak=Math.max(...bins.map(b=>b.radius));
  const scales=bins.map(({radius},i)=>{
   const expected=peak*Math.sqrt(profile[0][i]*profile[1][i])/100;
   return THREE.MathUtils.clamp((expected/radius-1)*.35,-.09,.09);
  });
  const xyz=[],rgb=[],red=new THREE.Color(0xaa3427),ivory=new THREE.Color(0xeed6b2);
  const smooth=THREE.MathUtils.smoothstep;
  for(const v of pts){
   const u=level(v),t=THREE.MathUtils.clamp((u-.05)/.9,0,1);
   const j=Math.min(17,Math.floor(18*t)),c=bins[j].center.clone().lerp(bins[j+1].center,18*t-j);
   const gap=Math.min(...routes.map(r=>r.origin.distanceTo(v)));
   const weight=smooth(u,.14,.32)*smooth(1-u,.2,.38)*smooth(gap,.018,.035);
   const shift=v.clone().sub(c).setY(0).multiplyScalar(weight*sampleProfile(scales,t)).clampLength(0,.0015);
   // The atlas long head passes through ribs 2 and 3. Compress only
   // the medial edge near the scapula, retaining the lateral contour.
   v.add(shift);
   if(longHead){
    const medial=Math.max(0,.068-Math.abs(v.x));
    v.x+=Math.sign(v.x)*.43*medial*(1-smooth(u,.2,.46));
   }
   xyz.push(...v.toArray());
   rgb.push(...red.clone().lerp(ivory,1-smooth(gap,.002,.017)).toArray());
  }
  const g=new THREE.BufferGeometry();
  g.setAttribute('position',new THREE.Float32BufferAttribute(xyz,3));
  g.setIndex(mesh.geometry.index);
  const belly=tissueMesh([[g,rgb]]),fan=hindFans[stem(mesh.name)];
  if(!fan)return belly;
  const fitted=hindJunction(belly,fan,routes,y=>{
   const t=THREE.MathUtils.clamp((box.max.y-y)/span*20-1,0,18),i=Math.min(17,Math.floor(t));
   return mix(bins[i].center,bins[i+1].center,t-i);
  });
  belly.dispose();
  return fitted;
 }
 // Distal guide points in mm on the pinned skeleton, mirrored by side.
 // Width and thickness are half dimensions. Preserve the three heel routes.
 const thighFits={
  'biceps-femoris':{heel:'bf',ends:[['patella',72,272,192,2,.55]]},
  semitendinosus:{heel:'st',ends:[['tibia',54,222,223,2.2,.82]]},
  gracilis:{heel:'gr',ends:[['tibia',54,234,224,3.2,.55]]},
  semimembranosus:{ends:[['femur',53,271,229,1.3,.55],['tibia',56,253,232,1.5,.55]]},
  sartorius_cranial:{ends:[['patella',61,280,193,1.5,.55]]},
  sartorius_caudal:{ends:[]},
  pectineus:{ends:[['femur',49,310,212,1.2,.65]]},
  adductor:{ends:[]}
 };
 function thighParts(meshes,side){
  const parts=[],sign=side==='L'?-1:1;
  for(const [name,{heel,ends}] of Object.entries(thighFits)){
   const m=meshes.get('dog_muscular_'+name+'_'+side);
   // Ignore the optional volume preview, even if active on first load.
   const source=new THREE.Mesh(m.userData.baseGeometry||m.geometry,pawMaterial);
   source.name=m.name;source.matrixAutoUpdate=false;source.matrix.copy(m.matrixWorld);
   const surface=worldSurface(source);
   const routes=heel?[{origin:cctRecords.get(side).anchors[heel].p,heel}]:[];
   for(const [bone,x,y,z,w,h] of ends){
    const target=worldSurface(meshes.get('dog_skeletal_'+bone+'_'+side));
    const end=closestSurface(target,V3().set(sign*x,y,z).multiplyScalar(.001));
    // The lateral fascial contribution wraps around the femoral condyle.
    const lateral=name==='biceps-femoris';
    const origin=closestSurface(surface,lateral?V3().set(sign*.094,.278,.212):end);
    const path=lateral?[origin,V3().set(sign*.089,.279,.197),end]:[origin,end];
    const depth=lateral||name==='semimembranosus'&&bone==='tibia' ? .45 : h*.8;
    // Broad lateral stifle and semitendinosus roots narrow into the shaft.
    const widths=lateral?[1.6,.76,.65,1]:name==='semitendinosus'?[1.6,.92,.85,1]:[1,.85,1];
    const geometry=cctSweep(path,widths.map(a=>a*w*.001),(lateral?[5,3.8,1.65,.55,.45,.55]:[h,depth,h]).map(a=>a*.001),
     {rings:24,sides:16,startSurface:surface,endSurface:target});
    routes.push({origin});
    parts.push({name:name+'-'+bone+'-attachment',side,geometry});
   }
   parts.push({name:name+'-belly',side,geometry:fitLimbBelly(source,skinProfiles[name],routes)});
  }
  return parts;
 }
 function buildWholeDog(){
  if(rebuilt.size)return;
  const meshes=new Map();
  for(const layer of layers.values())for(const [key,[m]] of layer.groups)meshes.set(key,m);
  const parts=girdleModel(meshes);
  for(const side of ['L','R'])parts.push(...thighParts(meshes,side));
  for(const side of ['L','R'])for(const region of ['flexors','triceps','quadriceps']){
   const routes=attachmentPlan(meshes,region,side);
   for(const key of new Set(routes.map(r=>r.from).filter(k=>k&&k.startsWith('dog_muscular_')))){
    const name=stem(key),branches=routes.filter(r=>r.from===key);
    parts.push({name:name+'-belly',side,geometry:fitLimbBelly(meshes.get(key),skinProfiles[name],branches)});
   }
   for(const r of routes){
    if(r.name!=='patellar-ligament')parts.push({geometry:r.geometry,side,name:r.name.startsWith(region)?r.name:region+' '+r.name});
    else r.geometry.dispose();
   }
  }
  for(const r of parts){
   const key='dog_muscular_'+r.name.toLowerCase().replace(/ · | /g,'-')+'_rebuilt_'+r.side;
   const material=r.geometry.attributes.color?pawMaterial:cctMaterial;
   const m=new THREE.Mesh(r.geometry,material);
   m.name=key;m.visible=false;
   m.userData={layer:'muscular',key:'muscular|'+key,originalMaterial:material};
   rebuilt.set(key,[m]);scene.add(m);
   r.belly?.dispose();r.connective?.dispose();
  }
 }
 function* displayLayers(){
  yield* layers;
  yield ['muscular',{groups:rebuilt}];
 }
 function inMuscleView(key){
  if(!rebuiltOnly())return !rebuilt.has(key);
  if(rebuilt.has(key))return true;
  const data=layers.get('muscular').groups.get(key)[0].userData;
  if(data.experimentalShoulder||data.experimentalCct||data.elbowFit)return true;
  const paw=paws.get(key);
  return !!paw&&pawEnabled(paw.region,key.slice(-1));
 }
 $('rebuiltOnly').onchange=()=>{
  if($('rebuiltOnly').checked){
   $('sourceReview').checked=false;
   try{buildWholeDog();addJunctionViews();}catch(e){$('rebuiltOnly').checked=false;status.textContent=e.message;return;}
  }else if(junctionViews.size){
   if(junctionViews.has($('muscleGroup').value))$('muscleGroup').value='all';
   $('muscleGroup').querySelector('optgroup').remove();
   junctionViews.clear();
  }
  selected='';$('isolate').checked=false;clearSpecimen();fillMenu();update();frame();
 };
 function targetGroups(){const result=new Map();for(const [id,layer] of displayLayers()){for(const [key,meshes] of layer.groups){if(id==='muscular'&&!inMuscleView(key))continue;const category=id==='skeletal'?(isSesamoid(key)?'sesamoids':'bones'):id;
  if(meshes[0].userData.forearmFit&&!$('pawPreview').checked)continue;
  const full=displayIdentity(id,key),target=active==='muscular'?id==='muscular'&&(sourceReviewActive()?sourceReviewMatch(key):!hiddenMuscles.has(full)&&muscleMatchesFilter(key)):tabs[active].includes(category)&&enabled.has(category);if(target){if(!result.has(full))result.set(full,[]);result.get(full).push(...meshes);}}}return result;}
 function displayLabel(key){const k=key.substring(key.indexOf('|')+1);return /^dog_muscular_flexor-digitorum-superficialis-pelvic_[LR]$/.test(k)?'Superficial digital flexor ('+(k.endsWith('_L')?'left':'right')+')':label(k);}
 function update(){invalidateAtlas();const junction=active==='muscular'&&junctionViews.get($('muscleGroup').value),candidates=targetGroups(),iso=$('isolate').checked,context=$('context').checked;if(selected&&!candidates.has(selected)){selected='';$('isolate').checked=false;}for(const [id,layer] of displayLayers()){for(const [key,meshes] of layer.groups){const full=displayIdentity(id,key),target=candidates.has(full)&&(id!=='muscular'||inMuscleView(key))&&(!sourceReviewActive()||id!=='muscular'||sourceReviewMatch(key));const boneContext=id==='skeletal'&&active!=='skeletal'&&context&&(!junction||junctionBone(key,junction.side));for(const m of meshes){m.visible=!specimen&&((target&&(id==='muscular'?(sourceReviewActive()||muscleVisible(full,selected,iso,hiddenMuscles)):(!iso||!selected||full===selected)))||boneContext);m.material=target&&full===selected?muscleHighlight:(id==='muscular'?m.userData.originalMaterial:mats[id]);}}}
 displayPaws();
 menu.value=selected;$('selected').textContent=specimen?'Original STL specimen — unregistered':selected?displayLabel(selected):names[active];$('hideMuscle').disabled=active!=='muscular'||!selected||!!specimen||busy;refreshMuscleManager();}
 function fillMenu(){const candidates=targetGroups();if(selected&&!candidates.has(selected)){selected='';$('isolate').checked=false;}menu.replaceChildren(new Option('All visible structures',''));for(const id of [...candidates.keys()].sort((a,b)=>displayLabel(a).localeCompare(displayLabel(b))))menu.add(new Option(displayLabel(id),id));menu.disabled=candidates.size===0;menu.value=selected;}
 function drawCategories(){const panel=$('categories');panel.replaceChildren();for(const id of tabs[active]){const row=document.createElement('label'),input=document.createElement('input'),avail=availableCategory(id);input.type='checkbox';input.checked=avail&&enabled.has(id);input.disabled=!avail||busy;row.append(input,document.createTextNode(' '+categories[id]+(avail?'':' (not available yet)')));if(!avail)row.className='muted';input.onchange=()=>{if(input.checked)enabled.add(id);else enabled.delete(id);fillMenu();update();frame();};panel.append(row);}panel.hidden=active==='muscular';}
 function frame(dir=direction){direction=dir.clone().normalize();const box=new THREE.Box3();for(const [,{groups}] of displayLayers())for(const meshes of groups.values())for(const m of meshes)if(m.visible&&(!($('isolate').checked&&selected)||displayIdentity(m.userData.layer,m.userData.key.slice(m.userData.key.indexOf('|')+1))===selected))box.expandByObject(m);if(specimen)box.expandByObject(specimen);if(box.isEmpty())return;
  const center=box.getCenter(new THREE.Vector3()),r=Math.max(box.getSize(new THREE.Vector3()).length()/2,.005),v=THREE.MathUtils.degToRad(camera.fov),h=2*Math.atan(Math.tan(v/2)*camera.aspect),d=r/Math.sin(Math.min(v,h)/2)*1.10;
  controls.target.copy(center);camera.position.copy(center).addScaledVector(direction,d);camera.near=Math.max(r/1000,.00001);camera.far=d+10*r;camera.updateProjectionMatrix();controls.update();}
 async function switchTab(id){$('sourceReview').checked=false;clearCctMarkers();$('cctPick').checked=false;clearMarkers();clearSpecimen();$('muscleTools').hidden=id!=='muscular';$('muscleTools').style.display=id==='muscular'?'block':'none';const ticket=++request;active=id;selected='';busy=true;$('isolate').checked=false;$('context').checked=id!=='skeletal';$('context').disabled=id==='skeletal';for(const b of document.querySelectorAll('[data-layer]')){const current=b.dataset.layer===id;b.classList.toggle('active',current);b.setAttribute('aria-pressed',String(current));}
  drawCategories();fillMenu();update();status.textContent='Loading '+names[id]+'…';
  let failure;
  if(id==='muscular'&&window.vetAvailable.muscular){
   try{await load(id);}catch(e){failure=e;}
  }
  if(ticket!==request)return;busy=false;if(id==='muscular'){applyCandidate();makeShoulders();makeCct(false);buildPaws();}drawCategories();fillMenu();update();frame();renderAudit();const count=targetGroups().size;
  if(failure)status.textContent='Could not load muscles. '+failure.message;
  else if(id==='muscular'){const a=layers.get('muscular')?.audit;status.textContent=count&&a?count+' muscle entries · '+a.before.toLocaleString()+' original vertices · shoulder candidates and experimental edits available.':'Muscle model unavailable; skeleton shown for reference.';}
  else if(id==='skeletal')status.textContent=count+' skeletal surfaces · Awaiting review. Some ribs include costal cartilage in the source mesh.';

 }
 menu.onchange=()=>{clearSpecimen();selected=menu.value;if(!selected)$('isolate').checked=false;update();};
 $('isolate').onchange=()=>{if(!selected)$('isolate').checked=false;update();};$('context').onchange=()=>{update();};
 $('reset').onclick=()=>{clearSpecimen();selected='';$('isolate').checked=false;update();frame(new THREE.Vector3(...directions.left));};
 for(const b of document.querySelectorAll('[data-dir]'))b.onclick=()=>frame(new THREE.Vector3(...directions[b.dataset.dir]));
 for(const b of document.querySelectorAll('[data-layer]'))b.onclick=()=>switchTab(b.dataset.layer);
 $('muscleGroup').onchange=()=>{
  const view=junctionViews.get($('muscleGroup').value);
  if(view){$('sourceReview').checked=false;$('context').checked=true;}
  clearSpecimen();selected='';$('isolate').checked=false;fillMenu();update();
  if(!view)return frame();
  controls.target.copy(view.center);
  camera.position.copy(view.center).addScaledVector(view.dir,view.distance/Math.min(1,camera.aspect));
  camera.near=.0001;camera.far=Math.max(10,camera.far);camera.updateProjectionMatrix();controls.update();
 };
 $('candidate').onchange=()=>{if(sourceReviewActive())$('candidate').checked=false;clearSpecimen();applyCandidate();update();frame();};
 $('hideMuscle').onclick=hideSelectedMuscle;
 $('restoreMuscles').onclick=restoreAllMuscles;
 $('muscleList').onchange=()=>{const key=$('muscleList').value;if(key)selectMuscle(key);else{selected='';$('isolate').checked=false;update();}};
 $('hiddenMuscleList').onchange=()=>{$('restoreOneBtn').disabled=!$('hiddenMuscleList').value;};
 $('soloMuscleBtn').onclick=()=>{if(selectMuscle($('muscleList').value)){$('isolate').checked=true;update();}};
 $('removeMuscleBtn').onclick=hideSelectedMuscle;
 $('restoreOneBtn').onclick=()=>restoreMuscle($('hiddenMuscleList').value);
 $('undoHideBtn').onclick=()=>{const key=[...hideHistory].reverse().find(k=>hiddenMuscles.has(k));if(key)restoreMuscle(key);};
 $('showAllMusclesBtn').onclick=restoreAllMuscles;
 $('clearSoloMuscleBtn').onclick=()=>{$('isolate').checked=false;update();};
 $('focusMuscleBtn').onclick=()=>{
  if(!selected)return;
  const meshes=targetGroups().get(selected)||[],box=new THREE.Box3();
  for(const m of meshes)box.expandByObject(m);
  if(box.isEmpty())return;
  const center=box.getCenter(new THREE.Vector3()),r=Math.max(box.getSize(new THREE.Vector3()).length()/2,.005),v=THREE.MathUtils.degToRad(camera.fov),h=2*Math.atan(Math.tan(v/2)*camera.aspect),d=r/Math.sin(Math.min(v,h)/2)*1.2;
  const dir=camera.position.clone().sub(controls.target).normalize();if(dir.lengthSq()<.1)dir.copy(direction);
  controls.target.copy(center);camera.position.copy(center).addScaledVector(dir,d);camera.near=Math.max(r/1000,.00001);camera.far=Math.max(camera.far,d+10*r);camera.updateProjectionMatrix();controls.update();
 };
 $('returnAtlas').onclick=()=>{clearSpecimen();update();frame();};
 $('specimenFile').onchange=async()=>{const file=$('specimenFile').files[0];if(!file)return;const ticket=request;try{
  const buffer=await file.arrayBuffer();if(ticket!==request||active!=='muscular')return;const geometry=new STLLoader().parse(buffer);geometry.computeBoundingBox();const box=geometry.boundingBox,extent=box.getSize(new THREE.Vector3()).length();if(!Number.isFinite(extent)||extent<=0)throw Error('Empty or invalid STL');
  const center=box.getCenter(new THREE.Vector3());geometry.translate(-center.x,-center.y,-center.z);geometry.scale(0.4/extent,0.4/extent,0.4/extent);geometry.computeVertexNormals();clearSpecimen();
  specimen=new THREE.Mesh(geometry,new THREE.MeshStandardMaterial({color:0xa64d45,roughness:.8,side:THREE.DoubleSide}));scene.add(specimen);$('sourceNote').textContent=file.name+' · '+(geometry.getAttribute('position').count/3).toLocaleString()+' STL triangles · native shape, display normalized; orientation and position NOT registered. Return to atlas to use anatomical views.';update();frame();
 }catch(e){$('sourceNote').textContent='STL could not load: '+e.message;}};
 const ray=new THREE.Raycaster(),p=new THREE.Vector2();let start;
 renderer.domElement.addEventListener('pointerdown',e=>start=[e.clientX,e.clientY]);renderer.domElement.addEventListener('pointerup',e=>{if(!start||Math.hypot(e.clientX-start[0],e.clientY-start[1])>5)return;const b=renderer.domElement.getBoundingClientRect();p.set((e.clientX-b.left)/b.width*2-1,-(e.clientY-b.top)/b.height*2+1);ray.setFromCamera(p,camera);if(sourceReviewActive()||cctPick(ray)||shoulderPick(ray))return;const hit=ray.intersectObjects([...targetGroups().values()].flat().filter(m=>m.visible),false)[0];if(hit){selected=displayIdentity(hit.object.userData.layer,hit.object.userData.key.slice(hit.object.userData.key.indexOf('|')+1));update();}});
 await load('skeletal');await switchTab('skeletal');
 for(const b of document.querySelectorAll('[data-layer]'))b.disabled=false;
 // Compare static source surfaces in separate scenes. Never reparent or edit atlas meshes.
 const dialog=$('compareDialog'),plot=$('comparePlot'),part=$('comparePart'),side=$('compareSide');
 const choices={
  body:['Whole body'],bones:['Skeleton'],muscles:['Muscles'],
  calf:['Gastrocnemius + superficial digital flexor'],
  gastroc:['Gastrocnemius'],flexor:['Superficial digital flexor'],
  tibialis:['Cranial tibial','tibialis-cranialis','tibialis_cranialis'],
  biceps:['Biceps femoris','biceps-femoris','biceps_femoris'],
  semi:['Semitendinosus','semitendinosus','semitendinosus'],
  supra:['Supraspinatus','supraspinatus','supraspinatus'],
  infra:['Infraspinatus','infraspinatus','infraspinatus'],
  masseter:['Masseter','masseter','masseter']
 };
 for(const [key,[title]] of Object.entries(choices))part.add(new Option(title,key));
 const pending=new Map();
 Shiny.addCustomMessageHandler('comparisonFiles',({id,files,error})=>{
  const job=pending.get(id);
  if(!job)return;
  pending.delete(id);
  if(error)job.reject(Error(error));
  else job.resolve(files.map(name=>'vet_osteology_model/'+encodeURIComponent(name)));
 });
 function requestFiles(id){
  return new Promise((resolve,reject)=>{
   pending.set(id,{resolve,reject});
   Shiny.setInputValue('comparisonSource',id,{priority:'event'});
  });
 }
 // MuJoCo SKN stores rest positions, optional UVs, triangle indices, then weights.
 function restSkin(bytes){
  const data=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  const n=data.getInt32(0,true),uv=data.getInt32(4,true),faces=data.getInt32(8,true);
  const offset=16+12*n+8*uv;
  if(n<=0||faces<=0||uv<0||offset+12*faces>bytes.length)throw Error('Invalid SKN geometry');
  const g=new THREE.BufferGeometry();
  g.setAttribute('position',new THREE.BufferAttribute(new Float32Array(bytes.slice(16,16+12*n).buffer),3));
  g.setIndex(new THREE.BufferAttribute(new Uint32Array(bytes.slice(offset,offset+12*faces).buffer),1));
  // Retain the sparse vertex weights separately from the static reference mesh.
  const binds=[],sum=new Float64Array(n);
  let cur=offset+12*faces;
  for(let b=0;b<data.getInt32(12,true);b++){
   const name=new TextDecoder().decode(bytes.subarray(cur,cur+40)).split('\0')[0];
   const bind=new THREE.Vector3(-data.getFloat32(cur+44,true),data.getFloat32(cur+48,true),-data.getFloat32(cur+40,true));
   if(Math.abs(data.getFloat32(cur+52,true))!==1)throw Error('Unsupported SKN bind rotation');
   const count=data.getInt32(cur+68,true);
   cur+=72;
   if(count<0||cur+8*count>bytes.length)throw Error('Invalid SKN binding');
   const ids=new Uint32Array(bytes.slice(cur,cur+4*count).buffer);
   const weights=new Float32Array(bytes.slice(cur+4*count,cur+8*count).buffer);
   for(let i=0;i<count;i++){
    if(ids[i]>=n||!Number.isFinite(weights[i]))throw Error('Invalid SKN weight');
    sum[ids[i]]+=weights[i];
   }
   binds.push({name,ids,weights,bind});
   cur+=8*count;
  }
  for(const {ids,weights} of binds)for(let i=0;i<ids.length;i++){
   if(sum[ids[i]]<=0)throw Error('Empty SKN binding');
   weights[i]/=sum[ids[i]];
  }
  g.binds=binds;
  g.computeVertexNormals();
  return g;
 }
 const stl=new STLLoader();
 async function getDog(){
  const {unzipSync,strFromU8}=await import('three/addons/libs/fflate.module.js');
  const [url]=await requestFiles('dog');
  const res=await fetch(url);
  if(!res.ok)throw Error('Model archive unavailable');
  const zip=unzipSync(new Uint8Array(await res.arrayBuffer()),{filter:f=>/\.(skn|stl|xml)$/.test(f.name)});
  const model=Object.keys(zip).find(f=>f.endsWith('/models/dog_muscles_Millard.xml'));
  if(!model)throw Error('Model definition missing');
  const doc=new DOMParser().parseFromString(strFromU8(zip[model]),'application/xml');
  const dog={doc,bones:new Map(),muscles:new Map()};
  for(const node of doc.querySelectorAll('asset mesh[file], skin[material="muscle"]')){
   const bone=node.tagName==='mesh',key=node.getAttribute('name');
   const bytes=zip[model.split('/models/')[0]+'/'+node.getAttribute('file').slice(3)];
   if(!bytes)throw Error('Missing surface '+key);
   const g=bone?stl.parse(bytes.slice().buffer):restSkin(bytes);
   // MuJoCo +X cranial, +Y left, +Z up. Atlas -Z cranial, -X left, +Y up.
   g.applyMatrix4(new THREE.Matrix4().set(0,-1,0,0, 0,0,1,0, -1,0,0,0, 0,0,0,1));
   (bone?dog.bones:dog.muscles).set(key,g);
  }
  if(dog.bones.size!==163||dog.muscles.size!==262)throw Error('Unexpected model inventory');
  return dog;
 }
 async function getSpecimen(){
  const files=await requestFiles('specimen');
  return Promise.all(files.map(async url=>{
   const g=await stl.loadAsync(url);
   // Original left limb STL axes are lateral, caudal, proximal (millimetres).
   g.applyMatrix4(new THREE.Matrix4().set(-1,0,0,0, 0,0,1,0, 0,1,0,0, 0,0,0,1));
   g.scale(.001,.001,.001);
   return g;
  }));
 }
 const boardSize=new THREE.Vector2();
 let dog,greyhound,board,orbit,lens,panes=[],waiting=false,needCT=false;
 const paint=[0xdfd2b8,0xb64e41,0xe68d4c,0x117f86].map(color=>
  new THREE.MeshStandardMaterial({color,roughness:.75,side:THREE.DoubleSide}));
 function drawComparison(){
  if(!dialog.open||!panes.length)return;
  const w=plot.clientWidth,h=plot.clientHeight;
  if(!w||!h)return;
  if(boardSize.x!==w||boardSize.y!==h){board.setSize(w,h,false);boardSize.set(w,h);}
  const width=w/panes.length,aspect=width/h;
  lens.left=-aspect;lens.right=aspect;lens.updateProjectionMatrix();
  // Project each source box into the current camera plane to avoid cropping on rotation.
  const extents=panes.map(pane=>{
   const box=pane.bounds.clone().applyMatrix4(new THREE.Matrix4().makeRotationFromQuaternion(lens.quaternion.clone().invert()));
   const size=box.getSize(V3());
   return Math.max(size.x/aspect,size.y);
  });
  const shared=$('sameScale').checked;
  const caption=shared?'Shared scale in source units. Specimens and poses differ.':'Each source fits its frame independently. Sizes and poses differ.';
  if($('scaleNote').textContent!==caption)$('scaleNote').textContent=caption;
  panes.forEach((pane,i)=>{
   const x=Math.round(width*i),size=Math.round(width*(i+1))-x;
   board.setViewport(x,0,size,h);board.setScissor(x,0,size,h);
   board.setClearColor(i%2?0xe7eeee:0xf2f6f6);
   pane.model.scale.setScalar(1.76/(shared?Math.max(...extents):extents[i]));
   board.render(pane.scene,lens);
  });
 }
 function resetComparison(){
  lens.position.set(side.disabled||side.value==='L'?-12:12,0,0);
  lens.zoom=1;orbit.target.set(0,0,0);orbit.update();drawComparison();
 }
 function setupBoard(){
  board=new THREE.WebGLRenderer({antialias:true});
  board.setPixelRatio(Math.min(devicePixelRatio,2));board.setScissorTest(true);
  plot.appendChild(board.domElement);
  lens=new THREE.OrthographicCamera(-1,1,1,-1,.01,50);
  orbit=new OrbitControls(lens,board.domElement);orbit.enablePan=false;
  orbit.minZoom=.45;orbit.maxZoom=8;
  let framePending=false;
  orbit.addEventListener('change',()=>{
   if(framePending)return;
   framePending=true;
   requestAnimationFrame(()=>{framePending=false;drawComparison();});
  });
  new ResizeObserver(drawComparison).observe(plot);
 }
 function pane(title){
  const scene=new THREE.Scene(),model=new THREE.Group(),content=new THREE.Group();
  const key=new THREE.DirectionalLight(0xfff8ef,2.2);
  key.position.set(-3,4,-2);
  const rim=new THREE.DirectionalLight(0xe4f5ff,1.45);
  rim.position.set(3,1,2);
  scene.add(model,new THREE.HemisphereLight(0xffffff,0x8b929e,1.85),key,rim);
  model.add(content);
  function add(geometry,color,source){
   if(!geometry)throw Error('Missing '+title+' surface');
   const mesh=new THREE.Mesh(geometry,paint[color]);
   if(source){source.updateWorldMatrix(true,false);mesh.applyMatrix4(source.matrixWorld);}
   content.add(mesh);
  }
  function finish(){
   if(!content.children.length)throw Error('No matching surfaces in '+title);
   const bounds=new THREE.Box3().setFromObject(content,true);
   content.position.copy(bounds.getCenter(V3())).negate();
   bounds.translate(content.position);
   if(!Number.isFinite(bounds.max.length())||bounds.max.length()<=0)throw Error('Invalid '+title+' dimensions');
   const label=document.createElement('div'),name=document.createElement('strong'),detail=document.createElement('span');
   name.textContent=title.replace('MusculoskeletalDog','Musculo\u200bskeletal\u200bDog');
   const n=content.children.length;
   detail.textContent=n+(n===1?' surface':' surfaces');
   label.append(name,detail);$('compareLabels').append(label);
   panes.push({scene,model,bounds});
  }
  return {add,finish};
 }
 function showComparison(){
  const id=part.value,s=side.value,whole=['body','bones','muscles'].includes(id);
  const calf=['calf','gastroc','flexor'].includes(id),useCT=calf&&s==='L'&&greyhound&&$('showCT').checked;
  side.disabled=whole;
  $('addSpecimen').hidden=!!greyhound;
  $('ctToggle').hidden=!(greyhound&&calf&&s==='L');
  $('compareLabels').replaceChildren();panes=[];
  const atlas=pane('Vet Atlas'),simulation=pane('MusculoskeletalDog'),ct=useCT?pane('Greyhound CT'):null;
  function atlasAdd(name,color){
   const meshes=layers.get('muscular').groups.get('dog_muscular_'+name+'_'+s);
   if(!meshes)throw Error('Atlas is missing '+name);
   for(const m of meshes)atlas.add(m.userData.baseGeometry||m.geometry,color,m);
  }
  if(whole){
   for(const type of ['bones','muscles']){
    if(id!=='body'&&id!==type)continue;
    const bone=type==='bones',layer=layers.get(bone?'skeletal':'muscular');
    for(const [name,meshes] of layer.groups){
     if(!name.startsWith(bone?'dog_skeletal_':'dog_muscular_'))continue;
     for(const m of meshes){
      if(m.userData.experimentalShoulder||m.userData.experimentalCct||m.userData.forearmFit||m.userData.elbowFit)continue;
      atlas.add(m.userData.baseGeometry||m.geometry,bone?0:1,m);
     }
    }
    for(const g of dog[type].values())simulation.add(g,bone?0:1);
   }
  }else if(calf){
   if(id!=='flexor'){
    atlasAdd('gastrocnemius_lateral',1);atlasAdd('gastrocnemius_medial',2);
    simulation.add(dog.muscles.get('m_gastrocnemius_'+s),1);
    if(ct){ct.add(greyhound[0],1);ct.add(greyhound[1],2);}
   }
   if(id!=='gastroc'){
    atlasAdd('flexor-digitorum-superficialis-pelvic',3);
    // The unsuffixed left flexor skin belongs to the forelimb.
    const flexor=dog.muscles.get('m_flexor_digitorum_superficialis_'+(s==='L'?'L.001':'R'));
    flexor.computeBoundingBox();
    if(flexor.boundingBox.min.z<=0)throw Error('Expected the pelvic limb flexor');
    simulation.add(flexor,3);
    if(ct)ct.add(greyhound[2],3);
   }
  }else{
   atlasAdd(choices[id][1],1);
   simulation.add(dog.muscles.get('m_'+choices[id][2]+'_'+s),1);
  }
  atlas.finish();simulation.finish();ct?.finish();
  $('compareNote').textContent=calf?
    (id==='flexor'?'': 'Red marks the lateral head and orange the medial head. MusculoskeletalDog shows both as one red surface. ')+
    (id==='gastroc'?'':'Teal shows the superficial digital flexor. ')+
    (useCT?'The atlas adapts this CT specimen and adds distal tendons.':s==='R'?'The CT specimen is left only.':''):
    id==='bones'?'Each model groups bones differently. Surface counts do not equal bone counts.':'Static source geometry. Muscle surfaces can include fascia and tendon components.';
  resetComparison();
 }
 function refreshComparison(){
  try{showComparison();}catch(e){
   panes=[];board.setScissorTest(false);board.clear();board.setScissorTest(true);
   $('compareLabels').replaceChildren();$('compareNote').textContent=e.message;
  }
 }
 async function compare(addCT){
  // A user can leave while the dog loads and re-enter through the CT shortcut.
  needCT ||= addCT;
  if(waiting)return;
  waiting=true;
  part.disabled=$('compareBack').disabled=side.disabled=$('addSpecimen').disabled=$('compareReset').disabled=true;
  try{
   if(!board)setupBoard();
   if(!dog){
    $('compareNote').textContent='Loading the atlas and MusculoskeletalDog (18 MiB on first use)…';
    await load('muscular');await loadRig();
   }
   if(needCT&&!greyhound){
    $('compareNote').textContent='Loading the original greyhound archive. The first download may take several minutes.';
    greyhound=await getSpecimen();side.value='L';
    if(!['calf','gastroc','flexor'].includes(part.value))part.value='calf';
   }
   refreshComparison();
  }catch(e){
   if(board){panes=[];board.setScissorTest(false);board.clear();board.setScissorTest(true);}
   $('compareLabels').replaceChildren();
   $('compareNote').textContent='Comparison unavailable. '+e.message+' Close and reopen to retry.';
  }finally{
   waiting=needCT=false;
   part.disabled=$('compareBack').disabled=$('addSpecimen').disabled=$('compareReset').disabled=!dog;
   side.disabled=!dog||['body','bones','muscles'].includes(part.value);
  }
 }
 function openComparison(fromLab){
  $('closeComparison').textContent=fromLab?'Return to dissection':'Return to atlas';
  if(fromLab){part.value='calf';side.value='L';$('showCT').checked=true;}
  dialog.showModal();
  compare(fromLab);
 }
 $('openComparison').disabled=false;
 $('openComparison').onclick=()=>openComparison(false);
 $('closeComparison').onclick=()=>dialog.close();
 $('addSpecimen').onclick=()=>compare(true);
 $('compareReset').onclick=resetComparison;
 $('compareBack').onclick=()=>{
  if(!lens)return;
  lens.position.set(0,0,12);lens.zoom=1;orbit.update();drawComparison();
 };
 $('sameScale').onchange=drawComparison;
 $('showCT').onchange=refreshComparison;
// Study notes and target bones are hypotheses for review. Keep this in app.R for source(url).
 const chapters={
  "9": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-3-extrinsic-thoracic-limb-muscles-mm/",
  "10": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/",
  "11": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__-2/",
  "22": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-and-ligaments-of-the-neck-and-back/",
  "23": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/thoracic-wall/",
  "24": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-3-abdominal-wall-myology/",
  "25": "https://open.lib.umn.edu/dogcatanatomylabguide/chapter/removal-skinning-and-superficial-structures/",
  "30": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-2-muscles-of-the-pelvis-and-thigh-caudal-and-medial-thigh/",
  "32": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-4-muscles-of-the-pelvis-and-thigh-lateral-pelvis-caudal-hip-and-cranial-thigh/",
  "33": "https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/lab-5-muscles-of-the-crus-craniolateral-and-caudal-groups/"
};
 const regions={
  9:['Axillary and cervical branches','Loss of the muscular sling can change scapular position.'],
  10:['Subscapular and brachial branches','Compare shoulder stability and elbow motion with the other side.'],
  11:['Median and interosseous branches','Loss of carpal or digital extension may accompany radial nerve injury.'],
  22:['Segmental spinal and cervical branches','Compare posture and muscle symmetry along the spine.'],
  23:['Phrenic branches','Diaphragm dysfunction may compromise ventilation.'],
  24:['Epigastric and segmental branches','The linea alba is a landmark for ventral abdominal entry.'],
  25:['Maxillary and facial branches','Compare left and right masticatory muscle bulk.'],
  30:['Femoral and caudal gluteal branches','Compare medial and caudal thigh bulk during a lameness exam.'],
  32:['Gluteal and femoral branches','Reduced thigh bulk can accompany chronic hip or stifle disease.'],
  33:['Popliteal and tibial branches','Loss of calcaneal tendon support may lower the hock during stance.']
 };
 // Examples of arterial contributors for study, not an exhaustive vascular map.
 const arteries={
  'pectorales_superficiales':'External thoracic','pectorales_profundus':'Lateral thoracic',
  'latissimus-dorsi':'Thoracodorsal','teres-major':'Thoracodorsal and subscapular',
  'subscapularis':'Subscapular','deltoideus_scapular':'Caudal circumflex humeral',
  'deltoideus_acromial':'Caudal circumflex humeral','triceps-brachii_long':'Deep brachial',
  'triceps-brachii_lateral':'Deep brachial','triceps-brachii_medial':'Deep brachial and collateral ulnar',
  'biceps-brachii':'Bicipital branch'
 };
 // Canine landmarks for teaching and comparison. No specimen coordinates or approvals.
 const humeralSite={
  figures:'2-14 and 2-16',
  insertion:'Shared tendon at the teres major tuberosity on the proximal medial humeral shaft',
  check:'Trace latissimus dorsi and teres major into the same terminal tendon. Contact with the humerus alone cannot establish that they join.',
  reference:chapters[10]
 };
 const femoralSite={
  figures:'2-49 to 2-51 and 2-57',
  insertion:'Common iliopsoas tendon on the lesser trochanter of the proximal medial femur',
  check:'Find the lesser trochanter just distal to the hip joint. In the ventromedial ultrasound view, psoas major lies superficial to the tendon and iliacus deep to it. Compare Figure 2.',
  reference:'https://avmajournals.avma.org/view/journals/ajvr/87/4/ajvr.25.11.0404.xml'
 };
 const psoasOrigin='Ventral lumbar bodies and transverse processes, including L2 and L3, with L3–L7 aponeurotic connections through quadratus lumborum';
 const iliacusOrigin='Ventral ilium between the arcuate line and the lateral border';
 const canineSites={
  'latissimus-dorsi':{...humeralSite,origin:'Thoracolumbar fascia over the caudal thoracic and lumbar spines, plus slips at the last two or three ribs',
   originRef:'https://avmajournals.avma.org/view/journals/javma/246/2/javma.246.2.226.xml'},
  'teres-major':{...humeralSite,origin:'Caudal angle and proximal caudal border of the scapula, with fibers from subscapularis',
   originRef:'https://caninefitness.com/docs/Teres-Major.pdf'},
  'teres-minor':{figures:'2-13 and 2-16',origin:'Infraglenoid tubercle and distal third of the caudal scapular border',
   insertion:'Teres minor tuberosity on the proximal lateral humerus beside the upper end of the tricipital line',
   check:'Look deep to deltoideus beside infraspinatus. This muscle has its own insertion. The slender aponeurotic origin extends beyond the fleshy belly.',
   originRef:'https://revistas.usp.br/rfmvusp/en/article/view/62166',reference:chapters[10]},
  iliopsoas:{...femoralSite,origin:'Psoas major · '+psoasOrigin+'. Iliacus · '+iliacusOrigin,
   originRef:'https://pubmed.ncbi.nlm.nih.gov/18720772/'},
  'psoas-major':{...femoralSite,origin:psoasOrigin,originRef:'https://pmc.ncbi.nlm.nih.gov/articles/PMC10291697/'},
  iliacus:{...femoralSite,origin:iliacusOrigin,originRef:chapters[32]},
  'common-iliopsoas-tendon':{...femoralSite,origin:'Convergence of psoas major and iliacus'}
 };
 const guide=new Map();
 // Name | reading | approximate depth | bone targets | origin | insertion | action | nerve
 for(const row of `gluteus-medius|32|2|os-coxae femur|Gluteal surface of ilium|Greater trochanter|Extend and abduct hip|Cranial gluteal
gluteus-superficialis|32|1|sacrum femur|Sacrum and sacrotuberous ligament|Third trochanter|Extend and abduct hip|Caudal gluteal
gluteus-profundus|32|3|os-coxae femur|Ilium and ischiatic spine|Greater trochanter|Abduct and medially rotate hip|Cranial gluteal
tensor-fasciae-latae|32|1|os-coxae -|Tuber coxae and gluteal fascia|Fascia lata|Tense fascia lata and flex hip|Cranial gluteal
biceps-femoris|30|1|os-coxae tibia,tarsus,patella|Ischiatic tuberosity and sacrotuberous ligament|Patella, tibia and calcaneal tuber via fascia|Extend hip and hock, stifle action varies by part|Sciatic and caudal gluteal
semitendinosus|30|1|os-coxae tibia,tarsus|Ischiatic tuberosity|Medial tibia and calcaneal tuber via fascia|Extend hip and hock, flex stifle|Sciatic
semimembranosus|30|2|os-coxae femur,tibia|Ischiatic tuberosity|Distal medial femur and medial tibial condyle|Extend hip and influence stifle position|Sciatic
gracilis|30|1|os-coxae tibia,tarsus|Pelvic symphysis|Medial tibia and calcaneal tuber via fascia|Adduct limb and flex stifle|Obturator
sartorius_cranial|30|1|os-coxae patella|Iliac crest|Patella via fascia|Flex hip and extend stifle|Femoral
sartorius_caudal|30|1|os-coxae tibia|Ventral iliac spine|Medial proximal tibia|Flex hip and stifle|Femoral
quadriceps-femoris_rectus-femoris|32|2|os-coxae patella|Ilium cranial to acetabulum|Patella, then tibial tuberosity via patellar ligament|Extend stifle and flex hip|Femoral
quadriceps-femoris_vastus-lateralis|32|2|femur patella|Proximal lateral femur|Patella, then tibial tuberosity via patellar ligament|Extend stifle|Femoral
quadriceps-femoris_vastus-medialis|32|2|femur patella|Proximal medial femur|Patella, then tibial tuberosity via patellar ligament|Extend stifle|Femoral
quadriceps-femoris_vastus-intermedius|32|3|femur patella|Cranial femoral shaft|Patella, then tibial tuberosity via patellar ligament|Extend stifle|Femoral
iliopsoas|32|3|os-coxae,vertebrae-lumbar_l2,vertebrae-lumbar_l3 femur|||Flex hip|Femoral and lumbar branches
pectineus|30|2|os-coxae femur|Iliopubic eminence and prepubic tendon|Distomedial femur|Adduct limb|Obturator
adductor|30|2|os-coxae femur|Pubis and ischium|Caudal femur|Adduct limb|Obturator
obturator-externus|32|3|os-coxae femur|Ventral rim of obturator foramen|Trochanteric fossa|Rotate hip laterally|Obturator
obturator-internus|32|3|os-coxae femur|Pelvic surface around obturator foramen|Trochanteric fossa|Rotate hip laterally|Nerve to internal obturator
gemelli|32|3|os-coxae femur|Lateral ischium|Trochanteric fossa|Rotate hip laterally|Sacral plexus branches
quadratus-femoris|32|3|os-coxae femur|Ventral ischium|Intertrochanteric crest|Rotate hip laterally|Nerve to quadratus femoris
gastrocnemius_lateral|33|1|femur tarsus|Lateral femoral supracondylar tuberosity|Calcaneal tuber via gastrocnemius tendon|Extend hock and flex stifle|Tibial
gastrocnemius_medial|33|1|femur tarsus|Medial femoral supracondylar tuberosity|Calcaneal tuber via gastrocnemius tendon|Extend hock and flex stifle|Tibial
flexor-digitorum-superficialis-pelvic|33|2|femur tarsus,phalanges-pelvic|Lateral femoral supracondylar tuberosity|Calcaneal tuber and middle phalanges II–V|Flex digits and extend hock|Tibial
flexor-digitorum-profundus-pelvic_lateral|33|3|fibula,tibia phalanges-pelvic|Caudal fibula and tibia|Distal phalanges II–V|Flex distal digital joints|Tibial
flexor-digitorum-profundus-pelvic_medial|33|3|tibia phalanges-pelvic|Caudal proximal tibia|Distal phalanges II–V via common tendon|Flex distal digital joints|Tibial
popliteus|33|3|femur tibia|Lateral femoral condyle|Caudomedial proximal tibia|Medially rotate leg and flex stifle|Tibial
tibialis-cranialis|33|1|tibia metatarsus|Proximal lateral tibia|Medial metatarsal bases|Flex hock|Deep fibular
extensor-digitorum-longus|33|2|femur phalanges-pelvic|Extensor fossa of femur|Distal phalanges II–V|Extend digits and flex hock|Deep fibular
fibularis-longus|33|1|fibula,tibia metatarsus,tarsus|Proximal tibia and fibula|Plantar tarsus and metatarsal bases|Flex hock and pronate paw|Superficial fibular
extensor-digitorum-lateralis|33|2|fibula phalanges-pelvic|Proximal fibula|Digit V via extensor tendon|Extend lateral digit|Deep fibular
diaphragm|23|3|sternum_xiphoid,vertebra-l1 -|Lumbar crura, ribs and xiphoid|Central tendon|Inspire by expanding thorax|Phrenic
epaxial|22|3|- -|Multiple pelvic and vertebral attachments|Vertebrae, ribs and skull depending on segment|Extend and laterally flex spine|Dorsal spinal branches
rectus-abdominis|24|2|sternum_xiphoid os-coxae|Sternum and costal cartilages|Pubis via prepubic tendon|Compress abdomen and flex trunk|Thoracic and lumbar ventral branches
serratus-ventralis|9|3|- scapula|Caudal cervical vertebrae and cranial ribs|Serrated face of scapula|Suspend trunk between forelimbs|Cervical branches and long thoracic
obliquus-externus-abdominis|24|1|- os-coxae|Caudal ribs and thoracolumbar fascia|Linea alba and prepubic tendon via aponeurosis|Compress abdomen and rotate trunk|Thoracic and lumbar ventral branches
subscapularis|10|3|scapula humerus|Subscapular fossa|Lesser tubercle|Adduct and stabilize shoulder|Subscapular and axillary branches
teres-major|10|2|scapula humerus|||Flex shoulder|Axillary
teres-minor|10|3|scapula humerus|||Flex and laterally rotate shoulder|Axillary
supraspinatus|10|2|scapula humerus|Supraspinous fossa|Greater tubercle|Extend and stabilize shoulder|Suprascapular
infraspinatus|10|2|scapula humerus|Infraspinous fossa|Greater tubercle|Stabilize and laterally rotate shoulder|Suprascapular
brachialis|10|2|humerus ulna,radius|Proximal caudal humerus|Ulnar and radial tuberosities|Flex elbow|Musculocutaneous
biceps-brachii|10|2|scapula radius,ulna|Supraglenoid tubercle|Radial and ulnar tuberosities|Flex elbow and extend shoulder|Musculocutaneous
anconeus|10|3|humerus ulna|Lateral supracondylar crest and both epicondyles, lateral origin sampled|Lateral olecranon|Extend elbow|Radial
triceps-brachii_accessory|10|3|humerus ulna|Neck of humerus|Olecranon via long tendon|Extend elbow|Radial
supinator|11|3|humerus radius|Lateral epicondyle|Cranial proximal radius|Supinate forearm and assist elbow flexion|Radial
pronator-teres|11|1|humerus radius|Medial epicondyle|Medial border of proximal to middle radius|Pronate forearm and assist elbow flexion|Median
triceps-brachii_medial|10|3|humerus ulna|Medial proximal humerus|Olecranon|Extend elbow|Radial
triceps-brachii_long|10|1|scapula ulna|Caudal scapular border|Olecranon|Extend elbow and flex shoulder|Radial
triceps-brachii_lateral|10|1|humerus ulna|Lateral proximal humerus|Olecranon|Extend elbow|Radial
extensor-digitorum-lateralis-thoracic|11|1|humerus phalanges-thoracic|Lateral humeral epicondyle|Joins the common digital extensor slips to digits III–V|Extend digits III–V and carpus|Radial
abductor-digiti-I-longus|11|2|ulna metacarpus|Craniolateral ulna|Base of metacarpal I on the medial side of the carpus|Abduct digit I and extend the carpus|Radial
ulnaris-lateralis|11|1|humerus carpus,metacarpus|Lateral humeral epicondyle|Accessory carpal bone and base of metacarpal V|Flex the carpus and abduct the paw|Radial
flexor-carpi-radialis|11|1|humerus,radius metacarpus|Medial humeral epicondyle with fibers from the medial radius|Palmar bases of metacarpals II and III|Flex the carpus|Median
extensor-carpi-radialis|11|1|humerus metacarpus|Lateral supracondylar crest|Dorsal bases of metacarpals II and III|Extend carpus|Radial
extensor-digitorum-communis|11|1|humerus phalanges-thoracic|Lateral humeral epicondyle|Four closely grouped tendons diverge beyond the carpus to the distal phalanges of digits II–V|Extend digits and carpus|Radial
flexor-carpi-ulnaris|11|1|humerus,ulna carpus|Medial epicondyle and olecranon|Accessory carpal bone|Flex carpus|Ulnar
deltoideus_scapular|10|1|scapula humerus|Scapular spine via aponeurosis|Deltoid tuberosity|Flex shoulder and abduct arm|Axillary
deltoideus_acromial|10|1|scapula humerus|Acromion|Deltoid tuberosity|Flex shoulder and abduct arm|Axillary
pectorales_profundus|9|2|- humerus|Ventral sternum and abdominal fascia|Lesser tubercle region|Adduct and retract forelimb|Caudal pectoral
pectorales_superficiales|9|1|manubrium humerus|Manubrium and cranial sternum|Crest of greater tubercle|Adduct forelimb|Cranial pectoral
latissimus-dorsi|9|1|- humerus|||Retract limb and flex shoulder|Thoracodorsal
trapezius|9|1|- scapula|Median neck raphe and supraspinous ligament|Scapular spine|Elevate scapula|Accessory
omotransversarius|9|1|atlas scapula|Atlas wing|Distal scapular spine|Advance forelimb|Accessory
brachiocephalicus_cleidobrachialis|9|1|- humerus|Clavicular intersection|Humeral crest|Advance forelimb|Brachiocephalic branch of axillary
brachiocephalicus_cleidocephalicus|9|1|- skull|Clavicular intersection|Mastoid region and cervical raphe|Laterally flex neck|Accessory and cervical branches
temporalis|25|1|skull mandible|Temporal fossa|Coronoid process|Close jaw|Mandibular division of trigeminal
masseter|25|1|skull mandible|Zygomatic arch|Masseteric fossa|Close jaw|Mandibular division of trigeminal
sternocephalicus|22|1|manubrium skull|Manubrium|Mastoid region and nuchal crest|Flex head and neck|Accessory and cervical branches`.split('\n')){
  const [name,chapter,depth,targets,Origin,Insertion,Action,Innervation]=row.split('|');
  const site=canineSites[name];
  const fields={Origin:site?.origin||Origin,Insertion:site?.insertion||Insertion,Action,Innervation};
  if(arteries[name])fields['Arterial supply example']=arteries[name];
  guide.set(name,{chapter,depth:+depth,targets,fields,site});
 }
 const cctPrefix='common-calcaneal-tendon_',wrap='superficial-digital-flexor-wrap',trunk='gastrocnemius-common-trunk';
 const connections={
  'gastrocnemius-medial-slip':['gastrocnemius_medial',trunk],
  'gastrocnemius-lateral-slip':['gastrocnemius_lateral',trunk],
  [trunk]:['gastrocnemius-medial-slip','gastrocnemius-lateral-slip','tarsus'],
  'biceps-femoris-tendon':['biceps-femoris','tarsus'],
  'semitendinosus-tendon':['semitendinosus','tarsus'],
  'gracilis-tendon':['gracilis','tarsus'],
  [wrap]:['flexor-digitorum-superficialis-pelvic','superficial-digital-flexor-plantar-continuation','tarsus'],
  'superficial-digital-flexor-plantar-continuation':[wrap],
  'sdf-medial-retinaculum':[wrap,'tarsus'],
  'sdf-lateral-retinaculum':[wrap,'tarsus']
 };
 for(const [name,links] of Object.entries(connections)){
  const fields={'Modeled neighbors':links.map(label).join(', '),
   'Role':name.includes('retinaculum')?'Retain the flexor tendon at the hock':
    name.includes('superficial')?'Transmit superficial digital flexor tension':'Transmit tension toward the calcaneal tuber'};
  guide.set(cctPrefix+name,{chapter:33,depth:1,fields,links});
 }
 const stem=key=>slug(key).replace(/(_candidate)?_[LR]$/,'');
 const description=key=>guide.get(stem(key));
 const readable=key=>label(key.replace(cctPrefix,'').replace('_candidate',''));
 function showGuide(card){
  $('exam').hidden=true;
  $('reading').hidden=!card;
  if(!card)return;
  const [supply,note]=regions[card.chapter];
  $('fields').replaceChildren();
  for(const [title,value] of Object.entries({...card.fields,'Regional vessels (supply unverified)':supply,'Clinical context':note})){
   const dt=document.createElement('dt'),dd=document.createElement('dd');
   dt.textContent=title;dd.textContent=value;$('fields').append(dt,dd);
  }
  $('chapter').href=chapters[card.chapter];
  $('chapter').textContent=(card.chapter==25?'Minnesota':'NC State')+' dissection guide ↗';
  $('siteReading').hidden=!card.site;
  if(card.site){
   $('siteCheck').textContent=card.site.check;
   $('siteBook').textContent='Guide to the Dissection of the Dog, 8th ed. · Figures '+card.site.figures;
   $('siteOrigin').href=card.site.originRef;
   $('siteEnd').href=card.site.reference;
  }
 }
 function quiz(card,random=Math.random){
  const keys=Object.keys(card.fields),field=keys[Math.floor(random()*keys.length)];
  const right=card.fields[field],pool=[...new Set([...guide.values()].map(c=>c.fields[field]).filter(x=>x&&x!==right))];
  const options=[right];
  while(pool.length&&options.length<4)options.push(pool.splice(Math.floor(random()*pool.length),1)[0]);
  const index=Math.floor(random()*options.length);
  [options[0],options[index]]=[options[index],options[0]];
  $('reading').hidden=true;$('exam').hidden=false;$('mark').textContent='';
  $('exam').querySelector('label').textContent='Which option matches this entry? '+field;
  $('answer').replaceChildren(new Option('Choose an answer',''),...options.map(x=>new Option(x,x)));
  $('grade').disabled=false;
  $('grade').onclick=()=>{
   if(!$('answer').value)return;
   $('mark').textContent=$('answer').value===right?'Correct.':'Review this answer — '+right;
   $('reading').hidden=false;$('grade').disabled=true;
  };
 }
 // Separate rest-pose reconstructions in the Vet Atlas frame. Stations are in mm:
 // lateral, dorsal, caudal, three components of the half-width, half-thickness.
 // A wide ribbon can meet fascia without acquiring a fictional free tendon.
 // A sweep supplies the outside envelope. Split it along two non-planar
 // contours and give muscle and connective tissue the same internal faces.
 const girdleSides=32,girdleRings=49;
 const endKinds={
  brachio:['Fibrous plate','Short tendon'],omo:['Short tendon','Short tendon'],
  trapezius:['Aponeurosis','Aponeurosis'],rhomboid:['Direct attachment','Direct attachment'],
  latissimus:['Thoracolumbar fascia','Flat tendon'],superficial:['Direct attachment','Aponeurosis'],
  deep:['Direct attachment','Flat tendon'],serratus:['Direct attachment','Direct attachment'],
  iliopsoas:['Direct attachment','Common tendon blend'],minor:['Direct attachment','Long tendon'],
  quadratus:['Direct attachment','Direct attachment'],gluteal:['Direct attachment','Aponeurosis'],
  piriformis:['Direct attachment','Short tendon']
 };
 // MusculoskeletalDog rest skin sections, normalized to each skin's peak
 // breadth and thickness. See tests/extrinsic_profiles.py for the measurements.
 const skinProfiles={
  'biceps-femoris':[[36,59,79,96,100,94,89,85,79,74,69,64,60,57,54,51,46,40,32],[31,48,59,85,92,85,85,88,94,96,99,100,95,87,62,41,37,34,31]],
  'semitendinosus':[[22,35,49,62,74,83,90,95,99,100,99,94,84,69,52,37,26,21,19],[21,36,50,63,76,85,97,99,100,95,88,77,66,52,39,27,21,16,16]],
  'semimembranosus':[[27,45,62,76,85,92,96,98,100,98,94,91,87,81,76,71,63,54,41],[26,45,62,77,88,95,98,99,100,96,90,85,78,69,53,45,37,31,29]],
  'gracilis':[[57,62,73,85,94,100,100,94,87,78,68,57,47,41,40,41,43,47,48],[26,47,63,78,91,97,100,97,86,73,59,48,39,33,28,20,16,16,34]],
  'sartorius_cranial':[[73,84,89,93,95,98,99,100,100,97,94,86,78,67,56,47,38,30,25],[63,77,88,96,97,100,97,95,91,86,81,77,72,67,62,50,42,35,33]],
  'sartorius_caudal':[[97,100,100,98,99,99,98,96,92,88,84,80,76,72,67,60,53,46,44],[38,52,66,80,95,99,100,98,95,91,85,80,75,69,64,60,54,43,26]],
  'pectineus':[[31,46,63,75,77,76,70,56,43,94,100,84,71,61,53,46,40,37,30],[50,60,81,97,100,100,93,80,64,45,63,65,68,69,72,81,71,48,29]],
  'adductor':[[55,61,65,73,82,90,97,99,100,98,95,99,97,92,82,71,58,44,28],[29,46,56,66,73,81,86,92,95,100,100,97,90,81,68,57,47,37,28]],
  'biceps-brachii':[[20,40,71,91,98,100,97,92,86,78,71,61,50,38,26,18,17,38,53],[31,50,71,83,92,99,100,97,91,84,74,64,51,39,28,22,26,33,29]],
  'brachialis':[[71,82,90,96,99,100,99,97,93,88,82,76,69,63,55,46,37,32,32],[59,73,76,69,70,67,63,56,52,60,79,95,100,89,75,63,56,54,55]],
  'triceps-brachii_long':[[50,71,86,94,98,100,100,96,86,74,59,44,29,20,16,14,13,11,11],[45,65,79,92,97,99,100,97,92,82,69,53,41,35,29,26,23,22,20]],
  'triceps-brachii_lateral':[[47,71,84,91,96,100,100,99,95,91,87,80,73,67,60,53,48,44,34],[31,51,67,80,89,95,97,100,99,98,96,91,85,76,65,51,38,28,19]],
  'triceps-brachii_medial':[[37,58,72,83,89,92,96,99,100,100,97,94,90,85,78,69,59,52,49],[33,49,66,80,87,96,98,100,98,97,94,90,85,79,71,60,46,33,29]],
  'quadriceps-femoris_rectus-femoris':[[26,43,57,71,84,93,99,100,97,93,87,81,73,65,53,39,27,20,15],[30,53,76,86,96,99,100,97,89,83,73,64,55,47,37,29,22,16,11]],
  'quadriceps-femoris_vastus-lateralis':[[52,65,77,86,95,99,100,97,92,84,76,67,58,48,38,31,29,27,24],[67,76,84,90,96,99,100,99,97,93,92,84,76,66,57,42,30,21,18]],
  'quadriceps-femoris_vastus-medialis':[[67,78,87,94,99,100,98,96,91,87,81,74,66,57,46,38,32,28,24],[71,83,91,97,99,100,98,93,88,83,76,69,61,53,44,30,23,17,14]],
  'quadriceps-femoris_vastus-intermedius':[[79,85,88,90,93,97,100,100,97,92,87,80,73,67,61,54,46,38,32],[49,60,71,81,100,100,98,93,90,86,82,77,72,67,61,43,32,23,19]],
  'anconeus':[[18,25,29,34,40,45,51,57,63,69,75,81,88,96,100,93,82,68,48],[29,54,69,78,82,87,85,84,83,82,77,72,77,85,100,90,81,81,79]],
  'triceps-brachii_accessory':[[50,80,96,100,93,85,75,66,54,38,23,16,13,13,12,12,12,12,12],[77,95,100,100,93,85,73,61,49,38,31,27,25,23,23,22,22,21,21]],
  'supinator':[[49,64,73,80,86,91,95,98,100,100,100,99,98,95,90,86,79,66,46],[55,49,54,62,70,70,79,86,88,89,92,94,95,97,97,95,100,86,61]],
  'pronator-teres':[[40,47,58,71,82,88,93,96,100,99,98,96,90,84,77,68,59,49,37],[38,45,43,51,65,76,95,98,100,98,95,91,84,77,70,61,52,45,35]],
  'Latissimus dorsi':[[25,36,45,54,62,71,80,90,100,90,76,69,63,56,47,36,24,16,13],[29,39,46,55,66,77,87,96,100,99,67,49,42,43,41,41,36,29,23]],
  'Omotransversarius':[[36,36,40,45,51,57,64,69,74,80,83,86,89,90,91,93,95,100,67],[44,49,55,59,61,66,69,71,75,75,74,75,76,83,92,100,90,70,53]],
  'Psoas major':[[19,25,35,42,36,49,57,56,71,62,63,64,76,100,76,52,49,46,35],[20,21,24,31,34,33,44,30,37,39,38,43,53,70,79,90,100,93,59]],
  'Iliacus':[[36,49,59,67,74,80,85,90,94,98,100,97,89,81,73,66,59,52,45],[35,52,64,73,82,89,94,98,99,99,100,96,94,91,87,79,74,69,63]],
  'Psoas minor':[[17,17,18,27,30,57,62,65,100,63,58,60,62,66,70,73,70,60,39],[17,16,21,17,20,24,29,29,37,34,41,48,64,76,90,100,97,81,49]],
  'Superficial gluteal':[[34,58,80,100,96,92,88,83,77,71,66,60,55,50,44,39,33,27,22],[35,44,55,72,78,83,91,98,100,96,90,82,76,70,61,54,59,57,64]],
 };
 function girdleSurface(points,widths,depths,from,to,joint,short,profile){
  const maxWidth=Math.max(...widths.map(w=>w.length())),maxDepth=Math.max(...depths.map(d=>d.x));
  const curve=vs=>new THREE.CatmullRomCurve3(vs,false,'catmullrom',.4);
  const line=curve(points),breadth=curve(widths),depth=curve(depths);
  const xyz=[],n=girdleSides,last=girdleRings-1;
  for(let i=0;i<=last;i++){
   const fraction=i/last,u=short?.4*fraction+.6*fraction**4:fraction;
   const t=line.getUtoTmapping(u),c=line.getPoint(t),w=breadth.getPoint(t);
   const shared=joint&&((!i&&!from&&to)||(i===last&&!to));
   const normal=(shared?joint.clone():line.getTangent(t)).cross(w).normalize();
   const taper=.42+.58*THREE.MathUtils.smoothstep(Math.min(from?u:1,to?1-u:1),0,short ? .24:.1);
   let height=depth.getPoint(t).x;
   if(profile){
    // Transfer proportions between skeletons, keeping the fitted rims and
    // first shaft sections intact. Limit expansion beside curved bone.
    const blend=.78*THREE.MathUtils.smoothstep(Math.min(i,last-i),1,6)*
     (from?1:THREE.MathUtils.smoothstep(u,.14,.48));
    const fit=(value,peak,row)=>{
     const target=peak*.01*sampleProfile(row,THREE.MathUtils.clamp((u-.05)/.9,0,1));
     return THREE.MathUtils.lerp(value,THREE.MathUtils.clamp(target,value*.52,value*1.25),blend);
    };
    w.setLength(fit(w.length(),maxWidth,profile[0]));
    height=fit(height,maxDepth,profile[1]);
   }
   for(let j=0;j<n;j++){
    const a=2*Math.PI*j/n;
    const v=c.clone().addScaledVector(w,taper*Math.cos(a)).addScaledVector(normal,taper*Math.sin(a)*height);
    xyz.push(v);
   }
  }
  for(const [surface,i] of [[from,0],[to,last]])if(surface){
   // Fit along the approach direction. A nearest-point fit alone can
   // reverse neighboring rim samples on a sharp bone margin.
   const c=points[i?points.length-1:0],adjacent=(i?i-1:1)*n;
   const axis=xyz[adjacent].clone().lerp(xyz[adjacent+n/2],.5).sub(c).normalize();
   const index=surface.mesh.geometry.index,pts=surface.pts,ray=new THREE.Ray(),hit=V3();
   const count=index?index.count:pts.length;
   const vertex=k=>pts[index?index.getX(k):k];
   function project(v){
    ray.origin.copy(v).addScaledVector(axis,.005);ray.direction.copy(axis).negate();
    let best=.005,point=null;
    for(let k=0;k<count;k+=3){
     if(!ray.intersectTriangle(vertex(k),vertex(k+1),vertex(k+2),false,hit))continue;
     const distance=hit.distanceTo(v);
     if(distance<best){best=distance;point=hit.clone();}
    }
    return point;
   }
   const origin=c.clone();
   for(const scale of [1,.65,.35,.2]){
    if(scale<1)c.copy(closestSurface(surface,origin.clone().addScaledVector(axis,.0006/scale)));
    const targets=[];
    for(let j=0;j<n;j++){
     const delta=xyz[adjacent+j].clone().sub(c);
     const v=xyz[i*n+j].clone().sub(origin).projectOnPlane(axis).multiplyScalar(scale);
     const point=project(c.clone().add(v));
     if(!point||point.clone().sub(c).dot(axis)>.85*delta.dot(axis))break;
     targets.push(point);
    }
    if(targets.length===n){
     for(let j=0;j<n;j++)xyz[i*n+j]=targets[j];
     break;
    }
    if(scale===.2){
     c.copy(origin);
     for(let j=0;j<n;j++)xyz[i*n+j]=closestSurface(surface,xyz[i*n+j]);
    }
   }
  }
  return {xyz,points,length:line.getLength()};
 }
 function tissueGeometry(vertices,colors,indices){
  const g=new THREE.BufferGeometry().setFromPoints(vertices);
  if(colors){
   g.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
   const uv=new Float32Array(vertices.length*2);
   for(let i=0;i<vertices.length;i++){
    const j=i<girdleSides*girdleRings?i:(i-girdleSides*girdleRings-2)%(5*girdleSides+1);
    uv[2*i]=.5+.5*Math.cos(j*2*Math.PI/girdleSides);
    uv[2*i+1]=Math.floor(j/girdleSides)/(girdleRings-1);
   }
   g.setAttribute('uv',new THREE.BufferAttribute(uv,2));
  }
  g.setIndex(indices);g.computeVertexNormals();g.computeBoundingBox();
  return g;
 }
 function connectRings(index,a,b){
  for(let j=0;j<girdleSides;j++){
   const k=(j+1)%girdleSides;
   index.push(a+j,a+k,b+j,a+k,b+k,b+j);
  }
 }
 function closeRing(index,ring,center,reverse){
  for(let j=0;j<girdleSides;j++){
   const a=ring+j,b=ring+(j+1)%girdleSides;
   if(reverse)index.push(center,b,a);else index.push(center,a,b);
  }
 }
 function girdleTissues(shell,group,from,to,limits,trochanter,sign){
  const {xyz,points,length}=shell,n=girdleSides,last=girdleRings-1;
  const free=group==='iliopsoas'&&!!to,centers=[],areas=[];
  const ring=(i,j)=>xyz[i*n+(j+n)%n];
  const sample=(i,j)=>{
   const k=Math.min(last-1,Math.floor(i));
   return mix(ring(k,j),ring(k+1,j),i-k);
  };
  for(let i=0;i<=last;i++){
   const center=V3(),area=V3();
   for(let j=0;j<n;j++){
    center.add(ring(i,j));area.add(V3().crossVectors(ring(i,j),ring(i,j+1)));
   }
   centers.push(center.divideScalar(n));areas.push(area.length()/2);
  }
  // Use the local rise in section area within the anatomical search window.
  // A fascial sheet can stay wide throughout its transition.
  const bands=free?[]:limits.map((limit,end)=>{
   let kind=endKinds[group][end],method='Section taper';
   if(group==='brachio'&&!to)kind=end?'Fibrous plate':from?'Short tendon':'Neck raphe';
   if(group==='rhomboid'&&!from&&!end)kind='Neck raphe';
   const span=limit*last,region=(end?areas.slice().reverse():areas).slice(0,Math.ceil(span*1.6)+1);
   const threshold=region[0]+.52*(Math.max(...region)-region[0]);
   const hit=region.findIndex(v=>v>=threshold);
   const flat=/fascia|raphe|Aponeurosis|Flat|plate/.test(kind);
   let level=THREE.MathUtils.clamp(hit,span*.48,span*.92);
   if(flat&&region[0]>.65*Math.max(...region)){
    level=.76*span;method='Sheet extent estimate';
   }
   if(kind==='Direct attachment'){level=Math.min(level,2.1);method='Short attachment estimate';}
   const dorsal=group==='latissimus'&&!end;
   if(dorsal){level=.30*last;method='Sheet extent estimate';}
   if(group==='latissimus'&&end)level=Math.min(level,8);
   if(group==='trapezius'&&end)level=Math.min(level,4);
   if(group==='serratus'&&end){level=1.95;method='Short scapular attachment';}
   if(kind==='Common tendon blend'){
    // Estimate the overlap on each belly independently. The downstream
    // free tendon and its common rim keep their original length and fit.
    level=THREE.MathUtils.clamp(hit,span*.36,span*.51);method='Shared iliopsoas tendon';
   }
   if(group==='gluteal'&&end){
    const height=centers.findIndex(c=>c.y<=trochanter.y);
    if(height<=0)throw Error('Greater trochanter outside gluteal path');
    level=last-height;method='Greater trochanter level';
   }
   level=THREE.MathUtils.clamp(level,1.95,last*.39);
   const direct=kind==='Direct attachment',blend=kind==='Common tendon blend';
   const reach=direct ? .38 : flat ? .78 : blend ? .85 : .68;
   const offsets=Array.from({length:n},(_,j)=>{
    // The sheet sweeps across one face. A cord receives two banks of
    // fibers, while a direct attachment retains a short muscular cuff.
    const a=sign*2*Math.PI*j/n,x=Math.cos(a),face=Math.sin(a);
    // Extend the aponeurosis farther caudally without a transverse cuff.
    if(dorsal)return level*(1+.14*x+.08*face-.05*Math.cos(2*a));
    const edge=flat ? .19*face+.14*x-.16*Math.cos(2*a) :
     direct ? .1*x+.09*face : .16*face-.15*Math.cos(2*a)+.08*x;
    const stagger=(direct ? .03 : .045)*Math.sin(6*x+face+end);
    return Math.max(1.12,level*(1+edge+stagger));
   });
   return {kind,end,method,offsets,flat,direct,level,depth:Math.min(level*reach,5),trace:[]};
  });
  // Flatten a sheet in its thickness axis. Narrow a cord in both axes.
  // Preserve the contact patch, adjacent shaft and every shared soft rim.
  for(const {direct,flat,end,level} of bands){
   if(direct)continue;
   for(let k=2;k<level*1.4;k++){
    const i=end?last-k:k;
    const taper=THREE.MathUtils.smoothstep(k,1,Math.min(4,level))*
     (1-THREE.MathUtils.smoothstep(k/level,.48,1.4));
    const w=ring(i,0).clone().sub(ring(i,n/2)).multiplyScalar(.5);
    const h=ring(i,n/4).clone().sub(ring(i,3*n/4)).multiplyScalar(.5);
    for(let j=0;j<n;j++){
     const a=2*Math.PI*j/n;
     ring(i,j).addScaledVector(w,-(flat ? .055 : .28)*taper*Math.cos(a))
      .addScaledVector(h,-(flat ? .48 : .28)*taper*Math.sin(a));
    }
   }
  }
  const vertices=[],rgb=[],indices=[],red=new THREE.Color(0x9f2825),ivory=new THREE.Color(0xf5e1bc);
  const cut=8;
  for(let i=0;i<=last;i++)for(let j=0;j<n;j++){
   const a=2*Math.PI*j/n;
   let t=i,weight=1;
   if(!free){
    const left=bands[0].offsets[j],right=last-bands[1].offsets[j];
    if(i>0&&i<last){
     // Preserve the first and last shaft samples beside the fitted rims.
     t=i<cut?THREE.MathUtils.mapLinear(i,1,cut,1,left):
       i>last-cut?THREE.MathUtils.mapLinear(i,last-cut,last-1,right,last-1):
       THREE.MathUtils.mapLinear(i,cut,last-cut,left,right);
    }
    const blend=(d,b)=>{
     // Stagger the fine fascicles on the muscle side of the shared edge.
     const w=b.direct ? .65 : .36+b.level*.16;
     return 1-THREE.MathUtils.smoothstep(d,-w,w);
    };
    weight=Math.max(blend(t-left,bands[0]),blend(right-t,bands[1]));
   }
   const v=sample(t,j);
   vertices.push(v);
   // Subtle longitudinal variation across the fascicles, continuous at the seam.
   const light=.91+.08*Math.cos(11*a)+.055*Math.sin(7*a);
   red.clone().lerp(ivory,weight).multiplyScalar(light).toArray(rgb,rgb.length);
  }
  for(let i=0;i<last;i++)connectRings(indices,i*n,(i+1)*n);
  for(const i of [0,last]){
   closeRing(indices,i*n,vertices.length,!i);
   vertices.push(points[i?points.length-1:0]);rgb.push(...ivory.toArray());
  }
  const geometry=tissueGeometry(vertices,rgb,indices);
  if(free)return {geometry,bands,lengthMm:length*1000};
  // Build two closed solids at each junction. The internal tendon tapers
  // along the belly, with a wider extension for a sheet than for a cord.
  const body=[],ends=[],perRing=6*n;
  const outer=(index,start,stop)=>{
   for(let i=start*perRing;i<stop*perRing;i++)index.push(indices[i]);
  };
  outer(body,cut,last-cut);
  for(const band of bands){
   const {end,offsets,depth,flat,trace}=band,base=(end?last-cut:cut)*n;
   outer(ends,end?last-cut:0,end?last:cut);
   closeRing(ends,end?last*n:0,(last+1)*n+end,!end);
   let prev=base;
   for(let j=0;j<n;j++)trace.push(vertices[base+j],vertices[base+(j+1)%n]);
   const contact=[];
   for(let k=1;k<=5;k++){
    const start=vertices.length,f=k/5;
    for(let j=0;j<n;j++){
     const a=2*Math.PI*j/n;
     const s=THREE.MathUtils.lerp(offsets[j],band.level+depth,f);
     const t=end?last-s:s;
     const c=mix(sample(t,j),sample(t,j+n/2),.5);
     const w=sample(t,0).sub(sample(t,n/2)).multiplyScalar(.5);
     const h=sample(t,n/4).sub(sample(t,3*n/4)).multiplyScalar(.5);
     // A buried fan stays wide and thin. A cord maintains a rounder core.
     const point=c.addScaledVector(w,Math.cos(a)*(1-(flat ? .62 : .82)*f))
      .addScaledVector(h,Math.sin(a)*(.09+.91*(1-f)**(flat?2:1.3))+
       (flat ? sign*.1*Math.sin(Math.PI*f) : 0));
     vertices.push(point);rgb.push(...ivory.toArray());
    }
    connectRings(contact,end?start:prev,end?prev:start);
    prev=start;
   }
   const tip=V3();
   for(let j=0;j<n;j++)tip.add(vertices[prev+j]);
   closeRing(contact,prev,vertices.length,!!end);
   vertices.push(tip.divideScalar(n));rgb.push(...ivory.toArray());
   band.contactStart=ends.length;band.bodyStart=body.length;band.contactCount=contact.length;
   for(let k=0;k<contact.length;k+=3){
    const a=contact[k],b=contact[k+1],c=contact[k+2];
    ends.push(a,b,c);body.push(c,b,a);
   }
   band.bounds=new THREE.Box3().setFromPoints(trace);
   band.rangeMm=[Math.min(...offsets),Math.max(...offsets)].map(d=>d*length*1000/last);
   band.depthMm=depth*length*1000/last;
   band.normal=V3().crossVectors(centers[(end?last-cut:cut)+1].clone().sub(centers[end?last-cut:cut]),
    vertices[base].clone().sub(vertices[base+n/2])).normalize();
  }
  // Isolated pieces show their own tissue all the way to the seam.
  const layer=(idx,color)=>{
   const shades=rgb.slice();
   for(const b of bands){
    const rim=(b.end?last-cut:cut)*n;
    for(let i=rim;i<rim+n;i++)color.toArray(shades,3*i);
   }
   if(idx===body)for(let i=(last+1)*n+2;i<vertices.length;i++)red.toArray(shades,3*i);
   return tissueGeometry(vertices,shades,idx);
  };
  return {geometry,bands,belly:layer(body,red),connective:layer(ends,ivory),lengthMm:length*1000};
 }
 function girdleModel(meshes){
  const bones=new Map(),parts=[];
  for(const side of ['L','R']){
   const suffix='_'+side,sign=side==='L'?-1:1;
   const v=(x,y,z)=>V3().set(sign*x,y,z).multiplyScalar(.001);
   const bone=name=>name?'dog_skeletal_'+name+(/^(scapula|humerus|ribs_|os-coxae|femur)/.test(name)?suffix:''):null;
   function pin(key,p){
    if(!key)return p;
    if(!meshes.has(key))throw Error('Missing attachment surface '+key);
    if(!bones.has(key))bones.set(key,worldSurface(meshes.get(key)));
    const anchor=closestSurface(bones.get(key),p);
    if(anchor.distanceTo(p)>.016)throw Error('Review landmark on '+key);
    return anchor;
   }
   function add(group,name,from,to,prox,dist,stations){
    const points=stations.map(s=>v(...s)),widths=stations.map(s=>v(...s.slice(3)));
    const depths=stations.map(s=>V3().set(s[6]*.001,0,0));
    const a=bone(from),b=bone(to);
    points[0]=pin(a,points[0]);points[points.length-1]=pin(b,points.at(-1));
    // Use one cross-section on both sides of each soft-tissue join.
    const joint=group==='brachio'?v(0,-1,0):group==='iliopsoas'?v(3,-1,10):null;
    const shell=girdleSurface(points,widths,depths,bones.get(a),bones.get(b),joint,group==='iliopsoas'&&!!b,skinProfiles[name]);
    const greater=group==='gluteal'?pin(b,v(63,423,221)):null;
    const tissues=girdleTissues(shell,group,a,b,[prox,dist],greater,sign);
    parts.push({group,side,name,key:name+suffix,from:a,to:b,...tissues});
   }
   const scap='scapula',hum='humerus',hip='os-coxae',fem='femur';
   // Thoracic limb. The clavicular intersection is a fibrous plate in the dog.
   const plate=[65,382,-237,8,0,9,1.7];
   add('brachio','Cleidobrachialis',null,hum,.13,.22,[
    plate,[73,350,-245,9,0,6,5],[77,311,-224,8,4,6,6],[76,283,-200,6,3,4,4],[65,271,-188,5,2,1,1]]);
   add('brachio','Cleidocephalicus · mastoid','skull',null,.09,.1,[
    [44,556,-277,2,0,3,1],[63,538,-260,4,0,8,5],[58,460,-259,6,0,11,6],plate]);
   add('brachio','Cleidocephalicus · cervical',null,null,.14,.12,[
    [5,564,-214,0,17,-6,1],[43,520,-231,0,13,15,4],[56,456,-235,2,6,15,5],plate]);
   add('omo','Omotransversarius','atlas',scap,.09,.14,[
    [41,572,-231,1,0,1,.6],[48,547,-223,2,0,8,4],[62,465,-211,2,0,10,5],[76,395,-211,1,0,7,3],[71,375,-205,0,3,1,1]]);
   add('trapezius','Trapezius · cervical',null,scap,.17,.16,[
    [5,529,-190,0,46,-28,1],[36,497,-189,1,31,-10,3],[66,462,-186,1,16,-3,3],
    [78,423,-189,1,15,7,2],[68,397,-194,0,3,2,1]]);
   add('trapezius','Trapezius · thoracic',null,scap,.21,.2,[
    [4,486,-124,0,0,56,1],[36,476,-137,0,0,45,3],[63,452,-150,0,3,33,4],
    [72,430,-164,0,10,19,2],[63,418,-175,0,2,1,.6]]);
   add('rhomboid','Rhomboideus capitis','skull',scap,.12,.08,[
    [12,623,-259,3,0,0,1],[20,591,-210,5,3,4,3],[31,514,-201,6,3,5,4],[36,447,-182,2,1,2,1]]);
   add('rhomboid','Rhomboideus cervicis',null,scap,.12,.05,[
    [4,525,-204,0,36,-17,1],[20,503,-187,1,24,-24,5],[31,481,-170,3,10,-15,5],[36,455,-169,1,0,-1,1]]);
   add('rhomboid','Rhomboideus thoracis','vertebrae-thoracic_t4',scap,.08,.04,[
    [4,474,-139,0,0,.6,.2],[15,487,-139,0,0,42,3],[27,471,-145,0,0,18,4],[31,462,-151,0,0,5,1]]);
   add('latissimus','Latissimus dorsi',null,hum,.33,.28,[
    [1.4,484,-1,0,-2,99,.65],[27,477,-21,0,-4,97,1.5],[53,465,-49,0,-10,90,3],[76,417,-92,0,-7,67,7],
    [78,368,-134,0,9,39,7],[52,342,-174,-6,10,6,4],[45,323,-196,0,8,-3,2],[54,312,-204,0,6,-3,1.2]]);
   add('superficial','Descending pectoral','manubrium',hum,.07,.17,[
    [6,365,-189,0,-3,4,1],[14,347,-209,0,-8,13,4],[34,332,-232,0,-14,7,6],[52,323,-236,0,-8,4,4],[62,321,-230,0,-6,2,1]]);
   add('superficial','Transverse pectoral','sternum_s2',hum,.06,.15,[
    [5,346,-159,0,-2,4,1],[14,328,-176,0,-10,14,5],[33,308,-199,0,-15,9,6],[50,302,-221,0,-8,4,4],[63,302,-217,0,-4,1.5,.8]]);
   add('deep','Deep pectoral · lesser tubercle','sternum_s5',hum,.08,.14,[
    [5,304,-99,0,-2,4,1],[17,291,-126,0,10,24,5],[29,307,-166,0,18,30,9],
    [30,330,-203,0,11,15,6],[37,350,-218,0,3,2,1]]);
   add('deep','Deep pectoral · greater tubercle','sternum_s4',hum,.07,.26,[
    [5,318,-119,0,-2,3,1],[15,306,-148,0,8,23,4],[25,323,-196,0,10,15,6],
    [34,349,-237,0,7,4,3],[45,359,-246,0,5,1,2],[56,358,-241,0,2,0,1]]);
   const neck=[[22,513,-270],[23,480,-263],[23,455,-250],[23,437,-230],[24,430,-207]];
   neck.forEach(([x,y,z],i)=>{
    const key=i===4?'vertebra-c7':'vertebrae-cervical_c'+(3+i);
    add('serratus','Serratus cervicis · C'+(i+3),key,scap,.06,.07,[
     [x,y,z,0,1,.5,.4],[32,y+(i<2?0:8),z+(i===0?10:4),0,i===3?2:i===0?4:5,i>=3?-3:4,1.5],[25,458-i*2,-205+i*3,0,7,i===4?-4:5,2],[33,445-i,-183+i*5,0,.65,.6,.2]]);
   });
   const ribs=[[30,437,-198],[31,435,-179],[31,436,-159],[33,435,-142],[34,436,-127],[53,389,-95],[55,394,-79],[58,395,-60]];
   ribs.forEach(([x,y,z],i)=>{
    const middle=i<5?[[i?27:28,448,z+(i===0?10:i===1?8:i===2?5:0),0,i<3?1.2:2,i<3?-.8:1,.8]]:[[x+7,417,z-5,0,6,9,3],[46,451,z-10,0,4,7,3],[28,453,i===7?-110:-118,0,4,2,1.5]];
    add('serratus','Serratus thoracis · rib '+(1+i),'ribs_'+(1+i),scap,.05,.04,[
     [x,y,z,0,1,i===0 ? .5:1,.2],...middle,[30,450,-160+i*5,0,1,1,.3]]);
   });
   // Pelvic limb. Keep the sublumbar stabilizers separate from the hip flexor.
   // Ultrasound reference for the free segment, PMC12983956. Fit the
   // start independently on each side along the curved insertion path.
   const tip=pin(bone(fem),v(45,392,221)),bend=v(38,388,214);
   const start=bend.clone().addScaledVector(v(34,390,193).sub(bend).normalize(),.0135-bend.distanceTo(tip));
   const join=[sign*start.x*1000,start.y*1000,start.z*1000,3.25,1,0,2.2];
   add('iliopsoas','Psoas major','vertebrae-lumbar_l2',null,.09,.17,[
    [12,435,52,3,0,0,1],[16,419,83,8,1,0,6],[20,407,121,10,1,0,8],
    [27,397,162,10,2,0,8],[32,390,193,5,1,0,4],[35,388,204,4,1,0,3.3],join]);
   add('iliopsoas','Iliacus',hip,null,.04,.23,[
    [28,424,161,1,0,.2,.3],[31,414,160,9,2,3,5],[35,399,174,9,3,4,6],[39,392,193,5,1,0,4],[40,390,204,4,1,0,3],join]);
   add('iliopsoas','Common iliopsoas tendon',null,fem,1,1,[
    join,[38,388,214,2,1,0,1.6],[45,392,221,0,2,0,.8]]);
   add('minor','Psoas minor','vertebrae-thoracic_t13',hip,.08,.43,[
    [6,442,5,2,0,0,1],[7,432,42,5,0,0,4],[8,411,113,5,0,0,5],[13,401,168,3,1,0,1.5],[23,402,205,2,0,0,.8]]);
   add('quadratus','Quadratus lumborum','ribs_13',hip,.12,.12,[
    [27,441,9,1,0,0,.4],[28,433,44,7,1,0,4],[31,420,99,7,1,0,5],[33,420,129,5,2,0,3],[36,426,145,2,1,0,1]]);
   add('gluteal','Superficial gluteal','sacrum',fem,.14,.38,[
    [16,446,205,.5,0,1,.3],[36,454,219,3,1,16,5],[62,438,226,2,2,18,7],
    [77,411,226,0,0,10,3],[66,386,220,0,0,5,1]]);
   add('piriformis','Piriformis','sacrum',fem,.11,.22,[
    [15,443,208,1,0,2,1],[32,441,208,1,1,8,4],[51,433,217,1,1,9,5],[63,423,221,1,1,5,1.2]]);
  }
  return parts;
 }
// Work on private position/index buffers. BVH construction can reorder triangles.
 const identity=new THREE.Matrix4();
 function auditGeometry(mesh,BVH){
  const g=new THREE.BufferGeometry(),src=mesh.geometry,p=src.attributes.position;
  const a=new THREE.BufferAttribute(new Float32Array(p.count*3),3),v=V3();
  for(let i=0;i<p.count;i++){
   v.fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld).multiplyScalar(1000);
   a.setXYZ(i,v.x,v.y,v.z);
  }
  g.setAttribute('position',a);
  if(src.index)g.setIndex(src.index.clone());
  g.computeBoundingBox();
  g.boundsTree=new BVH(g);
  return g;
 }
 function contact(a,b){
  return a.boundingBox.intersectsBox(b.boundingBox)&&a.boundsTree.intersectsGeometry(b,identity);
 }
 function gap(a,b){
  const result=a.boundsTree.closestPointToGeometry(b,identity,{}, {},.001);
  if(!Number.isFinite(result?.distance))throw Error('Invalid surface distance');
  return +result.distance.toFixed(3);
 }
 function expectedKeys(){
  const keys=[];
  for(const name of guide.keys()){
   const candidate=name.startsWith(cctPrefix)||Object.hasOwn(shoulderSpecs,name)||Object.hasOwn(elbowFits,name)||Object.hasOwn(forearmFits,name);
   const base='dog_muscular_'+name+(candidate?'_candidate':'');
   keys.push(...(name==='diaphragm'?[base]:[base+'_L',base+'_R']));
  }
  return keys;
 }
 function targetsFor(key){
  const card=description(key),suffix=key.match(/_[LR]$/)?.[0]||'';
  const bone=name=>'dog_skeletal_'+name+(/^(skull|mandible|sacrum|manubrium|atlas|vertebra-|vertebrae-lumbar_|sternum_)/.test(name)?'':suffix);
  if(card?.links)return card.links.map(name=>[key.includes(wrap)&&name==='tarsus'?'Context':'Continuity',name==='tarsus'?bone(name):
   'dog_muscular_'+(connections[name]?cctPrefix+name+'_candidate':name)+suffix]);
  // A distal attachment through fascia or another segment can be far from
  // the muscle belly. Keep those landmarks for orientation only.
  return card?.targets.split(' ').flatMap((names,i)=>names==='-'?[]:
   names.split(',').map(name=>{
    // The lateral forelimb slips end on the common tendons. The independent
    // path audit tests all three joins before those tendons continue to P3.
    const indirect=(i&&stem(key)==='extensor-digitorum-lateralis-thoracic')||
     (i&&/via fascia/.test(card.fields.Insertion))||
     (i&&name==='tarsus'&&/^(gastrocnemius|flexor-digitorum-superficialis-pelvic)/.test(stem(key)))||
     name==='vertebra-l1'||name.startsWith('vertebrae-lumbar_');
    return [indirect?'Context':i?'Insertion':'Origin',bone(name)];
   }))||[];
 }
 // Review-only bridges. World coordinates are metres. The study guides identify
 // the bones and landmarks, not the precise footprints on this individual.
 const attachmentNames={rootsFore:'Forelimb origins and junctions',rootsHind:'Hindlimb origins and junctions',
  hind:'Hock and hind paw',paw:'Carpus and forepaw',flexors:'Elbow flexors',triceps:'Triceps',quadriceps:'Quadriceps and patellar ligament',heel:'Calcaneal attachments'};
 function attachmentPlan(meshes,region,side){
  if(region.startsWith('roots')){
   const hind=region==='rootsHind';
   if(hind&&cctRecords.get(side)?.manual)throw Error('Origins require the default heel landmark');
   const paths=[...paws.values()].filter(p=>p.region===(hind?'hind':'paw')).flatMap(p=>p.origins).filter(r=>r.key.endsWith('_'+side));
   if(paths.length!==(hind?11:9))throw Error('Incomplete origin model');
   return paths.map(r=>({...r,geometry:r.geometry.clone()}));
  }
  if(region==='paw'||region==='hind'){
   if(region==='hind'&&cctRecords.get(side)?.manual)throw Error('Hind paw requires the default heel landmark');
   const paths=[...paws.values()].filter(p=>p.region===region).flatMap(p=>p.branches).filter(r=>r.key.endsWith('_'+side));
   const count=region==='hind'?17:15;
   if(paths.length!==count||paths.some(r=>!meshes.has(r.from)||(!r.endPath&&!meshes.has(r.to))))throw Error('Incomplete paw model');
   return paths.map(r=>({...r,geometry:r.geometry.clone()}));
  }
  const routes=[],surfaces=new Map(),med=side==='L'?1:-1;
  const bone=name=>'dog_skeletal_'+name+'_'+side,muscle=name=>'dog_muscular_'+name+'_'+side;
  function surface(key){
   if(!surfaces.has(key)){
    if(!meshes.has(key))throw Error('Missing '+readable(key));
    surfaces.set(key,worldSurface(meshes.get(key)));
   }
   return surfaces.get(key);
  }
  const project=(key,p)=>closestSurface(surface(key),p);
  const ring=16,steps=24;
  function add(name,from,to,origin,end,width,via=[]){
   const key=region+'_'+name+'_'+side;
   const length=origin.distanceTo(end);
   if(!Number.isFinite(length)||length<.0001)throw Error('No room for a bridge at '+label(name));
   const r=Math.min(width*.001,length*.38),d=r*.57;
   const geometry=cctSweep([origin,...via,end],[r*1.05,r*.82,r],[d,d*.92,d],{
    rings:steps,sides:ring,startSurface:from?surface(from):null,endSurface:to?surface(to):null});
   routes.push({key,name,from,to,origin,end,geometry,ring});
  }
  if(region==='flexors'){
   const radius=bone('radius'),ulna=bone('ulna'),box=surface(radius).box;
   const L=box.getSize(V3()).y;
   // Search the medial face just distal to the radial head. The ulnar
   // tuberosity is on the craniomedial aspect below the coronoid region.
   function proximal(key,level,cranial){
    const y=box.max.y-level*L;
    return extremeInBand(surface(key),y,.008*L,new THREE.Vector3(med,0,cranial?-0.48:.25));
   }
   for(const [id,level,r,u] of [['biceps-brachii',.14,1.2,1.85],['brachialis',.112,1.05,1.15]]){
    const src=muscle(id),rad=proximal(radius,level,false),uln=proximal(ulna,level-.01,true);
    const start=project(src,rad);
    add(id+'-radial',src,radius,start,project(radius,start),r);
    add(id+'-ulnar',src,ulna,project(src,uln),uln,u);
   }
  }else if(region==='triceps'){
   const target=bone('ulna'),ulna=surface(target),L=ulna.box.getSize(V3()).y;
   const foot=extreme(ulna,new THREE.Vector3(0,1,.4));
   const hub=offset(foot,0,.024*L,.018*L);
   for(const head of ['long','lateral','medial']){
    const src=muscle('triceps-brachii_'+head);
    add(head+'-head',src,null,project(src,hub),hub,head==='long'?2.7:1.9);
   }
   add('common-triceps-tendon',null,target,hub,foot,3.6);
  }else if(region==='quadriceps'){
   const target=bone('patella'),pat=surface(target),L=pat.box.getSize(V3()).y;
   const c=pat.box.getCenter(V3());
   const base=project(target,offset(c,0,L,-.33*L)),apex=project(target,offset(c,0,-L,-.25*L));
   const hub=offset(base,0,L*.40,-L*.21);
   for(const head of ['rectus-femoris','vastus-lateralis','vastus-medialis','vastus-intermedius']){
    const src=muscle('quadriceps-femoris_'+head);
    add(head,src,null,project(src,offset(hub,0,L*.32,-L*.4)),hub,head==='rectus-femoris'?3:2.2);
   }
   add('quadriceps-tendon',null,target,hub,base,4.2);
   const tibia=bone('tibia'),tib=surface(tibia),span=tib.box.getSize(V3()).y;
   const tuber=extremeInBand(tib,tib.box.max.y-.12*span,.025*span,new THREE.Vector3(0,0,-1));
   add('patellar-ligament',target,tibia,apex,tuber,3.6,[offset(mix(apex,tuber,.55),0,0,-.08*L)]);
  }else if(region==='heel'){
   const rec=cctRecords.get(side);
   if(!rec)throw Error('Missing calcaneal candidates');
   for(const part of cctPlan(rec).filter(p=>p.endSurface)){
    const key=muscle(cctPrefix+part.name+'_candidate');
    routes.push({key,name:part.name,to:bone('tarsus'),end:part.pts.at(-1),ring:24,existing:true,
     manual:rec.manual,geometry:meshes.get(key).geometry});
   }
  }
  return routes;
 }
 function extremeInBand(surface,y,band,direction){
  const pts=surface.pts.filter(p=>Math.abs(p.y-y)<=band);
  if(!pts.length)throw Error('Landmark region missing');
  return extreme({pts},direction);
 }
 // Measure the displayed candidates independently of the atlas gap checks.
 // Ring contact is a construction check, not confirmation of a landmark.
 function auditAttachments(meshes,geom,BVH){
  const rows={},errors=[];
  for(const side of ['L','R'])for(const region in attachmentNames){
   let routes=[];
   try{
    routes=attachmentPlan(meshes,region,side);
    const parts=new Map(routes.map(r=>[r.key,r.existing?geom.get(r.key):
     auditGeometry({geometry:r.geometry,matrixWorld:identity},BVH)]));
    const trunk=routes.find(r=>!r.from&&!r.existing);
    for(const r of routes){
     const g=parts.get(r.key),p=g.attributes.position,tri=new THREE.Triangle(),v=V3();
     function rimGap(surface,start){
      const tree=surface.boundsTree;
      let worst=0;
      for(let i=start;i<start+r.ring;i++){
       const mm=tree.closestPointToPoint(v.fromBufferAttribute(p,i)).distance;
       if(!Number.isFinite(mm))throw Error('Invalid footprint distance');
       worst=Math.max(worst,mm);
      }
      return worst;
     }
     const flags=[],indices=[],shaft=new THREE.BufferGeometry();
     let area=Infinity;
     // Omit the end caps and triangles incident on a terminal ring.
     for(let i=0;i<g.index.count;i+=3){
      const face=[g.index.getX(i),g.index.getX(i+1),g.index.getX(i+2)];
      tri.setFromAttributeAndIndices(p,...face);
      area=Math.min(area,tri.getArea());
      if(face.every(j=>j>=r.ring&&j<p.count-r.ring))indices.push(...face);
     }
     if(!(area>0))flags.push('Degenerate face');
     shaft.setAttribute('position',p);shaft.setIndex(indices);shaft.computeBoundingBox();
     shaft.boundsTree=new BVH(shaft);
     const crossings=[];
     for(const [key,b] of geom)if(key.startsWith('dog_skeletal_')&&contact(shaft,b))crossings.push(key);
     if(r.stump)for(const peer of routes){
      // Test a branch against its parent with the branch's fitted rim excluded.
      if(peer===r||peer.startPath===r.key||peer.to===r.key)continue;
      if(contact(shaft,parts.get(peer.key)))crossings.push(peer.key);
     }
     shaft.dispose();
     if(crossings.length)flags.push('Shaft crosses '+crossings.map(readable).join(', '));
     const proximal=r.stump?auditGeometry(r.stump,BVH):geom.get(r.from);
     const distal=r.toe?auditGeometry(r.toe,BVH):parts.get(r.to)||geom.get(r.to);
     const startMm=r.from?rimGap(proximal,0):null,endMm=r.to?rimGap(distal,p.count-r.ring):null;
     if(r.toe){
      const others=auditGeometry(r.others,BVH);
      if(contact(g,others))flags.push(r.to.includes('_metacarpus_')?'Contact with another metacarpal':'Contact with a different phalanx');
      others.dispose();distal.dispose();
     }
     if(r.stump)proximal.dispose();
     const junctionMm=r.to?null:gap(g,parts.get(trunk.key));
     if(startMm>.05||endMm>.05||junctionMm>.05)flags.push('Connection gap over 0.05 mm');
     rows[r.key]={status:'Unconfirmed',existing:!!r.existing,manual:!!r.manual,from:r.from||null,
      to:r.to||trunk.key,startPath:r.startPath,originRegion:r.key.startsWith('origin_')?r.name:undefined,landmarkMm:r.end.toArray().map(x=>x*1000),samplesPerRim:r.ring,
      startMm,endMm,junctionMm,minAreaMm2:area,crossings,flags};
    }
   }catch(e){errors.push(attachmentNames[region]+' '+side+' · '+e.message);}
   finally{for(const r of routes)if(!r.existing)r.geometry.dispose();}
  }
  return {rows,errors};
 }
 function girdleEnd(part,end){
  const p=part.geometry.attributes.position;
  return V3().fromBufferAttribute(p,p.count-2+end);
 }
 function girdleRim(part,end){
  const p=part.geometry.attributes.position,offset=end?p.count-2-girdleSides:0;
  const rim=Array.from({length:girdleSides},(_,j)=>V3().fromBufferAttribute(p,offset+j));
  return [...rim,girdleEnd(part,end)].map(v=>v.multiplyScalar(1000));
 }
 function disposeGirdle(r){
  for(const g of [r.geometry,r.belly,r.connective,r.trace?.geometry])g?.dispose();
 }
 function auditInterface(part,band,bones,BVH){
  const {belly,connective}=part;
  const tri=new THREE.Triangle(),contacts=[],v=V3(),w=V3(),crossings=[],flags=[];
  let maxGapMm=0,minAreaMm2=Infinity,traceGapMm=0;
  for(let i=0;i<band.contactCount;i++){
   const a=connective.index.getX(band.contactStart+i);
   const b=belly.index.getX(band.bodyStart+i+2-2*(i%3));
   v.fromBufferAttribute(connective.attributes.position,a);w.fromBufferAttribute(belly.attributes.position,b);
   maxGapMm=Math.max(maxGapMm,1000*v.distanceTo(w));contacts.push(a);
   if(i%3===2){
    tri.setFromAttributeAndIndices(connective.attributes.position,contacts[i-2],contacts[i-1],a);
    minAreaMm2=Math.min(minAreaMm2,tri.getArea()*1e6);
   }
  }
  const surface=new THREE.BufferGeometry();
  surface.setAttribute('position',connective.attributes.position);surface.setIndex(contacts);
  const sheet=auditGeometry({geometry:surface,matrixWorld:identity},BVH);
  for(const [k,g] of bones)if(k.startsWith('dog_skeletal_')&&contact(sheet,g))crossings.push(k);
  for(const p of band.trace){
   const mm=sheet.boundsTree.closestPointToPoint(p.clone().multiplyScalar(1000)).distance;
   traceGapMm=Math.max(traceGapMm,mm);
  }
  surface.dispose();sheet.dispose();
  if(!(minAreaMm2>0))flags.push('Collapsed interface');
  if(!(maxGapMm<=.05&&traceGapMm<=.05))flags.push('Detached interface');
  if(crossings.length)flags.push('Internal bone crossing');
  return {status:'Unconfirmed',kind:band.kind,method:band.method,rangeMm:band.rangeMm,depthMm:band.depthMm,
   contactFaces:contacts.length/3,minAreaMm2,maxGapMm,traceGapMm,crossings,flags};
 }
 function auditGirdles(parts,bones,BVH){
  const rows={};
  for(const part of parts){
   const {key,group,side,from,to,geometry}=part,flags=[],crossings=[];
   const g=auditGeometry({geometry,matrixWorld:identity},BVH);
   const p=g.attributes.position,tri=new THREE.Triangle(),shaft=new THREE.BufferGeometry(),indices=[];
   let minAreaMm2=Infinity;
   for(let i=0;i<g.index.count;i+=3){
    const a=g.index.getX(i),b=g.index.getX(i+1),c=g.index.getX(i+2);
    tri.setFromAttributeAndIndices(p,a,b,c);
    minAreaMm2=Math.min(minAreaMm2,tri.getArea());
    // Only the first and last rings can form part of a contact patch.
    if(Math.min(a,b,c)>=girdleSides&&Math.max(a,b,c)<p.count-2-girdleSides)indices.push(a,b,c);
   }
   shaft.setAttribute('position',p);shaft.setIndex(indices);shaft.computeBoundingBox();
   shaft.boundsTree=new BVH(shaft);
   for(const [name,b] of bones){
    if(!name.startsWith('dog_skeletal_'))continue;
    if(contact(name===from||name===to?shaft:g,b))crossings.push(name);
   }
   const start=girdleRim(part,0),end=girdleRim(part,1);
   const distance=(k,rim)=>k?Math.max(...rim.map(v=>bones.get(k).boundsTree.closestPointToPoint(v).distance)):null;
   const startMm=distance(from,start),endMm=distance(to,end);
   // Shared soft-tissue rims should coincide even with the skeleton hidden.
   const peer=to?null:parts.find(other=>other.group===group&&other.side===side&&!other.from&&other.to);
   const other=peer&&girdleRim(peer,0);
   const joinMm=peer?Math.max(...end.map((v,i)=>v.distanceTo(other[i]))):null;
   if(!(minAreaMm2>0))flags.push('Degenerate face');
   if(crossings.length)flags.push('Bone crossing');
   if(!to&&!peer)flags.push('Missing connective junction');
   if([startMm,endMm,joinMm].some(d=>d!==null&&!(d<=.05)))flags.push('Gap over 0.05 mm');
   const interfaces=part.bands.map(b=>auditInterface(part,b,bones,BVH));
   if(interfaces.some(b=>b.flags.length))flags.push('Review muscle–tendon interface');
   rows[key]={group,side,status:'Unconfirmed',from,to,peer:peer?.key,startMm,endMm,joinMm,interfaces,lengthMm:part.lengthMm,
    samplesPerEnd:start.length,start:start.at(-1).toArray(),end:end.at(-1).toArray(),minAreaMm2,crossings,flags};
   shaft.dispose();g.dispose();disposeGirdle(part);
  }
  return rows;
 }
 async function inspectAtlas(meshes,BVH,progress){
  const geom=new Map(),rows={},missing=expectedKeys().filter(k=>!meshes.has(k));
  for(const [key,m] of meshes){
   m.updateWorldMatrix(true,false);
   // A generated forearm has no source strand. Audit the entire fitted
   // unit, including the origin and distal paths that connect it to bone.
   const original=m.userData.forearmFit?paws.get(key).combined:m.userData.source;
   geom.set(key,auditGeometry(original?{geometry:original,matrixWorld:m.matrixWorld}:m,BVH));
   rows[key]={status:'Unconfirmed',source:key.includes('_candidate')?'Generated':'Vet Atlas',
    reference:chapters[description(key)?.chapter],targets:[],intersections:[],flags:[]};
  }
  const names=[...geom.keys()].sort();
  for(const [i,key] of names.entries()){
   const a=geom.get(key),row=rows[key];
   if(/_[LR]$/.test(key)){
    const twin=geom.get(key.slice(0,-1)+(key.endsWith('R')?'L':'R'));
    if(!twin)row.flags.push('Missing opposite side');
    else{
     const c=a.boundingBox.getCenter(V3());c.x*=-1;
     row.mirrorOffsetMm=+c.distanceTo(twin.boundingBox.getCenter(V3())).toFixed(2);
     if(row.mirrorOffsetMm>5)row.flags.push('Check bilateral alignment');
    }
   }
   if(!key.startsWith('dog_muscular_'))continue;
   for(const [role,target] of targetsFor(key)){
    const b=geom.get(target);
    if(!b){row.flags.push('Missing '+target);continue;}
    const mm=gap(a,b);
    row.targets.push({role,target,mm});
    if(role!=='Context'&&mm>(role==='Continuity'?1:5))row.flags.push(role+' gap to '+readable(target));
   }
   for(const other of names.slice(i+1)){
    if(contact(a,geom.get(other))){
     row.intersections.push(other);rows[other].intersections.push(key);
    }
   }
   if(i%8===0)await progress(i);
  }
  const checklist=['coracobrachialis','anconeus','flexor-carpi-radialis','pronator-teres','supinator',
   'triceps-brachii_accessory','rhomboideus','flexor-digitorum-superficialis-thoracic',
   'flexor-digitorum-profundus-thoracic','interossei-thoracic'];
  const absent=checklist.filter(name=>!['L','R'].every(side=>meshes.has('dog_muscular_'+name+'_'+side)));
  const junctions={};
  for(const [key,{band,heel,origins}] of paws){
   const {levelsMm,spreadsMm,halfWidthMm,method,trace}=band;
   const data={status:'Unconfirmed',method,levelsMm,spreadsMm,halfWidthMm,contourSegments:trace.length/2};
   if(heel&&!cctRecords.get(key.slice(-1))?.manual){
    const muscle=auditGeometry(origins[0].stump,BVH);
    const p=heel.geometry.attributes.position;
    data.heelPart=heel.part;
    data.rimGapMm=Math.max(...Array.from({length:24},(_,j)=>
     muscle.boundsTree.closestPointToPoint(V3().fromBufferAttribute(p,j).multiplyScalar(1000)).distance));
    muscle.dispose();
   }
   junctions[key]=data;
  }
  return {missing,absent,rows,junctions,extrinsic:auditGirdles(girdleModel(meshes),geom,BVH),attachments:auditAttachments(meshes,geom,BVH)};
 }
 let rigRequest;
 async function loadRig(){
  if(!dog){
   try{dog=await (rigRequest??=getDog());}
   finally{rigRequest=null;}
  }
  return dog;
 }
 const jointPairs={
  elbow:['Elbow','biceps_brachii','triceps_brachii_long'],
  knee:['Stifle','semitendinosus','vastus_lat'],
  ankle:['Hock','tibialis_cranialis','gastrocnemius'],
  shoulder_extend:['Shoulder','deltoideus_acromialis','supraspinatus'],
  hip_extend:['Hip','psoas_major','gluteus_medius'],
  hip_abduct:['Hip abduction','adductor_magnus','gluteus_medius']
 };
 // Link regions, not individual surfaces, across the two differently segmented models.
 function relatedJoint(key){
  const name=stem(key);
  if(priority.arm.test(name))return 'elbow';
  if(priority.shoulder.test(name))return 'shoulder_extend';
  if(name==='adductor')return 'hip_abduct';
  if(priority.hip.test(name))return 'hip_extend';
  if(priority.thigh.test(name)||name==='popliteus')return 'knee';
  if(priority.crus.test(name)||isCctCandidate(key))return 'ankle';
  return '';
 }
 const materialFor=color=>new THREE.MeshStandardMaterial({color,roughness:.8,side:THREE.DoubleSide});
 function createRig({doc,bones,muscles}){
  const group=new THREE.Group(),joints=new Map(),bodies=new Map(),skins=[],rigid=[];
  function vector(node,attr){
   const [x,y,z]=(node.getAttribute(attr)||'0 0 0').trim().split(/\s+/).map(Number);
   return new THREE.Vector3(-y,z,-x);
  }
  // This pinned XML has translation-only body frames at rest.
  for(const node of doc.querySelectorAll('worldbody body')){
   const parent=bodies.get(node.parentElement.getAttribute('name'));
   const pos=vector(node,'pos').add(parent?.pos||V3());
   const body={parent,pos,matrix:new THREE.Matrix4(),axes:[]};
   bodies.set(node.getAttribute('name'),body);
   for(const j of node.querySelectorAll(':scope > joint')){
    const type=j.getAttribute('class'),pair=jointPairs[type];
    if(!pair)continue;
    const name=j.getAttribute('name'),side=name.includes('_L')?'L':'R';
    const [min,max]=doc.querySelector('default[class="'+type+'"] joint').getAttribute('range').split(' ').map(Number);
    const axis=vector(j,'axis').normalize(),pivot=pos.clone().add(vector(j,'pos'));
    const joint={body,name,side,pair,min,max,axis,pivot,type};
    body.axes.push(joint);joints.set(name,joint);
   }
   for(const nodeMesh of node.querySelectorAll(':scope > geom[mesh]')){
    const g=bones.get(nodeMesh.getAttribute('mesh'));
    if(!g)continue;
    const m=new THREE.Mesh(g,materialFor(0xe5d2ad));
    m.matrixAutoUpdate=false;group.add(m);
    const local=pos.clone().add(vector(nodeMesh,'pos'));
    rigid.push({m,body,rest:new THREE.Matrix4().makeTranslation(...local.toArray())});
   }
  }
  for(const [name,g] of muscles){
   const copy=g.clone(),mesh=new THREE.Mesh(copy,materialFor(0xb95f4e));
   mesh.frustumCulled=false;group.add(mesh);
   const binds=g.binds.map(b=>({...b,body:bodies.get(b.name)}));
   if(binds.some(b=>!b.body))throw Error('Unknown body in '+name);
   // SKN bind positions differ slightly from the XML zero pose. Account for
   // that offset in every influence, including those on stationary bodies.
   for(const b of binds)b.offset=b.body.pos.clone().sub(b.bind);
   skins.push({name,mesh,binds,src:g.attributes.position.array,initial:true});
  }
  // Endpoint span measures shortening of a straight chord. Wrapped path
  // lengths and forces require a dynamics engine.
  const spans=new Map();
  for(const tendon of doc.querySelectorAll('spatial[name]')){
   const sites=tendon.querySelectorAll('site[site]');
   if(sites.length<2)continue;
   const points=[sites[0],sites[sites.length-1]].map(ref=>{
    const node=doc.querySelector('site[name="'+ref.getAttribute('site')+'"]');
    const body=bodies.get(node.parentElement.getAttribute('name'));
    return {body,p:vector(node,'pos').add(body.pos)};
   });
   spans.set(tendon.getAttribute('name'),points);
  }
  function span(joint){
   const pair=spans.get('m_'+joint.pair[1]+'_'+joint.side+'_tendon');
   if(!pair)return '';
   const [a,b]=pair.map(({body,p})=>p.clone().applyMatrix4(body.matrix));
   const delta=a.distanceTo(b)-pair[0].p.distanceTo(pair[1].p);
   return ' · Rust endpoint span '+(delta>0?'+':'')+(delta*1000).toFixed(1)+' mm from rest';
  }
  function pose(angles){
   for(const b of bodies.values()){
    b.matrix.copy(b.parent?.matrix||identity);
    b.moving=!!b.parent?.moving;
    for(const j of b.axes){
     const angle=THREE.MathUtils.clamp(angles[j.name]||0,j.min,j.max);
     if(!angle)continue;
     const {x,y,z}=j.pivot;
     b.matrix.multiply(new THREE.Matrix4().makeTranslation(x,y,z))
      .multiply(new THREE.Matrix4().makeRotationAxis(j.axis,angle*Math.PI/180))
      .multiply(new THREE.Matrix4().makeTranslation(-x,-y,-z));
     b.moving=true;
    }
   }
   for(const {m,body,rest} of rigid){
    m.matrix.multiplyMatrices(body.matrix,rest);m.matrixWorldNeedsUpdate=true;
   }
   for(const s of skins){
    const {mesh,src,binds}=s,attr=mesh.geometry.attributes.position,out=attr.array;
    const moving=binds.some(b=>b.body.moving);
    if(!moving&&!s.moved&&!s.initial)continue;
    s.initial=false;
    s.moved=moving;out.set(src);
    for(const {body,ids,weights,offset} of binds){
     const a=body.matrix.elements;
     for(let i=0;i<ids.length;i++){
      const k=3*ids[i],x=src[k]+offset.x,y=src[k+1]+offset.y,z=src[k+2]+offset.z,w=weights[i];
      out[k]+=w*(a[0]*x+a[4]*y+a[8]*z+a[12]-src[k]);
      out[k+1]+=w*(a[1]*x+a[5]*y+a[9]*z+a[13]-src[k+1]);
      out[k+2]+=w*(a[2]*x+a[6]*y+a[10]*z+a[14]-src[k+2]);
     }
    }
    attr.needsUpdate=true;
    if(mesh.visible)mesh.geometry.computeVertexNormals();
   }
  }
  function highlight(joint){
   const [,first,second]=joint.pair;
   for(const {mesh,name} of skins){
    const a=name==='m_'+first+'_'+joint.side,b=name==='m_'+second+'_'+joint.side;
    const fascia=$('fascia').checked&&name.includes('fascia_lata');
    mesh.visible=a||b||fascia||$('rigContext').checked;
    const m=mesh.material;
    m.color.setHex(a?0xbb3a1c:b?0x007a82:fascia?0xe9bc4f:0xb56959);
    m.transparent=!(a||b||fascia);m.opacity=m.transparent?.18:1;m.depthWrite=!m.transparent;
    if(mesh.visible)mesh.geometry.computeVertexNormals();
   }
   $('labLegend').textContent='Rust · '+label(first)+'\nTeal · '+label(second)+'\n'+
    (joint.type==='hip_abduct'?'Adduction and abduction':'Flexion and extension');
  }
  return {group,joints,bodies,skins,pose,highlight,span};
 }
 function cycle(gait,t,joint){
  if(gait==='Joint cycle')return {[joint.name]:Math.sin(t)*Math.min(30,joint.max,-joint.min)};
  const angles={},run=gait==='Run',span=run?28:gait==='Trot'?21:15;
  for(const side of ['L','R']){
   const hind=t+(side==='L'?0:run?.6:Math.PI);
   const fore=hind+(run?2.6:gait==='Walk'?Math.PI/2:Math.PI);
   angles['hip_'+side+'_extend']=span*Math.sin(hind);
   angles['knee_'+side]=-span*(1+Math.cos(hind));
   angles['ankle_'+side]=-span*.6*(1+Math.cos(hind-.4));
   angles['shoulder_'+side+'_extend']=-span*Math.sin(fore);
   angles['elbow_'+side]=-span*(1+Math.cos(fore));
  }
  return angles;
 }
// No Shiny file input. Read photographs in the browser and release them on close.
 function localPhotos(){
  const input=document.createElement('input'),list=$('photoList'),img=$('labPhoto');
  input.type='file';input.accept='.zip,.docx,.jpg,.jpeg,.png,.webp';
  let url,bytes,unzip,version=0;
  function clear(){
   version++;bytes=null;input.value='';list.replaceChildren();
   if(url)URL.revokeObjectURL(url);
   url=null;img.removeAttribute('src');$('photoArea').hidden=true;$('photoStatus').textContent='';
  }
  function display(blob){
   if(url)URL.revokeObjectURL(url);
   url=URL.createObjectURL(blob);img.src=url;
   $('photoArea').hidden=false;$('photoStatus').textContent='Private reference · check species, side and landmarks.';
  }
  list.onchange=()=>{
   try{
    const data=unzip(bytes,{filter:f=>f.name===list.value&&f.originalSize<=32*1024*1024})[list.value];
    if(!data)throw Error();
    display(new Blob([data],{type:'image/'+list.value.split('.').pop().toLowerCase().replace(/^jpg$/,'jpeg')}));
   }catch{clear();$('photoStatus').textContent='Could not read this image.';}
  };
  input.onchange=async()=>{
   const file=input.files[0];
   if(!file)return;
   clear();const id=version;
   try{
    if(/\.(png|jpe?g|webp)$/i.test(file.name)){list.hidden=true;display(file);return;}
    if(file.size>512*1024*1024)throw Error('Use an archive under 512 MiB or choose an individual photo.');
    const {unzipSync}=await import('three/addons/libs/fflate.module.js');
    const buf=await file.arrayBuffer();
    if(id!==version)return;
    unzip=unzipSync;bytes=new Uint8Array(buf);
    const files=[];
    unzip(bytes,{filter:f=>{
     if(!f.name.startsWith('__MACOSX/')&&/\.(png|jpe?g|webp)$/i.test(f.name)&&f.originalSize<=32*1024*1024)files.push(f.name);
     return false;
    }});
    if(!files.length)throw Error('No supported photographs under 32 MiB found.');
    list.hidden=false;
    for(const name of files.sort((a,b)=>a.localeCompare(b,undefined,{numeric:true})))list.add(new Option(name,name));
    list.onchange();
   }catch(e){if(id===version){clear();$('photoStatus').textContent=e.message;}}
  };
  img.onerror=()=>{if(url)$('photoStatus').textContent='This image could not be displayed.';};
  $('choosePhoto').onclick=()=>input.click();$('clearPhoto').onclick=clear;
  return clear;
 }
function prepareSurface(mesh,bone,tendon){
  mesh.updateWorldMatrix(true,false);
  const g=(mesh.userData.baseGeometry||mesh.geometry).clone();
  const m=new THREE.Mesh(g,materialFor(bone?0xdac9ac:tendon?0xe7cf9f:0xb84030));
  m.matrixAutoUpdate=false;m.matrix.copy(mesh.matrixWorld);m.updateMatrixWorld();
  const f=Object.entries(g.attributes).find(([k,v])=>/fibre|fiber/i.test(k)&&v.itemSize===4)?.[1];
  if(f&&!bone){
   const rgb=new Float32Array(3*f.count),color=new THREE.Color(),end=new THREE.Color(0xdfcca2);
   for(let i=0;i<f.count;i++){
    color.setHex(0xb53532).lerp(end,THREE.MathUtils.smoothstep(f.getW(i),.05,.95)).toArray(rgb,3*i);
   }
   g.setAttribute('color',new THREE.BufferAttribute(rgb,3));
   m.userData.fiber=f;
  }
  return m;
 }
 function strands(mesh){
  const f=mesh.userData.fiber,p=mesh.geometry.attributes.position,lines=[];
  const length=new THREE.Box3().setFromObject(mesh,true).getSize(V3()).length()*.017;
  for(let i=0;i<f.count;i+=Math.max(1,Math.floor(f.count/420))){
   const v=V3().fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld);
   const d=V3().fromBufferAttribute(f,i).transformDirection(mesh.matrixWorld);
   if(!d.lengthSq())continue;
   lines.push(v.clone().addScaledVector(d,-length),v.addScaledVector(d,length));
  }
  return new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(lines),
   new THREE.LineBasicMaterial({color:0xffe0a2,transparent:true,opacity:.86}));
 }
 function setupLab(){
  const clearPhotos=localPhotos();
  const modal=$('lab'),plot=$('labPlot'),pick=$('labPick'),world=new THREE.Scene(),atlas=new THREE.Group();
  const camera=new THREE.PerspectiveCamera(35,1,.0001,30),canvas=new THREE.WebGLRenderer({antialias:true});
  canvas.setClearColor(0xeaf0f0);canvas.setPixelRatio(Math.min(devicePixelRatio,2));
  canvas.localClippingEnabled=true;plot.append(canvas.domElement);
  const orbit=new OrbitControls(camera,canvas.domElement);
  const lamp=new THREE.DirectionalLight(0xfffcf5,2.2);lamp.position.set(1,2,3);camera.add(lamp);
  world.add(camera,atlas,new THREE.HemisphereLight(0xffffff,0x786e6d,1.75));
  const meshes=new Map(),hidden=new Set(),bounds=new THREE.Box3();
  let mode,lines,report,rig,playing=false,elapsed=0,last=0,scanId=0,dirty=true;
  const current=()=>rig?.joints.get($('joint').value);
  const mark=()=>{dirty=true;};
  orbit.addEventListener('change',mark);
  function resizePlot(){
   if(!plot.clientHeight||!plot.clientWidth)return;
   canvas.setSize(plot.clientWidth,plot.clientHeight);
   camera.aspect=plot.clientWidth/plot.clientHeight;camera.updateProjectionMatrix();mark();
  }
  new ResizeObserver(resizePlot).observe(plot);
  function focus(center,size,side){
   orbit.target.copy(center);
   const dist=Math.max(.02,size)*1.98/Math.min(1,camera.aspect);
   camera.position.copy(center).add(new THREE.Vector3(side==='R'?dist:-dist,.06*dist,.11*dist));
   orbit.update();mark();
  }
  // Isolate the reconstructions from the original atlas, clipping and movement rig.
  const girdle=new THREE.Group(),flesh=materialFor(0xffffff),context=materialFor(0xcbbfa7);
  flesh.vertexColors=true;flesh.roughness=.62;
  flesh.polygonOffset=true;flesh.polygonOffsetFactor=1;flesh.polygonOffsetUnits=1;
  context.transparent=true;context.opacity=.28;context.depthWrite=false;
  const boundary=new THREE.LineBasicMaterial({color:0x005e58,transparent:true,opacity:.91});
  // Follow the longitudinal mesh columns across the junction. The fine
  // surface grain suggests bundles and does not represent counted fibers.
  const grain=new Uint8Array(512*256*4);
  for(let y=0;y<256;y++)for(let x=0;x<512;x++){
   // Keep the grain continuous along each changing section. Thin pale
   // strands fan into the transition on the two sides of each belly.
   const u=x/512,v=y/255,t=Math.min(v,1-v),edge=t-8/(girdleRings-1);
   const phase=x+Math.sin(14*v+.047*x)+6*(.5-u)*Math.sin(9*v);
   const strand=.5+.5*Math.cos(.59*phase+.8*Math.sin(.22*x));
   const halo=Math.exp(-((edge/.072)**2));
   const level=204+19*strand+9*Math.sin(phase*1.68)+6*Math.cos(phase*2.7)+
    halo*(40*strand-13)+8*Math.sin(.15*phase);
   const value=Math.min(255,level);
   grain.set([value,value,value,255],4*(y*512+x));
  }
  flesh.map=new THREE.DataTexture(grain,512,256);
  flesh.bumpMap=flesh.map;flesh.bumpScale=.00017;
  flesh.map.generateMipmaps=true;flesh.map.minFilter=THREE.LinearMipmapLinearFilter;
  flesh.map.magFilter=THREE.LinearFilter;flesh.map.needsUpdate=true;
  // Let small bundles fade into the adjacent tissue at staggered distances.
  // The teal contour still marks the actual shared mesh edge.
  const intact=flesh.clone();
  intact.onBeforeCompile=shader=>{
   shader.fragmentShader=shader.fragmentShader.replace('#include <color_fragment>',`
    #include <color_fragment>
    float d=min(vMapUv.y,1.0-vMapUv.y)-1.0/6.0;
    float x=vMapUv.x*168.0+sin(vMapUv.x*73.0)+d*4.0;
    float strand=pow(.5+.5*cos(x+sin(x*2.6)),3.0);
    float reach=.035+.035*(.5+.5*cos(x*.31));
    float strength=strand*(1.0-smoothstep(.0,reach,abs(d)));
    vec3 fiber=mix(vec3(.26,.018,.01),vec3(.87,.71,.51),smoothstep(-.007,.01,d));
    diffuseColor.rgb=mix(diffuseColor.rgb,fiber,.55*strength);
   `);
  };
  const translucent=flesh.clone();
  translucent.transparent=true;translucent.opacity=.18;translucent.depthWrite=false;
  const tissue=$('extraTissue');
  // Display a copy on the same skeleton. Keep the atlas candidate and its review independent.
  const shoulderLayer=$('shoulderLayer'),teres=new THREE.Mesh(undefined,materialFor(0x00877d));
  teres.matrixAutoUpdate=false;
  const faded=flesh.clone();
  faded.transparent=true;faded.opacity=.42;faded.depthWrite=false;faded.side=THREE.FrontSide;
  world.add(girdle);
  const region=$('extraRegion'),laterality=$('extraSide'),muscle=$('extraMuscle'),component=$('extraPart');
  const fore={
   trapezius:['Trapezius','Neck midline and supraspinous ligament','Scapular spine','The two thin sheets elevate the scapula. Their broad axial ends represent connective tissue.'],
   rhomboid:['Rhomboideus','Occipital crest, median neck raphe and T1–T7 spines','Dorsal scapular border','Capitis, cervicis and thoracis elevate and stabilize the scapula deep to trapezius.'],
   brachio:['Brachiocephalicus','Mastoid process and dorsal neck midline','Distal cranial humerus','Both head and neck parts meet cleidobrachialis at the fibrous clavicular intersection. Advances the limb.'],
   omo:['Omotransversarius','Wing of atlas','Acromion and distal scapular spine','Advances the limb or bends the neck laterally when the limb is fixed.'],
   latissimus:['Latissimus dorsi',canineSites['latissimus-dorsi'].origin,humeralSite.insertion,'Retracts the limb and flexes the shoulder. The modeled latissimus and teres major candidate still end separately. '+humeralSite.check,humeralSite.reference],
   superficial:['Superficial pectoral','Cranial sternum, sternebrae 1–3','Crest of the greater tubercle','Descending and transverse parts adduct the limb. The canine attachment ends on the proximal humerus.'],
   deep:['Deep pectoral','Ventral sternum','Lesser and greater humeral tubercles','The ascending pectoral adducts the limb. Follow the two paths toward the medial and cranial shoulder.'],
   serratus:['Serratus ventralis','Caudal cervical transverse processes and cranial ribs','Serrated face on the medial scapula','This muscular sling supports the trunk. Select a cervical or rib slip to trace its course.']
  };
  const hind={
   iliopsoas:['Iliopsoas',canineSites.iliopsoas.origin,femoralSite.insertion,'Flexes the hip. The model samples the psoas major origin at L2 only. '+femoralSite.check,femoralSite.reference],
   minor:['Psoas minor','Ventral caudal thoracic and cranial lumbar bodies','Ilium near the iliopubic eminence','This sublumbar muscle tensions the pelvis through a long, thin tendon. It ends before crossing the hip.', 'https://onlinepethealth.com/what-do-we-really-know-about-iliopsoas-strain/'],
   quadratus:['Quadratus lumborum','Caudal thoracic and lumbar region near the last ribs','Iliac crest','A deep lumbar stabilizer. One representative path marks the sublumbar corridor. Segmental slips are omitted.','https://pubmed.ncbi.nlm.nih.gov/34679966/'],
   gluteal:['Superficial gluteal','Sacrum, proximal tail and gluteal fascia','Third trochanter of femur','Related hip extensor and abductor. Its aponeurosis passes under biceps femoris.',chapters[32]],
   piriformis:['Piriformis','Lateral sacrum and first caudal vertebra','Greater trochanter of femur','This deep caudal portion of middle gluteal has a separate tendon. Compare with the superficial gluteal insertion.',chapters[32]]
  };
  const catalogue=()=>region.value==='fore'?fore:hind;
  let extraParts=[];
  function visibleParts(){
   const selection=extraParts.filter(r=>r.side===laterality.value&&Object.hasOwn(catalogue(),r.group)&&
    (!muscle.value||muscle.value===r.group)&&(!component.value||component.value===r.name));
   // Keep the free tendon in view downstream of either contributing belly.
   if(selection.length===1&&selection[0].group==='iliopsoas'&&selection[0].belly&&tissue.value!=='belly'){
    selection.push(extraParts.find(r=>r.group==='iliopsoas'&&r.side===laterality.value&&!r.belly));
   }
   return selection;
  }
  let smallJunction=false;
  function drawGirdleBones(close=smallJunction){
   smallJunction=close;
   const selected=$('extraBones').value,side=laterality.value,front=region.value==='fore';
   const mode=selected==='auto'?(close?'off':'all'):selected;
   const parts=visibleParts(),required=new Set(parts.flatMap(r=>[r.from,r.to]));
   if(parts.some(r=>r.name==='Psoas major'))required.add('dog_skeletal_vertebrae-lumbar_l3');
   if(teres.visible)required.add('dog_skeletal_scapula_'+side);
   const keep=front?/^(scapula|humerus|ribs_|vertebrae-thoracic|vertebrae-cervical|vertebra-c7|atlas|axis|skull|mandible|manubrium|sternum)/:
    /^(os-coxae|femur|sacrum|vertebra-l1|vertebrae-lumbar|vertebrae-thoracic_t1[123]|ribs_1[23]_)/;
   for(const m of girdle.children){
    if(m.material!==context)continue;
    const spine=muscle.value==='latissimus'&&/^dog_skeletal_(vertebrae-thoracic_t[7-9]|vertebrae-thoracic_t1[0-3]|vertebra-l1|vertebrae-lumbar_l[234])$/.test(m.name);
    m.visible=mode==='all'?(spine||keep.test(m.name.slice(13)))&&(!/_[LR]$/.test(m.name)||m.name.endsWith(side)):
     mode==='ends'&&(spine||required.has(m.name));
   }
  }
  function frameGirdle(end){
   drawGirdleBones(false);
   const box=new THREE.Box3(),side=laterality.value;
   if(teres.visible&&end===undefined&&shoulderLayer.value!=='both'){
    box.setFromObject(teres,true);
    return focus(box.getCenter(V3()),box.getSize(V3()).length()*1.15,side);
   }
   for(const r of visibleParts()){
    if(end===undefined)box.union(r.geometry.boundingBox);
    else box.expandByPoint(girdleEnd(r,end));
   }
   const center=box.getCenter(V3()),span=Math.max(...box.getSize(V3()).toArray());
   const key=muscle.value;
   const inside=['iliopsoas','minor','quadratus','serratus','deep','superficial'].includes(key)||
    (key==='latissimus'&&end===1);
   const angle=({deep:-.44,superficial:-1,brachio:-.46,gluteal:.92,piriformis:.85,serratus:.42})[key]??.16;
   const lateral=key==='superficial'?(side==='L'?-.1:.1):(side==='L'?-1:1)*(inside?-1:1);
   const direction=V3().set(lateral,inside?-.46:.14,angle).normalize();
   // Fit against the actual camera plane, including portrait windows and oblique views.
   const right=V3().crossVectors(camera.up,direction).normalize(),up=V3().crossVectors(direction,right);
   const scale=1.18/Math.tan(THREE.MathUtils.degToRad(camera.fov/2)),v=V3();
   let distance=(end===undefined ? .064:1.95*(span+.048))/Math.min(1,camera.aspect);
   if(end===undefined)for(const r of visibleParts()){
    const p=r.geometry.attributes.position;
    for(let i=0;i<p.count;i++){
     v.fromBufferAttribute(p,i).sub(center);
     distance=Math.max(distance,v.dot(direction)+scale*Math.max(Math.abs(v.dot(up)),Math.abs(v.dot(right))/camera.aspect));
    }
   }
   orbit.target.copy(center);
   camera.position.copy(center).addScaledVector(direction,distance);orbit.update();mark();
  }
  function showInterface(end){
   const parts=visibleParts().filter(r=>r.bands.length);
   if(!parts.length)return;
   const box=new THREE.Box3(),band=parts[0].bands[end];
   for(const r of parts)box.union(r.bands[end].bounds);
   const center=box.getCenter(V3()),span=box.getSize(V3()).length();
   const direction=band.normal.clone();
   if(direction.dot(camera.position.clone().sub(orbit.target))<0)direction.negate();
   if(muscle.value==='latissimus'&&!end)direction.set(laterality.value==='L'?-1:1,1.45,.12).normalize();
   // The scapula and ribs can obscure small slips in the regional view.
   const key=muscle.value;
   // Keep the atlas wing visible at the omotransversarius origin.
   const close=parts.length===1&&(key==='serratus'||(span<=.013&&
    (['rhomboid','quadratus','trapezius'].includes(key)||(key==='omo'&&end===1))));
   drawGirdleBones(close);
   const scale=close?THREE.MathUtils.clamp(span/.014,.21,1):1;
   const size=scale*Math.max(key==='iliopsoas'&&end ? .047:.024,1.26*span,band.depthMm*.003);
   orbit.target.copy(center);
   camera.position.copy(center).addScaledVector(direction,1.95*size/Math.min(1,camera.aspect));
   orbit.update();mark();
   const [a,b]=band.rangeMm.map(x=>x.toFixed(1));
   $('extraDetail').textContent=parts.length===1?
    band.kind+' · The visible junction spans '+a+'–'+b+' mm from this end along the model. '+band.method+'.':
    'Showing '+parts.length+' attachment zones together. Select one part for its estimated span.';
  }
  function drawGirdle(refit=true){
   const side=laterality.value,front=region.value==='fore',key=muscle.value,card=catalogue()[key];
   const compare=mode==='Extrinsic'&&key==='latissimus'&&
    ['major','minor'].every(k=>meshes.has('dog_muscular_teres-'+k+'_candidate_'+side));
   $('shoulderCompare').hidden=!compare;
   if(compare){
    const lat=extraParts.find(r=>r.group==='latissimus'&&r.side===side);
    const anchor=shoulderRecords.get('teres-major|'+side).points[3];
    const mm=1000*girdleEnd(lat,1).distanceTo(anchor);
    $('shoulderGap').textContent='Model endpoint centers are '+mm.toFixed(1)+' mm apart. The shared tendon remains unresolved.';
   }
   if(!compare)shoulderLayer.value='latissimus';
   const minor=shoulderLayer.value==='minor',solo=minor||shoulderLayer.value==='teres';
   const candidate=minor?'teres-minor':'teres-major';
   teres.visible=shoulderLayer.value!=='latissimus';
   if(teres.visible){
    const source=meshes.get('dog_muscular_'+candidate+'_candidate_'+side);
    teres.geometry=source.geometry;
    teres.material.color.setHex(minor?0x77449d:0x00877d);
    teres.matrix.copy(source.matrixWorld);teres.matrixWorldNeedsUpdate=true;
   }
   const visible=visibleParts();
   const show=tissue.value;
   for(const r of extraParts){
    const on=visible.includes(r);
    r.mesh.visible=on&&!solo;
    if(r.group==='latissimus')r.outer.material=teres.visible?faded:intact;
    const divided=on&&r.bands.length>0;
    r.trace.visible=divided&&$('extraTrace').checked;
    r.outer.visible=on&&(show==='intact'||(!r.belly&&(show!=='belly'||visible.length===1)));
    if(r.belly){
     r.body.material=show==='inside'?translucent:flesh;
     r.body.visible=divided&&(show==='inside'||show==='belly');
     r.tip.visible=divided&&(show==='inside'||show==='tendon');
    }
   }
   const onlyTendon=visible.length===1&&!visible[0].bands.length;
   tissue.disabled=solo||onlyTendon;
   $('extraTrace').disabled=solo||onlyTendon;
   $('extraZoom').hidden=onlyTendon;
   if(refit)$('extraDetail').textContent=onlyTendon?
    'Free tendon · '+visible[0].lengthMm.toFixed(1)+' mm along the model. Ultrasound reference median 13.5 mm. Select Iliacus or Psoas major to inspect the junction.':
    'Select a junction. Distances follow the estimated centerline.';
   $('extraNote').textContent=card?card[3]:front?'Select a muscle to see what connects the trunk and neck to the thoracic limb.':
    'Iliopsoas crosses the hip. Psoas minor and quadratus lumborum end on the pelvis. The two gluteal views show related sacral attachments.';
   if(solo){
    const site=canineSites[candidate];
    $('extraNote').textContent=site.origin+' → '+site.insertion+'. '+site.check;
   }
   $('minorCaution').hidden=!minor;
   $('extraInfo').hidden=!card||solo;
   const part=(component.value||visible.length===1)&&visible[0];
   $('extraRoute').hidden=!part;
   $('extraShape').hidden=!part||!skinProfiles[part.name];
   if(part){
    let start=part.from&&readable(part.from);
    if(!start){
     if(key==='brachio')start=part.to?'Clavicular intersection':'Neck midline';
     if(key==='trapezius')start=part.name.endsWith('cervical')?'Neck midline':'Supraspinous ligament';
     if(key==='iliopsoas')start='Iliopsoas junction';
     if(!start)start=part.bands[0].kind;
    }
    const joint=key==='iliopsoas'?'Common iliopsoas tendon':'Clavicular intersection';
    if(part.name==='Psoas major')start='L2 anchor';
    $('extraRoute').textContent=(partSite(part.name)?'Model · ':'')+start+' → '+(part.to?readable(part.to):joint);
   }
   if(card){
    const site=part&&partSite(part.name);
    $('extraStart').textContent=site?.origin||card[1];$('extraEnd').textContent=card[2];$('extraRef').href=card[4]||chapters[9];
   }
   const title=teres.visible?shoulderLayer.selectedOptions[0].text:component.value||card?.[0]||region.selectedOptions[0].text;
   $('labCaption').textContent=(side==='L'?'Left':'Right')+' · '+title+' · Estimate';
   if(refit)frameGirdle();else{drawGirdleBones();mark();}
  }
  function chooseGroup(){
   component.replaceChildren(new Option('All parts',''));
   for(const r of extraParts)if(r.group===muscle.value&&r.side==='L')component.add(new Option(r.name,r.name));
   $('extraPicker').hidden=component.options.length<3;
   drawGirdle();
  }
  function chooseRegion(){
   muscle.replaceChildren(new Option('All muscles',''));
   for(const [id,[title]] of Object.entries(catalogue()))muscle.add(new Option(title,id));
   chooseGroup();
  }
  function openGirdle(){
   if(!extraParts.length){
    girdle.add(teres);
    extraParts=girdleModel(meshes);
    for(const r of extraParts){
     r.mesh=new THREE.Group();r.mesh.name=r.key;girdle.add(r.mesh);
     r.outer=new THREE.Mesh(r.geometry,r.belly?intact:flesh);
     const vertices=r.bands.flatMap(b=>b.trace);
     r.trace=new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(vertices),boundary);
     r.trace.renderOrder=3;r.mesh.add(r.outer,r.trace);
     if(r.belly){
      r.body=new THREE.Mesh(r.belly,flesh);r.tip=new THREE.Mesh(r.connective,flesh);
      r.mesh.add(r.body,r.tip);
     }
    }
    for(const [key,m] of meshes)if(key.startsWith('dog_skeletal_')){
     const copy=new THREE.Mesh(m.geometry,context);
     copy.name=key;copy.matrixAutoUpdate=false;copy.matrix.copy(m.matrixWorld);girdle.add(copy);
    }
    chooseRegion();
   }else drawGirdle();
  }
  function example(area){
   const forelimb=area==='fore';
   region.value=area;chooseRegion();
   muscle.value=forelimb?'latissimus':'iliopsoas';chooseGroup();
   component.value=forelimb?'Latissimus dorsi':'Psoas major';
   tissue.value='intact';
   $('extraBones').value='ends';$('extraTrace').checked=true;
   drawGirdle();showInterface(1);
   modal.querySelector('aside').scrollTop=0;
  }
  $('extraFore').onclick=()=>example('fore');
  $('extraHind').onclick=()=>example('hind');
  shoulderLayer.onchange=()=>drawGirdle(false);
  function compareShoulder(insertion){
   shoulderLayer.value='both';tissue.value='intact';
   $('extraBones').value='ends';drawGirdle(false);
   if(insertion)return frameGirdle(1);
   const box=new THREE.Box3().setFromObject(teres,true);
   focus(box.getCenter(V3()),box.getSize(V3()).length()*1.15,laterality.value);
  }
  $('shoulderCourse').onclick=()=>compareShoulder(false);
  $('shoulderEnds').onclick=()=>compareShoulder(true);
  region.onchange=chooseRegion;muscle.onchange=chooseGroup;
  component.onchange=laterality.onchange=drawGirdle;
  $('extraBones').onchange=$('extraTrace').onchange=tissue.onchange=()=>drawGirdle(false);
  $('extraProximal').onclick=()=>showInterface(0);$('extraDistal').onclick=()=>showInterface(1);
  $('extraOrigin').onclick=()=>frameGirdle(0);$('extraInsertion').onclick=()=>frameGirdle(1);
  function fit(){
   if(mode==='Assess'&&assessCurrent)return focusAssessment();
   if(mode==='Extrinsic')return frameGirdle();
   if(routes.length)return fitAttachments();
   const box=mode==='Dissect'?bounds:new THREE.Box3().setFromObject(mode==='Move'?rig.group:meshes.get(pick.value),true);
   focus(box.getCenter(V3()),Math.max(...box.getSize(V3()).toArray()),mode==='Move'?current().side:pick.value.slice(-1));
  }
  const attachments=$('attachments'),slip=$('slip'),links=new THREE.Group();
  world.add(links);
  let routes=[];
  for(const [region,title] of Object.entries(attachmentNames)){
   for(const side of ['L','R'])attachments.add(new Option(title+(side==='L'?' · Left':' · Right'),region+'_'+side));
  }
  const contour=new THREE.LineSegments(new THREE.BufferGeometry(),new THREE.LineBasicMaterial({color:0x005e58}));
  world.add(contour);
  function unitView(){return attachments.value.startsWith('roots');}
  function viewUnit(r,part){
   const unit=paws.get(r.from),side=r.key.slice(-1),sign=side==='L'?-1:1;
   const box=part==='junction'?unit.band.bounds:new THREE.Box3().setFromObject(meshes.get(r.from),true);
   const origin=part==='origin',size=origin ? .043 : Math.max(.056,box.getSize(V3()).length()*1.12);
   focus(origin?r.end:box.getCenter(V3()),size,side);
   const d=camera.position.distanceTo(orbit.target);
   const caudal=/flexor|gastrocnemius|ulnaris-lateralis/.test(r.from);
   const medial=/medial|flexor-carpi/.test(r.from);
   const dir=V3().set(sign*(medial?-1:1),.08,caudal ? .7:-.53);
   if(part==='junction'&&/extensor-carpi-radialis|profundus-pelvic_lateral/.test(r.from))dir.set(sign*.15,0,caudal?1:-1);
   if(origin)dir.set(sign*(medial?-1:1),.12,caudal ? .48:-.23);
   if(origin&&unit.region==='paw')dir.set(sign*(medial?-1:1),.45,caudal ? .38 : .19);
   camera.position.copy(dir.setLength(d)).add(orbit.target);orbit.update();
  }
  function drawUnit(r,show){
   const unit=paws.get(r.from),side=r.from.slice(-1);
   const bones=new Set(unit.origins.map(o=>o.to));
   for(const bone of unit.region==='paw'?['radius','ulna','carpus','metacarpus','phalanges-thoracic']:
    ['tibia','fibula','tarsus','metatarsus','phalanges-pelvic'])bones.add('dog_skeletal_'+bone+'_'+side);
   const extra=new Set();
   if(unit.tail){
    extra.add('dog_muscular_'+cctPrefix+wrap+'_candidate_'+side);
    extra.add(plantarPart+side);
   }
   if(!unit.branches.length){
    const head=r.from.includes('medial')?'medial':'lateral';
    for(const part of [head+'-slip','common-trunk'])extra.add('dog_muscular_'+cctPrefix+'gastrocnemius-'+part+'_candidate_'+side);
   }
   for(const [key,m] of meshes){
    const body=key===r.from,bone=bones.has(key);
    m.visible=(body&&(show||!m.userData.forearmFit))||bone||(show&&extra.has(key));
    if(!m.visible)continue;
    if(body)m.geometry=show?unit.unmounted:m.userData.source;
    if(key===plantarPart+side)m.geometry=unit.tail;
    if(key===unit.heel?.part)m.geometry=unit.heel.geometry;
    const mat=m.material,color=body&&show;
    if(mat.vertexColors!==color){mat.vertexColors=color;mat.needsUpdate=true;}
    mat.color.setHex(color?0xffffff:body?0xa33326:bone?0xdac9ac:0xf2dfb8);
    mat.opacity=bone?(key===r.to ? .56 : .21):1;mat.transparent=bone;mat.depthWrite=!bone;mat.clippingPlanes=[];
    mat.polygonOffset=body;mat.polygonOffsetFactor=1;mat.polygonOffsetUnits=2;
   }
   for(const path of routes){
    const m=links.getObjectByName(path.key);
    m.visible=show&&path.from===r.from;
    m.material.color.setHex(path===r?0x00877e:0xe0b07e);
   }
   contour.visible=show&&$('showBoundary').checked;
   if(contour.visible){
    contour.geometry.dispose();
    contour.geometry=new THREE.BufferGeometry().setFromPoints(unit.band.trace);
   }
   $('focusFoot').disabled=$('focusBand').disabled=!show;
   $('labCaption').textContent=readable(r.from)+(show?' · Estimated':' · Original surfaces');
   $('labSource').textContent='Rest pose · Junction and origin unconfirmed';
   $('attachmentDetail').textContent=show?r.name+' · '+unit.band.method+
    '. Teal marks the selected origin.'+(contour.visible?' The line follows the middle of the transition band.':''):'Original surfaces without the estimates.';
   $('junctionNote').hidden=!show;
   $('junctionNote').textContent=unit.band.spreadsMm.length?
    'Slip lengths scaled to this ulna. Published variation and surface blending make the boundary approximate.':
    'The band follows the estimated taper of the muscle belly into its tendon.';
  }
  function clearAttachments(){
   contour.visible=false;
   for(const m of links.children){m.geometry.dispose();m.material.dispose();}
   links.clear();routes=[];attachments.value='';$('attachmentPanel').hidden=true;
  }
  function fitAttachments(){
   if(unitView())return viewUnit(routes.find(r=>r.key===slip.value),'whole');
   const box=new THREE.Box3();
   for(const r of routes){
    if(slip.value&&r.key!==slip.value)continue;
    if(r.existing)box.expandByPoint(r.end);
    else box.expandByObject(links.getObjectByName(r.key),true);
   }
   const [region,side]=attachments.value.split('_');
   const size=Math.max(slip.value ? .022 : .040,box.getSize(V3()).length()*1.32);
   focus(box.getCenter(V3()),size,region==='flexors'?(side==='L'?'R':'L'):side);
   if(region==='paw'||region==='hind'){
    const dist=camera.position.distanceTo(orbit.target)*.78;
    const plantar=region==='hind'?$('hindFace').value==='plantar':/flexor|ulnaris-lateralis/.test(slip.value);
    const lateral=side==='L'?-1:1;
    const direction=region==='hind'?V3().set(lateral*.26,plantar?-.22:.38,plantar?1:-1):
     V3().set(lateral*.28,.48,plantar?1:-1);
    camera.position.copy(direction.setLength(dist)).add(orbit.target);
    orbit.update();
   }
   if(region==='triceps'||region==='heel'){
    const dist=camera.position.distanceTo(orbit.target);
    camera.position.set(side==='L'?-.6:.6,.3,1).setLength(dist).add(orbit.target);
    orbit.update();
   }
  }
  function drawAttachments(){
   const context=new Set(),selected=routes.find(r=>r.key===slip.value);
   const show=$('showLinks').checked,[region,side]=attachments.value.split('_');
   $('hindView').hidden=region!=='hind';
   $('junctionTools').hidden=!unitView();
   $('focusBand').hidden=!unitView()&&!['paw','hind'].includes(region);
   $('focusBand').disabled=!show;
   $('focusFoot').textContent=unitView()?'Zoom to origin':'Zoom to insertion';
   if(unitView())return drawUnit(selected,show);
   if(region==='hind'){
    for(const bone of ['tibia','fibula'])context.add('dog_skeletal_'+bone+'_'+side);
    context.add('dog_muscular_'+cctPrefix+wrap+'_candidate_'+side);
   }
   if(region==='paw')for(const bone of ['radius','ulna'])context.add('dog_skeletal_'+bone+'_'+side);
   if(region==='quadriceps')context.add('dog_skeletal_femur_'+side);
   if(region==='heel')context.add('dog_muscular_'+cctPrefix+wrap+'_candidate_'+side);
   for(const r of routes){
    if(r.from)context.add(r.from);
    if(r.to)context.add(r.to);
    const m=r.existing?meshes.get(r.key):links.getObjectByName(r.key);
    if(r.existing)context.add(r.key);
    m.visible=show;
    if(region==='hind'||region==='paw'){
     const fade=!!selected&&selected!==r&&selected.to!==r.key&&selected.startPath!==r.key;
     m.material.transparent=fade;m.material.depthWrite=!fade;
     m.material.opacity=fade ? .18 : 1;
    }
    const flexor=r.name.includes('flexor')||r.name.startsWith('ulnaris-lateralis');
    m.material.color.setHex(selected===r?0x00877e:(region==='hind'||region==='paw')&&flexor?0xaf5a33:0xe6ab40);
   }
   for(const [key,m] of meshes){
    if(!context.has(key)){m.visible=false;continue;}
    const link=isCctCandidate(key),bone=key.startsWith('dog_skeletal_'),mat=m.material;
    m.visible=show||(!link&&!m.userData.forearmFit);
    const graded=show&&m.geometry===paws.get(key)?.proximal;
    if(mat.vertexColors!==graded){mat.vertexColors=graded;mat.needsUpdate=true;}
    mat.clippingPlanes=[];
    if(!link)mat.color.setHex(graded?0xffffff:bone?0xdac9ac:0xa53529);
    const cap=link&&key.includes(wrap);
    if(cap)mat.color.setHex(0xb86748);
    mat.opacity=cap ? .32 : link ? 1 : bone ? .62 : graded ? .65 : .26;
    mat.transparent=mat.opacity<1;mat.depthWrite=!mat.transparent;
   }
   $('focusFoot').disabled=!selected?.to;
   const name=selected?label(selected.name):attachments.selectedOptions[0].text;
   $('labCaption').textContent=name+(show?' · Estimated':' · Original surfaces');
   const targets={
    hind:'Gold shows extensors and hock tendons. Rust shows flexors. Digit V has a shared bone surface',
    paw:'Gold shows extensor and abductor paths. Rust shows flexors. The abductor ends at the base of metacarpal I by the dewclaw',
    flexors:'Radial and ulnar tuberosities',
    triceps:'Three modeled heads to the olecranon',
    quadriceps:'Patella and tibial tuberosity',
    heel:'Estimated calcaneal region of the grouped tarsus'
   };
   $('attachmentDetail').textContent=!show?'Original surfaces without the estimated paths.':selected?
    label(selected.name)+' → '+(selected.to?readable(selected.to):'shared tendon'):
    targets[region]+' · Select a path to highlight it in teal.';
   if(show&&selected?.endPath){
    $('attachmentDetail').textContent=label(selected.name)+' joins '+label(routes.find(r=>r.key===selected.to).name);
   }
   if(show&&region==='paw'&&selected?.name==='abductor-MC-I')
    $('attachmentDetail').textContent='Abductor digiti I longus → base of metacarpal I. Follow its oblique crossing toward the dewclaw.';
   if(show&&region==='hind'&&selected?.toe){
    const phalanx=selected.name.startsWith('superficial')?'middle':'distal';
    $('attachmentDetail').textContent=label(selected.name)+' → '+phalanx+' phalanx'+
     (selected.name.endsWith('-V')?' region · Digit V shares a single surface for the middle and distal phalanges.':'');
   }
   $('labSource').textContent='Rest pose · Attachments unconfirmed';
  }
  function selectSlip(){
   const r=routes.find(r=>r.key===slip.value)||routes[0];
   $('hindFace').value=/flexor|fibularis/.test(r.name)?'plantar':'dorsal';
   pick.value=r.existing?r.key:r.from||r.to;
   drawAtlas();fit();
  }
  attachments.onchange=()=>{
   const value=attachments.value;
   clearAttachments();
   if(!value){drawAtlas();fit();return;}
   try{
    routes=attachmentPlan(meshes,...value.split('_'));
    attachments.value=value;
    slip.replaceChildren();
    if(!unitView())slip.add(new Option('All paths',''));
    for(const r of routes){
     slip.add(new Option(unitView()?label(stem(r.from))+' · '+r.name:label(r.name),r.key));
     if(!r.existing){
      const m=new THREE.Mesh(r.geometry,materialFor(0xe6ab40));
      m.name=r.key;links.add(m);
     }
    }
    $('attachmentPanel').hidden=false;$('showLinks').checked=true;
    selectSlip();
   }catch(e){clearAttachments();drawAtlas();fit();$('labCaption').textContent='Attachments unavailable. '+e.message;}
  };
  $('focusFoot').onclick=()=>{
   const r=routes.find(r=>r.key===slip.value);
   if(!r?.to)return;
   if(unitView())return viewUnit(r,'origin');
   const dir=camera.position.clone().sub(orbit.target).normalize();
   const lateral=r.key.endsWith('_L')?-1:1;
   if(r.name==='fibularis-longus-tarsal')dir.set(lateral,.16,.38).normalize();
   if(r.name==='cranial-tibial')dir.set(-lateral,.14,-.38).normalize();
   orbit.target.copy(r.end);camera.position.copy(r.end).addScaledVector(dir,.05/Math.min(1,camera.aspect));
   orbit.update();mark();
  };
  $('focusBand').onclick=()=>{
   if(!unitView()){
    const key=pick.value;
    attachments.value=(paws.get(key).region==='paw'?'rootsFore_':'rootsHind_')+key.slice(-1);
    attachments.onchange();
    if(!routes.length)return;
    slip.value=routes.find(r=>r.from===key).key;selectSlip();
   }
   viewUnit(routes.find(r=>r.key===slip.value),'junction');
  };
  $('showBoundary').onchange=drawAtlas;
  $('hindFace').onchange=fit;
  slip.onchange=selectSlip;
  $('showLinks').onchange=drawAtlas;
  function showReport(){
   if(routes.length){
    const details=[];
    for(const r of routes){
     if(slip.value&&r.key!==slip.value)continue;
     const a=report?.attachments.rows[r.key];
     if(!a)continue;
     const worst=Math.max(a.startMm,a.endMm,a.junctionMm);
     details.push(label(r.name)+' · '+(a.flags.length?a.flags.join(', '):'gap '+(worst<.001?'<0.001':worst.toFixed(3))+' mm'));
    }
    $('labReport').textContent=details.join('\n');
    return;
   }
   const row=report?.rows[pick.value];
   $('labReport').textContent=!row?'':[
    ...row.flags,...row.targets.map(t=>t.role+' · '+readable(t.target)+' '+t.mm+' mm'),
    row.mirrorOffsetMm==null?'':'Mirrored center offset '+row.mirrorOffsetMm+' mm',
    row.intersections.length+' surface contacts or crossings',
    row.intersections.map(readable).join(', ')
   ].filter(Boolean).join('\n');
  }
  $('scan').onclick=async()=>{
   const token=++scanId;
   $('scan').disabled=$('saveScan').disabled=true;$('scanState').textContent='Building triangle index…';
   try{
    const {MeshBVH}=await import('./vet_osteology_model/three-mesh-bvh-0.8.3.js');
    if(token!==scanId)return;
    const result=await inspectAtlas(new Map(meshes),MeshBVH,async i=>{
     if(token!==scanId)throw Error('Cancelled');
     $('scanState').textContent='Checking surface '+(i+1)+'…';
     if(mode==='Assess')$('assessStatus').textContent='Checking atlas geometry · '+(i+1)+' of '+meshes.size+'…';
     await new Promise(r=>setTimeout(r,0));
    });
    if(token!==scanId)return;
    report=result;
    const rows=Object.values(report.rows),paths=Object.values(report.attachments.rows);
    $('scanState').textContent=rows.length+' checked · '+rows.filter(r=>r.flags.length).length+
      ' with distance or symmetry flags · '+report.missing.length+' missing from manifest. '+
      paths.length+' attachment paths · '+paths.filter(r=>r.flags.length).length+' flagged. '+
      Object.keys(report.extrinsic).length+' extrinsic parts · '+Object.values(report.extrinsic).filter(r=>r.flags.length).length+' flagged. '+
      report.attachments.errors.join(' ')+ '\nOriginal atlas checklist gaps · '+report.absent.map(label).join(', ');
    $('saveScan').disabled=false;showReport();
   }catch(e){if(token===scanId)$('scanState').textContent='Check unavailable. '+e.message;}
   finally{if(token===scanId)$('scan').disabled=false;}
  };
  $('saveScan').onclick=()=>{
   const link=document.createElement('a');
   link.href=URL.createObjectURL(new Blob([JSON.stringify(report,null,2)],{type:'application/json'}));
   link.download='atlas-review.json';link.click();setTimeout(()=>URL.revokeObjectURL(link.href),1000);
  };
  function drawAtlas(){
   const id=pick.value,dissect=mode==='Dissect',selectedMesh=meshes.get(id),card=description(id);
   const axis=$('labPlane').value,sign=$('labReverse').checked?-1:1;
   const cut=dissect&&axis?new THREE.Plane(V3().setComponent('xyz'.indexOf(axis),sign),
    -sign*THREE.MathUtils.lerp(bounds.min[axis],bounds.max[axis],+$('labSlice').value/100)):null;
   $('labSlice').disabled=$('labReverse').disabled=!axis;
   const targets=new Set(targetsFor(id).map(x=>x[1]));
   for(const [key,m] of meshes){
    const bone=key.startsWith('dog_skeletal_'),selected=key===id,mat=m.material;
    mat.polygonOffset=false;
    const paw=paws.get(key),estimate=paw&&(
     (mode==='Assess'&&m.userData.forearmFit&&!attachments.value)||
     (pawEnabled(paw.region,key.slice(-1))&&(dissect||mode==='Study')));
    if(paw){
     const trim=attachments.value===paw.region+'_'+key.slice(-1)&&$('showLinks').checked;
     m.geometry=trim?paw.proximal:estimate?paw.combined:m.userData.source;
    }
    m.visible=dissect?!hidden.has(key)&&(bone||(description(key)?.depth||1)>=+$('labPeel').value):
     selected||((mode==='Review'||mode==='Assess')&&targets.has(key));
    if(dissect&&m.userData.forearmFit&&!estimate)m.visible=false;
    if(m.userData.owner){
     const unit=paws.get(m.userData.owner);
     m.geometry=unit&&pawEnabled('hind',key.slice(-1))&&(dissect||mode==='Study')?
      unit.heel.geometry:m.userData.source;
    }
    if(key.startsWith(plantarPart)){
     const side=key.slice(-1),tail=paws.get(pelvicSdf+side)?.tail;
     m.geometry=tail&&pawEnabled('hind',side)&&(dissect||mode==='Study')?tail:m.userData.source;
    }
    if(!m.visible)continue;
    const color=!!m.userData.fiber&&mode==='Fibers'||(!!estimate||!!m.userData.elbowFit)&&!(dissect&&selected);
    if(mat.vertexColors!==color){mat.vertexColors=color;mat.needsUpdate=true;}
    mat.color.setHex(color?0xffffff:dissect&&selected?0x008984:bone?0xdac9ac:isCctCandidate(key)?0xe9c88b:0xb13b2d);
    mat.opacity=dissect?(bone?1:+$('labAlpha').value/100):selected?1:.35;
    mat.transparent=mat.opacity<1;mat.depthWrite=!mat.transparent;
    mat.clippingPlanes=cut?[cut]:[];
   }
   if(lines){world.remove(lines);lines.geometry.dispose();lines.material.dispose();lines=null;}
   if(mode==='Fibers'&&selectedMesh.userData.fiber&&$('fiberShow').checked){
    lines=strands(selectedMesh);world.add(lines);
   }
   $('fiberInfo').textContent=selectedMesh.userData.fiber?'Source fiber field available.':'No fiber field supplied for this surface.';
   $('labCaption').textContent=readable(id)+(dissect?(selectedMesh.visible?' · selected':' · hidden')+' · '+hidden.size+' removed':'');
   $('labSource').textContent=(id.includes('_candidate')?'Generated candidate':'Vet Atlas')+
    (card?' · '+['','Superficial','Intermediate','Deep'][card.depth]:'');
   $('labUndo').disabled=!hidden.size;$('labHide').disabled=!selectedMesh.visible;
   $('askQuiz').disabled=!card;
   if(!card&&mode==='Study')$('labSource').textContent+=' · Choose a soft tissue for study questions.';
   if(selectedMesh.userData.source&&selectedMesh.geometry!==selectedMesh.userData.source)$('labSource').textContent='Estimated origins and tendons · Unconfirmed';
   if(routes.length)drawAttachments();
   showGuide(card);showReport();mark();
  }
  // Local assessments use the same sided identifiers as tests/confirmation.py.
  const photoHome=$('photoHome'),groupPick=$('assessGroup'),itemPick=$('assessItem');
  const status=$('assessStatus'),result=$('assessResult'),form=$('assessForm');
  const inputs=Object.fromEntries([...form.querySelectorAll('[data-entry]')].map(e=>[e.dataset.entry,e]));
  const records=new Map(),assessmentRest=new THREE.Group(),selectedMaterial=materialFor(0x067e76);
  world.add(assessmentRest);
  const sizes={Interfaces:132,Extrinsic:68,Junctions:32,Attachments:132,Atlas:272,Movement:425};
  const title={Interfaces:'Extrinsic junctions',Extrinsic:'Extrinsic muscles and tendons',Junctions:'Intrinsic junctions',
   Attachments:'Attachment paths',Atlas:'Atlas surfaces',Movement:'Movement surfaces at rest'};
  const idFor=(view,surface)=>view+'|'+surface;
  let groups,assessCurrent,assessmentTarget,unsaved=false,editing=false,loading=false;
  const assessmentName=key=>readable(key.replace(/^m_/,'').replace(/_([LR]) \/ /,(_,s)=>s==='L'?' (left) / ':' (right) / ')).replace(' / start',' · start').replace(' / end',' · end');
  // Reference links are prompts for comparison. Never prefill evidence or a decision.
  function partSite(name){
   const key=stem(name).replace(/^m_/,'').toLowerCase().replace(/[ _]/g,'-');
   return canineSites[key==='latissimus-dors'?'latissimus-dorsi':key];
  }
  function referenceFor(row){
   const name=row.surface;
   const site=partSite(row.part||name);
   if(site){
    if(row.end===0)return [site.origin+'. Check the attachment area beyond the modeled anchor.',site.originRef];
    const origin=row.end===1?'':site.origin+' → ';
    return [origin+site.insertion+'. '+site.check,site.reference];
   }
   if(/gastrocnemius-common-trunk|superficial-digital-flexor-wrap/.test(name))
    return ['Check whether the superficial flexor and gastrocnemius are distinct at the same level. Greyhound ultrasound found 2.4–3.2 mm thickness at mid-tendon. Match the plane and account for size.', 'https://pubmed.ncbi.nlm.nih.gov/16229435/'];
   if(name.includes('patellar-ligament'))
    return ['Identify both patellar poles and the tibial tuberosity. The measured ratio depends on which points and projection you use.', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC10257465/#fig1'];
   if(/^flexors_/.test(name))
    return ['Check the ulnar tuberosity and the neighboring medial coronoid process. Follow both branches.', 'https://pubmed.ncbi.nlm.nih.gov/20422120/'];
   if(row.part)return ['Check the group attachment and the individual part. The surface trace is an estimate.', $('extraRef').href];
   const card=description(row.owner||name),chapter=card?.chapter;
   if(chapter==='11'&&card.fields.Origin)
    return [card.fields.Origin+' → '+card.fields.Insertion+'. Check the side and trace the tendon through the carpus.',chapters[chapter]];
   if(chapters[chapter])return ['Compare the canine landmarks with a separate specimen.',chapters[chapter]];
   return [null,null];
  }
  function inventory(){
   const list={};
   for(const k in sizes)list[k]=new Map();
   const add=(view,surface,row,extra={})=>{
    list[view].set(surface,{view,surface,id:idFor(view,surface),flags:row.flags||[],...extra});
   };
   for(const [key,r] of Object.entries(report.rows))add('Atlas',key,r,{tip:r.targets.map(t=>t.role+' · '+readable(t.target)).join(' / ')});
   for(const [key,r] of Object.entries(report.attachments.rows)){
    if(!r.existing)add('Attachments',key,r,{path:key,owner:r.from});
   }
   for(const [key,r] of Object.entries(report.junctions))add('Junctions',key,r,{path:paws.get(key).origins[0].key,owner:key});
   for(const [key,r] of Object.entries(report.extrinsic)){
    add('Extrinsic',key,r,{part:key});
    r.interfaces.forEach((b,end)=>add('Interfaces',key+' / '+(end?'end':'start'),b,{part:key,end}));
   }
   if(dog)for(const name of [...dog.muscles.keys(),...dog.bones.keys()])add('Movement',name,{});
   for(const [k,n] of Object.entries(sizes)){
    if(k==='Movement'&&!dog)continue;
    if(list[k].size!==n)throw Error('Incomplete '+title[k]+' inventory.');
   }
   return list;
  }
  async function openAssessment(){
   if(loading)return;
   loading=true;assessCurrent=null;$('assessReady').hidden=true;
   $('labFrame').disabled=true;atlas.visible=false;mark();
   $('labCaption').textContent='Preparing assessment';
   status.textContent='Checking atlas geometry and loading the movement reference…';
   try{
    if([...cctRecords.values()].some(r=>r.manual)||[...shoulderRecords.values()].some(r=>r.manual.some(Boolean)))
     throw Error('Reopen the default model before assessing edited landmarks.');
    if(!window.vetReviewId)throw Error('Open app.R with source and keep.source=TRUE to identify this model.');
    if(!report&&$('scan').disabled)throw Error('Atlas check running. Choose Assess when it finishes.');
    await Promise.all([report||$('scan').onclick(),loadRig().catch(()=>null)]);
    if(!modal.open||mode!=='Assess')return;
    if(!report)throw Error($('scanState').textContent);
    groups=inventory();
    const previous=groupPick.value;
    groupPick.replaceChildren();
    for(const k in sizes){
     const option=new Option(title[k],k);option.disabled=!groups[k].size;groupPick.add(option);
    }
    groupPick.value=groups[previous]?.size?previous:'Interfaces';
    if(!extraParts.length)openGirdle();
    pick.replaceChildren();
    for(const k of meshes.keys())pick.add(new Option(readable(k),k));
    status.textContent=dog?'':'Movement model unavailable. Reopen Assess to retry.';
    $('assessReady').hidden=false;
    listAssessments(itemPick.value||'Latissimus dorsi_L / end');
   }catch(e){status.textContent=e.message;$('labCaption').textContent='Assessment unavailable';}
   finally{loading=false;}
  }
  function progress(){
   const totals=[];
   for(const [k,n] of Object.entries(sizes)){
    const rows=[...records.values()].filter(r=>r.view===k);
    const count=rows.filter(r=>r.decision==='confirmed').length;
    const summary=count+' / '+n+' confirmed · '+(100*count/n).toFixed(1)+'% · need '+Math.ceil(.96*n);
    totals.push(title[k]+'\n'+summary);
    if(k===groupPick.value){
     $('assessCount').textContent=summary+' · '+rows.length+' assessed';
     $('assessBar').max=n;$('assessBar').value=count;
    }
   }
   $('assessTotals').querySelector('div').textContent=totals.join('\n');
  }
  function entryLabel(row){
   const decision=records.get(row.id)?.decision;
   const icon={visual:'Seen',correction:'Fix',confirmed:'Confirmed'}[decision];
   return assessmentName(row.surface)+(icon?' · '+icon:row.flags.length?' · Flag':'');
  }
  function listAssessments(preferred){
   const list=groups[groupPick.value];
   itemPick.replaceChildren();
   for(const row of list.values())itemPick.add(new Option(entryLabel(row),row.surface));
   if(list.has(preferred))itemPick.value=preferred;
   showAssessment();
  }
  function focusAssessment(){
   const r=assessCurrent;
   if(r.part){
    frameGirdle();
    if(r.end!==undefined)showInterface(r.end);
    if(!smallJunction){$('extraBones').value='ends';drawGirdle(false);}
   }else if(r.path){
    if(r.view==='Junctions')viewUnit(routes.find(p=>p.key===r.path),'junction');
    else if(unitView())viewUnit(routes.find(p=>p.key===r.path),'origin');
    else fitAttachments();
   }else{
    const box=new THREE.Box3().setFromObject(assessmentTarget,true);
    focus(box.getCenter(V3()),box.getSize(V3()).length(),/_R(?:$|[_.(0-9])/.test(r.surface)?'R':'L');
   }
  }
  function showAssessment(){
   const row=groups[groupPick.value].get(itemPick.value);
   assessCurrent=null;clearAttachments();result.textContent='';editing=false;
   const entry=records.get(row.id),name=row.surface;
   $('assessResult').textContent='';
   $('assessForm').hidden=false;
   const now=new Date(),today=new Date(now-now.getTimezoneOffset()*60000).toISOString().slice(0,10);
   inputs.decision.value=entry?.decision||'pending';inputs.independent.checked=entry?.independent==='yes';
   inputs.reviewer.value=entry?.reviewer||inputs.reviewer.value;inputs.date.value=entry?.date||today;
   for(const k of ['landmarks','evidence'])inputs[k].value=entry?.[k]||'';
   $('assessAttest').hidden=inputs.decision.value!=='confirmed';
   $('assessFlag').textContent=row.flags.join(' · ');
   const twin=name.replace(/_([LR])(?=$|[ ._(0-9])/,(_,s)=>s==='L'?'_R':'_L');
   $('assessTwin').disabled=twin===name||!groups[row.view].has(twin);
   $('assessTwin').value=twin;
   $('assessEnds').hidden=row.end===undefined;
   for(const [i,id] of ['assessStart','assessEnd'].entries())$(id).classList.toggle('active',row.end===i);
   progress();
   const movement=row.view==='Movement';
   assessmentRest.visible=movement;atlas.visible=!row.part&&!movement;girdle.visible=!!row.part;
   let tip=row.tip;
   try{
    if(row.part){
     const r=extraParts.find(p=>p.key===row.part);
     laterality.value=r.side;region.value=Object.hasOwn(fore,r.group)?'fore':'hind';chooseRegion();
     muscle.value=r.group;chooseGroup();component.value=r.name;
     tissue.value=$('assessInside').classList.contains('active')&&row.end!==undefined?'inside':'intact';
     $('extraBones').value='auto';$('extraTrace').checked=true;drawGirdle();
     tip=$('extraRoute').textContent;
    }else if(movement){
     assessmentRest.clear();
     const g=dog.bones.get(name)||dog.muscles.get(name);
     assessmentTarget=new THREE.Mesh(g,selectedMaterial);
     assessmentRest.add(assessmentTarget);
     for(const [k,bone] of dog.bones)if(k!==name)assessmentRest.add(new THREE.Mesh(bone,context));
     tip='Teal marks the rest surface. Check side, contours and relationships to the skeleton. Use Move to examine joint motion.';
    }else if(row.path){
     const key=row.path,region=key.startsWith('origin_')?(paws.get(row.owner).region==='paw'?'rootsFore':'rootsHind'):key.split('_')[0];
     attachments.value=region+'_'+key.slice(-1);$('showBoundary').checked=true;attachments.onchange();
     slip.value=key;
     if(slip.value!==key)throw Error('Path missing from this model.');
     selectSlip();tip=row.view==='Junctions'?$('junctionNote').textContent:$('attachmentDetail').textContent;
    }else{
     pick.value=name;drawAtlas();assessmentTarget=meshes.get(name);
    }
    assessCurrent=row;focusAssessment();
    if(row.end!==undefined)tip+=' · '+$('extraDetail').textContent;
    $('assessTip').textContent=tip||'Compare the shape, orientation, side and visible landmarks with a separate canine specimen.';
    const [hint,link]=referenceFor(row);
    $('assessReference').hidden=!link;
    $('assessReference').href=link||'';$('assessHint').textContent=hint||'';
    $('labCaption').textContent=assessmentName(name);
   }catch(e){
    assessCurrent=null;result.textContent=e.message;$('labCaption').textContent='Unavailable';
    $('assessReference').hidden=true;$('assessHint').textContent='';$('assessTip').textContent='';
   }
   $('assessSave').disabled=$('labFrame').disabled=!assessCurrent;
   $('reading').hidden=true;mark();
  }
  function checkEntry(r){
   if(!['visual','correction','confirmed'].includes(r.decision))throw Error('Choose a decision.');
   for(const key of ['evidence','landmarks','reviewer','date'])if(typeof r[key]!=='string')throw Error('Invalid review fields.');
   if(r.decision==='confirmed'){
    if(!r.landmarks.trim()||!r.evidence.trim()||!r.reviewer.trim()||!r.date||r.independent!=='yes')
     throw Error('Confirmation needs the reviewer, date, source with locator, landmarks and independent comparison.');
    if(!/^\d{4}-\d\d-\d\d$/.test(r.date)||new Date(r.date).toISOString().slice(0,10)!==r.date)throw Error('Check the date.');
   }
  }
  function canLeave(){
   if(!editing)return true;
   if(confirm('Discard changes to this entry?')){editing=false;return true;}
   groupPick.value=assessCurrent.view;itemPick.value=assessCurrent.surface;return false;
  }
  form.oninput=()=>{
   editing=true;result.textContent='Use Record assessment before moving on.';
   $('assessAttest').hidden=inputs.decision.value!=='confirmed';
  };
  inputs.decision.onchange=()=>{inputs.independent.checked=false;};
  $('assessSave').onclick=()=>{
   const {view,surface,id}=assessCurrent;
   const r={view,surface};
   for(const [k,e] of Object.entries(inputs))r[k]=e.value.trim();
   r.independent=r.decision==='confirmed'&&inputs.independent.checked?'yes':'no';
   if(r.decision==='pending')records.delete(id);
   else{
    try{checkEntry(r);}catch(e){result.textContent=e.message;return;}
    records.set(id,r);
   }
   editing=false;unsaved=true;
   itemPick.selectedOptions[0].text=entryLabel(assessCurrent);
   progress();result.textContent='Recorded in this tab. Save the review file before leaving.';
  };
  function navigate(key){
   if(!canLeave())return;
   itemPick.value=key;showAssessment();
  }
  groupPick.onchange=()=>{if(canLeave())listAssessments();};
  itemPick.onchange=()=>navigate(itemPick.value);
  $('assessPrev').onclick=()=>navigate(itemPick.options[(itemPick.selectedIndex+itemPick.length-1)%itemPick.length].value);
  $('assessNext').onclick=()=>{
   for(let i=1;i<itemPick.length;i++){
    const key=itemPick.options[(itemPick.selectedIndex+i)%itemPick.length].value;
    if(!records.has(idFor(groupPick.value,key)))return navigate(key);
   }
   result.textContent='No other pending entries in this group.';
  };
  $('nextFlag').onclick=()=>{
   const list=[...groups.Atlas.values()].filter(r=>r.flags.length);
   if(!list.length||!canLeave())return;
   const i=list.indexOf(assessCurrent);
   groupPick.value='Atlas';listAssessments(list[(i+1)%list.length].surface);
  };
  $('assessTwin').onclick=()=>navigate($('assessTwin').value);
  for(const [i,id] of ['assessStart','assessEnd'].entries())$(id).onclick=()=>navigate(assessCurrent.part+(i?' / end':' / start'));
  $('assessInside').onclick=()=>{
   const inside=$('assessInside').classList.toggle('active');
   tissue.value=inside?'inside':'intact';drawGirdle(false);
   $('assessInside').textContent=inside?'Intact muscle':'See through belly';
  };
  $('assessExport').onclick=()=>{
   if(editing){status.textContent='Record the current entry before exporting.';return;}
   const data={revision:window.vetReviewId,entries:[...records.values()]};
   const a=document.createElement('a');
   a.href=URL.createObjectURL(new Blob([JSON.stringify(data,null,2)],{type:'application/json'}));
   a.download='canine-assessment-'+data.revision.slice(0,10)+'.json';a.click();
   setTimeout(()=>URL.revokeObjectURL(a.href),2000);unsaved=false;
   status.textContent='Download requested. Keep the JSON private. Photos are excluded.';
  };
  const resume=document.createElement('input');resume.type='file';resume.accept='.json';
  $('assessResume').onclick=()=>{if(!editing)resume.click();else status.textContent='Record the current entry before resuming.';};
  resume.onchange=async()=>{
   const file=resume.files[0];resume.value='';if(!file)return;
   try{
    if(file.size>16*1024*1024)throw Error('Review file too large.');
    const data=JSON.parse(await file.text()),restored=new Map();
    if(data.revision!==window.vetReviewId)throw Error('Review belongs to a different model version.');
    if(!Array.isArray(data.entries))throw Error('Invalid assessment file.');
    for(const r of data.entries){
     const key=idFor(r.view,r.surface);
     if(!groups[r.view]?.has(r.surface)||restored.has(key))throw Error('Unknown or duplicate entry. Load all groups before resuming.');
     checkEntry(r);
     const old=records.get(key);
     if(old&&JSON.stringify(old)!==JSON.stringify(r))throw Error('Conflicting entry. Save your file and resume in a fresh tab.');
     restored.set(key,r);
    }
    for(const [k,r] of restored)records.set(k,r);
    listAssessments(itemPick.value);
    status.textContent='Restored '+restored.size+' entries.';
   }catch(e){status.textContent=e.message;}
  };
  modal.addEventListener('cancel',e=>{if(!canLeave())e.preventDefault();});
  window.addEventListener('beforeunload',e=>{if(unsaved||editing){e.preventDefault();e.returnValue='';}});
  function pause(){playing=false;$('play').textContent='Play';}
  function move(angles){
   rig.pose(angles);
   const j=current(),angle=angles[j.name]||0;
   $('angle').textContent=Math.round(angle)+'°';$('bend').value=angle;
   $('labCaption').textContent=$('joint').selectedOptions[0].text+' · '+$('angle').textContent+rig.span(j);
   mark();
  }
  function resetJoint(){
   pause();elapsed=0;
   const j=current();
   $('bend').min=j.min;$('bend').max=j.max;rig.highlight(j);move({});
  }
  $('play').onclick=()=>{
   if(playing)return pause();
   playing=true;last=performance.now();$('play').textContent='Pause';
  };
  $('bend').oninput=()=>{pause();move({[current().name]:+$('bend').value});};
  $('rigContext').onchange=$('fascia').onchange=()=>{rig.highlight(current());mark();};
  $('focusJoint').onclick=()=>focus(current().pivot,.37,current().side);
  $('joint').onchange=()=>{resetJoint();$('rigStatus').textContent='Adjust a joint or play a cycle.';$('focusJoint').click();};
  $('rest').onclick=$('gait').onchange=resetJoint;
  function tick(now){
   if(!modal.open)return;
   if(playing){
    const gait=$('gait').value;
    elapsed+=(now-last)*({Walk:.004,Trot:.007,Run:.010}[gait]||.003);last=now;
    move(cycle(gait,elapsed,current()));
   }
   if(dirty){canvas.render(world,camera);dirty=false;}
  }
  async function change(next,id=pick.value){
   if(mode==='Assess'&&!canLeave())return;
   pause();clearAttachments();mode=next;
   for(const b of modal.querySelectorAll('[data-mode]')){
    const on=b.dataset.mode===next;
    b.classList.toggle('active',on);b.setAttribute('aria-pressed',on);$('lab'+b.dataset.mode).hidden=!on;
   }
   assessmentRest.visible=false;
   if(mode!=='Assess')photoHome.after($('photoTool'));
   const moving=mode==='Move';
   girdle.visible=mode==='Extrinsic';
   atlas.visible=!moving&&!girdle.visible;$('labChoice').hidden=!atlas.visible;
   if(lines)lines.visible=false;
   if(rig)rig.group.visible=moving;
   if(mode==='Assess'){
    $('labChoice').hidden=$('reading').hidden=true;
    $('assessPicture').append($('photoTool'));
    return openAssessment();
   }
   if(girdle.visible){
    $('reading').hidden=true;$('labFrame').disabled=false;
    try{openGirdle();}catch(e){$('labCaption').textContent='Model unavailable. '+e.message;mark();}
    return;
   }
   if(moving){
    $('reading').hidden=true;$('labFrame').disabled=true;$('labCaption').textContent='MusculoskeletalDog';
    $('rigStatus').textContent='Loading the movement model…';mark();
    try{
     const data=await loadRig();
     if(mode!=='Move'||!modal.open)return;
     if(!rig){
      rig=createRig(data);world.add(rig.group);
      for(const j of rig.joints.values())$('joint').add(new Option(j.pair[0]+' · '+(j.side==='L'?'Left':'Right'),j.name));
      $('joint').value='elbow_L';
     }
     const type=relatedJoint(id),side=id.match(/_([LR])$/)?.[1];
     const linked=[...rig.joints.values()].find(j=>j.side===side&&j.type===(type||current().type));
     if(linked)$('joint').value=linked.name;
     $('rigPanel').disabled=false;
     $('rigStatus').textContent=type?'Joint example for the region of '+readable(id)+'.':
      'No direct joint example for '+readable(id)+'. Choose a joint to explore.';
     resetJoint();
    }catch(e){$('rigStatus').textContent='Movement unavailable. '+e.message;return;}
   }else{
    pick.replaceChildren();
    for(const key of [...meshes.keys()].sort()){
     if(mode==='Dissect'||mode==='Review'||key===id||description(key))pick.add(new Option(readable(key),key));
    }
    pick.value=id;if(!pick.value)pick.value='dog_muscular_gastrocnemius_medial_L';
    if(!pick.value)pick.selectedIndex=0;
    drawAtlas();
   }
   $('labFrame').disabled=false;fit();reviewPaw(pick.value);
  }
  for(const b of modal.querySelectorAll('[data-mode]'))b.onclick=()=>change(b.dataset.mode);
  function reviewPaw(key){
   if(key.startsWith(plantarPart))key=pelvicSdf+key.slice(-1);
   const region=paws.get(key)?.region,side=key.slice(-1);
   if(mode!=='Review'||!region||!paws.get(key).branches.length||!pawEnabled(region,side))return;
   attachments.value=region+'_'+side;attachments.onchange();
   if(!routes.length)return;
   slip.value=routes.find(r=>r.from===key).key;selectSlip();
  }
  pick.onchange=()=>{clearAttachments();drawAtlas();if(mode!=='Dissect')fit();reviewPaw(pick.value);};
  $('labZoom').onclick=()=>{const box=new THREE.Box3().setFromObject(meshes.get(pick.value),true);focus(box.getCenter(V3()),box.getSize(V3()).length(),pick.value.slice(-1));};
  $('labHide').onclick=()=>{hidden.add(pick.value);drawAtlas();};
  $('labUndo').onclick=()=>{pick.value=[...hidden].pop();hidden.delete(pick.value);drawAtlas();};
  $('labRestore').onclick=()=>{
   hidden.clear();$('labPlane').value='';$('labPeel').value='1';$('labAlpha').value=100;
   $('labSlice').value=50;$('labReverse').checked=false;drawAtlas();
  };
  for(const id of ['labPlane','labPeel','labAlpha','labSlice','labReverse','fiberShow'])$(id).oninput=drawAtlas;
  $('askQuiz').onclick=()=>quiz(description(pick.value));
  // Stack the comparison dialog so the cut, hidden surfaces and private photo survive.
  $('labCT').onclick=()=>openComparison(true);
  $('labFrame').onclick=fit;
  $('labFlip').onclick=()=>{camera.position.sub(orbit.target).negate().add(orbit.target);orbit.update();mark();};
  let down;
  canvas.domElement.addEventListener('pointerdown',e=>{down=new THREE.Vector2(e.clientX,e.clientY);});
  canvas.domElement.addEventListener('click',e=>{
   if(mode!=='Dissect'||!down||down.distanceTo(new THREE.Vector2(e.clientX,e.clientY))>4)return;
   const r=canvas.domElement.getBoundingClientRect(),ray=new THREE.Raycaster();
   ray.setFromCamera({x:2*(e.clientX-r.left)/r.width-1,y:1-2*(e.clientY-r.top)/r.height},camera);
   const hit=ray.intersectObjects(atlas.children,false).find(({object:m,point})=>
    m.visible&&m.material.opacity>0&&m.material.clippingPlanes.every(p=>p.distanceToPoint(point)>=0));
   if(hit){pick.value=hit.object.name;drawAtlas();}
  });
  $('labClose').onclick=()=>{if(canLeave())modal.close();};
  modal.onclose=()=>{clearAttachments();clearPhotos();pause();canvas.setAnimationLoop(null);scanId++;};
  function open(tendons){
   for(const m of meshes.values()){(m.userData.source||m.geometry).dispose();m.material.dispose();}
   for(const r of extraParts)disposeGirdle(r);
   extraParts=[];girdle.clear();
   meshes.clear();atlas.clear();bounds.makeEmpty();hidden.clear();report=null;
   $('saveScan').disabled=true;$('scan').disabled=false;$('scanState').textContent='Check contacts, continuity and symmetry.';
   for(const id of ['muscular','skeletal'])for(const [key,list] of layers.get(id).groups){
    if(list.length!==1)throw Error('Ambiguous surface '+key);
    const m=prepareSurface(list[0],id==='skeletal',isCctCandidate(key));
    m.userData.owner=list[0].userData.owner;
    m.userData.elbowFit=list[0].userData.elbowFit;
    m.userData.forearmFit=list[0].userData.forearmFit;
    if(paws.has(key)||key.startsWith(plantarPart)||m.userData.owner)m.userData.source=m.geometry;
    m.name=key;meshes.set(key,m);atlas.add(m);bounds.expandByObject(m,true);
   }
   $('labPeel').value='1';$('labPlane').value='';$('labAlpha').value=100;
   modal.showModal();resizePlot();canvas.setAnimationLoop(tick);
   let key=selected.split('|')[1];
   if(sourceReviewActive()&&(!key||$('sourcePart').value!=='all')){
    const part=$('sourcePart').value;
    key=[...meshes.keys()].find(k=>sourceReviewAccept(k,$('sourceSide').value,part==='all'?'gm':part));
   }
   // Atlas groups both heads. Keep the side and open the medial head first.
   if(/^dog_muscular_gastrocnemius_[LR]$/.test(key))key=key.slice(0,-1)+'medial_'+key.slice(-1);
   change('Review',meshes.has(key)?key:'');
   if(tendons==='forepaw'){
    attachments.value='paw_L';attachments.onchange();
   }else if(tendons){
    change('Extrinsic');
    laterality.value='L';example('fore');
    if(tendons==='back')showInterface(0);
   }
  }
  return {open};
 }
 let lab;
 const labButton=$('openLab'),tendonButton=$('openTendons');
 labButton.disabled=tendonButton.disabled=!window.vetAvailable.muscular;
 async function openLab(tendons){
  if(labButton.disabled)return;
  labButton.disabled=tendonButton.disabled=true;
  if(tendons)status.textContent='Loading tendon close-up…';
  try{
   await Promise.all([load('skeletal'),load('muscular')]);
   makeShoulders();makeCct(false);buildPaws();renderAudit();
   lab??=setupLab();lab.open(tendons);
   if(tendons==='forepaw')status.textContent='Open Anatomy lab → Review → Tendon attachments to return to the forepaw.';
   else if(tendons)status.textContent='Use Tendon close-up to return to the extrinsic junctions.';
  }catch(e){status.textContent='Lab unavailable. '+e.message;}
  finally{labButton.disabled=tendonButton.disabled=false;}
 }
 labButton.onclick=()=>openLab(false);
 tendonButton.onclick=()=>openLab(true);
 part.onchange=side.onchange=refreshComparison;
 if(window.vetTendons)openLab(window.vetTendons);
 else if(window.vetRebuilt){
  await switchTab('muscular');$('rebuiltOnly').click();
  if(window.vetRebuilt==='junctions'&&junctionViews.size){
   $('muscleGroup').value='junction-0';$('muscleGroup').onchange();
  }
 }

 }catch(e){status.textContent='Viewer failed: '+e.message+'. Check internet access and WebGL.';console.error(e);}
})();
)---"
  # Match tests/release.py. Only a digest leaves R, never a reviewer's notes.
  assessment_id <- function() {
    frame <- Filter(function(f) exists('ofile', f, inherits=FALSE), rev(sys.frames()))
    frame <- if (length(frame)) frame[[1]] else NULL
    path <- frame$ofile
    if (is.null(path)) path <- 'app.R'
    if (!is.character(path) || length(path)!=1L) return('')
    if (is.character(frame$lines) && length(frame$lines)) {
      script <- charToRaw(enc2utf8(paste0(paste(frame$lines, collapse='\n'), '\n')))
    } else if (file.exists(path)) {
      script <- readBin(path, 'raw', file.size(path))
    } else if (startsWith(path,'https://raw.githubusercontent.com/thenerdiestwanderer-cell/Vet_Anatomy/') &&
               endsWith(path,'/app.R')) {
      con <- url(path, 'rb'); on.exit(close(con))
      script <- readBin(con, 'raw', 2000000L)
    } else return('')
    if (!grepl(enc2utf8(js), rawToChar(script), fixed=TRUE, useBytes=TRUE)) return('')
    for (name in c('skeletal.glb','muscular.glb')) {
      f <- file.path(folder,name)
      script <- c(script,readBin(f,'raw',file.size(f)))
    }
    digest::digest(script, algo='sha256', serialize=FALSE)
  }
  review_id <- tryCatch(assessment_id(), error=function(e) '')
  flags <- paste0(flags,'window.vetReviewId="',review_id,'";')
  if (identical(getOption('vet.rebuilt'), 'junctions')) flags <- paste0(flags,'window.vetRebuilt="junctions";')
  if (isTRUE(getOption('vet.rebuilt'))) flags <- paste0(flags,'window.vetRebuilt=true;')
  if (isTRUE(getOption('vet.tendons'))) flags <- paste0(flags,'window.vetTendons=true;')
  if (identical(getOption('vet.tendons'), 'back')) flags <- paste0(flags,'window.vetTendons="back";')
  if (identical(getOption('vet.tendons'), 'forepaw')) flags <- paste0(flags,'window.vetTendons="forepaw";')
  layer_button <- function(id,label) tags$button(type='button',disabled=NA,`data-layer`=id,`aria-pressed`='false',label)
  view_button <- function(id,label) tags$button(type='button',`data-dir`=id,label)
  ui <- fluidPage(
    tags$head(tags$title('Vet Anatomy Lab'),
      tags$style(HTML('body{background:#f3f5f6;color:#23313a} .container-fluid{max-width:1500px;margin:auto;padding:22px} #view{height:65vh;min-height:350px;border:1px solid #d6dde0;border-radius:10px;overflow:hidden} #view canvas{display:block} .tools{display:flex;align-items:center;gap:9px;flex-wrap:wrap;margin:12px 0} #structure{max-width:320px;padding:7px} button{background:white;border:1px solid #cbd5d9;border-radius:6px;padding:7px 12px} button.active{background:#176d60;border-color:#176d60;color:white} .muted{color:#5c6b73;font-size:13px} label{margin:0}')),
      tags$script(type='importmap',HTML(sprintf('{"imports":{"three":"%sbuild/three.module.js","three/addons/":"%sexamples/jsm/"}}', modules, modules)))),
    tags$h2('Vet Anatomy Lab'),tags$p('Canine anatomy — V0.12 anatomy review preview'),
    tags$details(tags$summary('Round 1 — anatomy references and coverage audit'),
      tags$p('Inventory checks only. Source references are for independent comparison, not certification of 3D surfaces. The original anatomy is the default; experimental tendon widening is opt-in. Original atlas vertices are unchanged; new experimental shoulder candidates are reported separately.'),
      tags$table(tags$tbody(id='auditRows')),
      tags$p(tags$a(href='https://canineosteology.vetmed.auburn.edu/',target='_blank',rel='noopener','Auburn canine osteology'),' | ',
        tags$a(href='https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-3-proximal-limb/',target='_blank',rel='noopener','UMN forelimb dissection'),' | ',
        tags$a(href='https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-proximal-pelvic-limb/',target='_blank',rel='noopener','UMN deep hip dissection'),' | ',
        tags$a(href='https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-3-distal-pelvic-limb/',target='_blank',rel='noopener','UMN distal hindlimb dissection'),' | ',
        tags$a(href='https://pubmed.ncbi.nlm.nih.gov/16229435/',target='_blank',rel='noopener','Calcaneal tendon ultrasound study'))),
    tags$div(class='tools',role='group',`aria-label`='Anatomical layers',layer_button('skeletal','Bones'),layer_button('muscular','Muscles'),
      tags$button(type='button',id='openComparison',disabled=NA,'Compare models'),
      tags$button(type='button',id='openLab',disabled=NA,class='active','Anatomy lab'),
      tags$button(type='button',id='openTendons',disabled=NA,'Tendon close-up')),
    HTML(r"---(
<style>
#lab {color:#163337;background:#fafbf9;width:min(96vw,1500px);height:92vh;max-width:96vw;max-height:95vh;border:none;border-radius:14px;padding:0}
#lab::backdrop{background:#14282cd9}
#lab[open]{display:grid;grid-template-rows:auto minmax(0,1fr)}
#lab [hidden]{display:none!important}
#lab header,#lab nav,#lab .rowLab{display:flex;align-items:center;flex-wrap:wrap;gap:7px}
#lab header{padding:14px 20px;border-bottom:1px solid #dfe6e3;background:white}
#lab header strong{margin-right:auto;font-size:19px}
#lab nav{margin-right:auto}
#lab main{display:grid;grid-template-columns:minmax(0,1fr) 340px}
#labPlot{position:relative;overflow:hidden;background:#ecf1f1}
#labPlot canvas{display:block;position:absolute;inset:0}
#labView,#labCaption{position:absolute;z-index:1;margin:14px;left:0}
#labCaption{bottom:0;background:#ffffffed;padding:8px 12px;border-radius:6px;font-size:13px;pointer-events:none}
#lab aside{border-left:1px solid #dfe6e3;padding:18px;overflow:auto;background:white;min-width:0}
#lab section{margin:14px 0}
#attachmentPanel{margin-bottom:14px}
#lab select{display:block;width:100%;background:white;border:1px solid #b7c8c9;padding:9px;border-radius:6px;margin:5px 0 12px}
#lab label,#lab dt{display:block;margin-top:12px;font-weight:600}
#lab p{margin:10px 0;line-height:1.45}
#lab a,#lab dt{color:#10675e}
#lab small{display:block;color:#4c6466;font-size:13px;margin-top:10px}
#lab button:disabled{opacity:.55}
#lab input[type=range]{accent-color:#126b5e;width:100%}
#labReport,#scanState,#labLegend{white-space:pre-line;overflow-wrap:anywhere}
#labAssess{overflow-wrap:anywhere}
#labAssess summary{cursor:pointer;font-weight:600;color:#11675e;margin:12px 0}
#labAssess progress{width:100%;height:10px;accent-color:#176d60}
#labAssess .rowLab{margin:8px 0}
#labAssess button{font-size:13px;padding:7px 9px}
#labAssess label{font-size:14px;min-width:0}
#assessForm .rowLab label{flex:1;margin:0}
#assessForm input:not([type=checkbox]),#assessForm textarea{display:block;font:400 14px/1.4 system-ui;width:100%;box-sizing:border-box;min-width:0;padding:8px 6px;border:1px solid #b7c8c9;border-radius:6px;margin-top:4px}
#assessTip,#assessFlag:not(:empty){border-radius:6px;background:#eaf4f1;color:#14483f;padding:10px;font-size:14px}
#assessFlag:not(:empty){background:#fff2de;color:#714613}
#assessTotals div{white-space:pre-line;line-height:1.65}
#assessStatus,#assessResult{color:#795215;font-weight:600}
#labNote{border-top:1px solid #dfe6e3;padding-top:10px}
#lab .key{display:inline-block;border-radius:50%;width:10px;height:10px;margin-right:4px}
@media(max-width:800px){
 #lab main{display:grid;grid-template-columns:100%;grid-template-rows:40% 60%;overflow:hidden}
 #lab header{padding:8px}#lab nav{order:3;gap:3px}
 #lab button{font-size:12px;padding:6px}#lab aside{padding:10px 16px}
 #labView,#labCaption{margin:6px}#labCaption{font-size:11px;padding:4px 6px}
}
</style>
<dialog id="lab" aria-label="Canine anatomy workspace">
<header><strong>Canine anatomy</strong><nav>
<button data-mode="Review">Review</button><button data-mode="Extrinsic">Extrinsic</button><button data-mode="Fibers">Fibers</button>
<button data-mode="Move">Move</button><button data-mode="Dissect">Dissect</button><button data-mode="Study">Study</button>
<button data-mode="Assess">Assess</button>
</nav><button id="labClose">Close</button></header>
<main><div id="labPlot">
<div id="labView" class="rowLab"><button id="labFrame">Fit view</button><button id="labFlip">Opposite side</button></div>
<div id="labCaption" role="status"></div></div>
<aside>
<div id="labChoice"><label for="labPick">Structure</label><select id="labPick"></select>
<small id="labSource"></small></div>
<section id="labAssess" hidden>
<p id="assessStatus" role="status"></p>
<div id="assessReady" hidden>
<div class="rowLab"><button id="assessExport">Save review file</button><button id="assessResume">Resume</button></div>
<details id="assessTotals"><summary>Progress by group</summary><div></div><button id="nextFlag">Next atlas flag</button></details>
<label for="assessGroup">Review group</label>
<select id="assessGroup"></select>
<progress id="assessBar" aria-label="Independently confirmed"></progress>
<small id="assessCount"></small>
<label for="assessItem">Structure</label>
<select id="assessItem"></select>
<div class="rowLab"><button id="assessPrev">Previous</button><button id="assessNext">Next pending</button><button id="assessTwin">Swap side</button></div>
<div id="assessEnds" class="rowLab"><button id="assessStart">Start</button><button id="assessEnd">End</button><button id="assessInside">See through belly</button></div>
<p id="assessTip"></p><p id="assessFlag"></p>
<small id="assessHint"></small><a id="assessReference" target="_blank" rel="noopener">Anatomy reference ↗</a>
<div id="assessPicture"></div>
<details><summary>How to assess</summary>
<p>Rotate the model. Compare the side, shape, course and attachment landmarks with a labeled dog specimen or dissection. Check the traced boundary from more than one angle. Describe any disagreement and address each flag.</p>
<p>Use Looks right for a visual impression. Only a documented independent comparison counts toward 96% in each group. The app cannot verify your evidence.</p>
<p>Save the review file before quitting. Resume it on the same version. Keep it private. Photos stay in this tab and are excluded from the file.</p>
</details>
<div id="assessForm">
<label>Decision<select data-entry="decision"><option value="pending">Pending</option><option value="visual">Looks right · visual check</option><option value="correction">Needs correction</option><option value="confirmed">Independently confirmed</option></select></label>
<label>Landmarks and findings<textarea data-entry="landmarks" rows="3" maxlength="2000" autocomplete="off" placeholder="Which landmark did you check? What matched or needs correction?"></textarea></label>
<label>Independent reference<input data-entry="evidence" type="text" maxlength="600" autocomplete="off" placeholder="Specimen ID and image, or source and figure"></label>
<div class="rowLab"><label>Reviewer<input data-entry="reviewer" type="text" maxlength="120" autocomplete="off"></label><label>Date<input type="date" data-entry="date"></label></div>
<label id="assessAttest" hidden><input type="checkbox" data-entry="independent"> I checked this structure against independent evidence and resolved any flags.</label>
<button id="assessSave" class="active">Record assessment</button>
<p id="assessResult" role="status"></p>
</div></div>
</section>
<section id="labReview">
<label for="attachments">Tendon attachments</label>
<select id="attachments"><option value="">Original surfaces</option></select>
<div id="attachmentPanel" hidden>
<label for="slip">Highlight a path</label><select id="slip"></select>
<div id="hindView" hidden><label for="hindFace">Hind paw view</label><select id="hindFace"><option value="dorsal">Dorsal</option><option value="plantar">Plantar</option></select></div>
<button id="focusFoot" disabled>Zoom to insertion</button>
<button id="focusBand" hidden>Zoom to junction</button>
<div id="junctionTools" hidden>
<label><input type="checkbox" id="showBoundary" checked> Trace estimated junction</label>
<small id="junctionNote"></small>
</div>
<label><input type="checkbox" id="showLinks" checked> Show estimated paths</label>
<p id="attachmentDetail"></p>
<small>Contact is built into the preview. The exact footprints still need specimen review.</small>
</div>
<button id="scan" class="active">Check atlas</button> <button id="saveScan" disabled>Save report</button>
<p id="scanState" role="status"></p><p id="labReport"></p>
<small>Checks the loaded rest surfaces. Overlap can reflect contact, modeled tendons or a collision. Distances measure the nearest surface on a target bone, which can be far from the actual attachment. Context distances include indirect pathways and have no pass threshold.</small>
</section>
<section id="labExtrinsic" hidden>
<strong>Tendon close-ups</strong>
<div class="rowLab" style="margin-top:7px"><button id="extraFore">Latissimus dorsi</button><button id="extraHind">Iliopsoas</button></div>
<div class="rowLab">
<div><label for="extraRegion">Region</label><select id="extraRegion"><option value="fore">Forelimb</option><option value="hind">Hindlimb</option></select></div>
<div><label for="extraSide">Side</label><select id="extraSide"><option value="L">Left</option><option value="R">Right</option></select></div>
</div>
<label for="extraMuscle">Muscle group</label><select id="extraMuscle"></select>
<div id="shoulderCompare" hidden>
<div class="rowLab"><button id="shoulderCourse">Compare muscles</button><button id="shoulderEnds">Compare insertions</button></div>
<label for="shoulderLayer">Shoulder layers</label>
<select id="shoulderLayer"><option value="latissimus">Latissimus dorsi</option><option value="both">Latissimus dorsi and teres major</option><option value="teres">Teres major</option><option value="minor">Teres minor</option></select>
<small>Switch layers at the same angle. <span class="key" style="background:#00877d"></span>Teres major shares the medial insertion with latissimus. <span id="shoulderGap"></span> <span class="key" style="background:#77449d"></span>Teres minor inserts laterally.</small>
<p id="minorCaution" hidden>The purple candidate needs review. Check the broad scapular origin and the level of its separate humeral attachment.</p>
</div>
<div id="extraPicker"><label for="extraPart">Trace a part</label><select id="extraPart"></select></div>
<label for="extraBones">Skeleton</label>
<select id="extraBones"><option value="auto">Auto · hide bones at small junctions</option><option value="all">Regional bones</option><option value="ends">Attachment bones only</option><option value="off">Hide bones</option></select>
<p><span class="key" style="background:#9f2825"></span>Muscle &nbsp; <span class="key" style="background:#f5e1bc"></span>Connective tissue</p>
<label for="extraTissue">Muscle–tendon interface</label>
<select id="extraTissue"><option value="intact">Intact muscle</option><option value="inside">See through the belly</option><option value="tendon">Reveal tendon and attachment sheets</option><option value="belly">Muscle belly alone</option></select>
<label><input type="checkbox" id="extraTrace"> Trace estimated junctions</label>
<div id="extraInfo">
<p id="extraRoute"></p>
<div id="extraZoom"><label>Zoom to junction</label>
<div class="rowLab"><button id="extraProximal">Start junction</button><button id="extraDistal">End junction</button></div></div>
<p id="extraDetail" role="status"></p>
<small id="extraShape" hidden>MusculoskeletalDog proportions fitted to this atlas. The junction is estimated.</small>
<div class="rowLab"><button id="extraOrigin">Zoom to start</button><button id="extraInsertion">Zoom to end</button></div>
<dl><dt>Origin</dt><dd id="extraStart"></dd><dt>Group insertion</dt><dd id="extraEnd"></dd></dl>
<a id="extraRef" target="_blank" rel="noopener">Anatomy reference</a>
</div>
<p id="extraNote"></p>
<small>Estimated rest pose. Bone contacts sample the larger attachment areas. Interface depths and fiber endings await independent review.</small>
</section>
<section id="labFibers">
<p><span class="key" style="background:#b53532"></span>Muscle belly &nbsp; <span class="key" style="background:#dfcca2"></span>Tendon</p>
<label><input type="checkbox" id="fiberShow" checked> Show estimated fiber direction</label>
<p id="fiberInfo"></p>
<small>Color follows the atlas tendon weight. Lines trace local directions estimated by the source. Individual muscle heads retain their original surfaces.</small>
</section>
<section id="labMove" hidden>
<p id="rigStatus" role="status"></p>
<fieldset id="rigPanel" disabled>
<label for="joint">Joint and side</label><select id="joint"></select>
<label for="bend">Angle from rest <span id="angle"></span></label>
<input type="range" id="bend" step="1" value="0">
<div class="rowLab"><button id="rest">Rest</button><button id="focusJoint">Focus joint</button></div>
<p id="labLegend"></p>
<label for="gait">Motion study</label><select id="gait"><option>Joint cycle</option><option>Walk</option><option>Trot</option><option>Run</option></select>
<button id="play" class="active">Play</button>
<label><input type="checkbox" id="rigContext" checked> Show surrounding muscles</label>
<label><input type="checkbox" id="fascia"> Highlight fascia lata region</label>
</fieldset>
<small>MusculoskeletalDog · illustrative joint rotations with weighted soft tissue. The motion cycles omit ground contact, force and activation. Colors indicate opposing actions. Endpoint span ignores tendon wrapping.</small>
</section>
<section id="labDissect" hidden>
<div class="rowLab"><button id="labZoom">Focus</button><button id="labHide">Remove</button><button id="labUndo">Undo</button><button id="labRestore">Restore all</button></div>
<label for="labPeel">Peel muscle layers</label>
<select id="labPeel"><option value="1">All layers</option><option value="2">Intermediate and deep</option><option value="3">Deep only</option><option value="4">Skeleton</option></select>
<label for="labAlpha">Soft tissue opacity</label><input id="labAlpha" type="range" min="0" max="100" value="100">
<label for="labPlane">Section</label>
<select id="labPlane"><option value="">External view</option><option value="x">Sagittal</option><option value="y">Dorsal</option><option value="z">Transverse</option></select>
<input aria-label="Section position" id="labSlice" type="range" min="0" max="100" value="50">
<label><input type="checkbox" id="labReverse"> View from other cut face</label>
<p><button id="labCT">Compare left calf with CT</button></p>
<small>Click a surface to select it. Layer assignments approximate regional depth. Cuts reveal open mesh interiors. CT comparison uses three segmented surfaces from the original greyhound.</small>
</section>
<section id="labStudy" hidden>
<button id="askQuiz">Test me</button>
<div id="exam" hidden><label for="answer"></label><select id="answer"></select><button id="grade">Check answer</button><p id="mark" role="status"></p></div>
</section>
<span id="photoHome" hidden></span><details id="photoTool"><summary>Compare a specimen photo</summary>
<p><button id="choosePhoto">Open image, ZIP or DOCX</button></p>
<small>Images stay in this browser until the lab closes. Opens JPEG, PNG and WebP files.</small>
<div id="photoArea" hidden><select aria-label="Photo" id="photoList"></select>
<img id="labPhoto" style="width:100%" alt="Local specimen reference"><button id="clearPhoto">Clear</button></div>
<small id="photoStatus" role="status"></small></details>
<div id="reading"><dl id="fields"></dl><a id="chapter" target="_blank" rel="noopener"></a>
<div id="siteReading" hidden><p id="siteCheck"></p>
<p><a id="siteBook" href="https://shop.elsevier.com/books/guide-to-the-dissection-of-the-dog/evans/978-0-323-39165-8" target="_blank" rel="noopener"></a></p>
<a id="siteOrigin" target="_blank" rel="noopener">Origin reference ↗</a>
<a id="siteEnd" target="_blank" rel="noopener">Insertion reference ↗</a></div></div>
<small id="labNote">Independent anatomical confirmation pending. For study and model review only.</small>
</aside></main></dialog>
)---"),
    HTML(r"---(<style>
 #compareDialog{width:min(96vw,1600px);max-width:96vw;max-height:95vh;color:#153338;background:#fff;border:0;border-radius:14px;padding:20px 24px}
 #compareDialog::backdrop{background:#102830aa}
 #compareDialog [hidden]{display:none!important}
 #compareDialog header,#compareDialog .bar{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
 #compareDialog h3{font-size:22px;font-weight:600;margin:0 auto 0 0}
 #compareDialog .bar{margin:16px 0}
 #compareDialog select{padding:8px;border:1px solid #afc6c6;border-radius:6px;background:white;max-width:100%}
 #compareDialog a{color:#09695f}
 #comparePlot{height:55vh;min-height:280px;background:#f1f5f5}
 #comparePlot canvas{display:block;width:100%;height:100%}
 #compareLabels{display:flex;margin-top:10px}
 #compareLabels div{flex:1;text-align:center;min-width:0;overflow-wrap:anywhere}
 #compareLabels strong{font-size:17px;display:block}
 #compareLabels span{font-size:13px;color:#536970}
 #compareNote{margin:16px 0 4px}
 #compareDialog footer{font-size:13px;color:#536970}
 #compareDialog button:disabled{opacity:.6}
 @media(max-width:650px){#compareDialog{padding:12px}#compareLabels strong{font-size:12px}#comparePlot{height:37vh;min-height:210px}#compareDialog .bar{gap:8px;margin:10px 0}#compareLabels{align-items:baseline}#compareLabels span{font-size:11px}}
</style>
<dialog id="compareDialog" aria-labelledby="compareTitle">
 <header><h3 id="compareTitle">Canine model comparison</h3>
 <button id="closeComparison" type="button">Return to atlas</button></header>
 <div class="bar">
  <select id="comparePart" aria-label="Anatomy to compare"></select>
  <select id="compareSide" aria-label="Side"><option value="L">Left</option><option value="R">Right</option></select>
  <button id="compareBack" type="button">Caudal</button>
  <button id="compareReset" type="button">Reset view</button>
  <label><input type="checkbox" id="sameScale"> Shared scale</label>
  <label hidden id="ctToggle"><input type="checkbox" id="showCT" checked> Greyhound CT</label>
  <button id="addSpecimen" type="button">Add greyhound CT (431 MiB)</button>
 </div>
 <div id="comparePlot"></div>
 <div id="compareLabels"></div>
 <p id="compareNote" role="status"></p>
 <footer>Drag to rotate. Scroll to zoom. <span id="scaleNote"></span>
 <br>Private evaluation only. <a href="https://github.com/Ketbome/vet-atlas" target="_blank" rel="noopener">Vet Atlas</a> ·
 <a href="https://github.com/vittorione94/MusculoskeletalDog" target="_blank" rel="noopener">MusculoskeletalDog</a> ·
 <a href="https://doi.org/10.6084/m9.figshare.7240529.v2" target="_blank" rel="noopener">J. Hutchinson, RVC greyhound CT (CC BY 4.0)</a></footer>
</dialog>
)---"),
    tags$div(id='categories',class='tools',`aria-label`='Tissue visibility'),
    tags$div(class='tools',tags$select(id='structure',tags$option(value='','All structures')),tags$label(tags$input(id='isolate',type='checkbox'),' Isolate'),tags$label(tags$input(id='context',type='checkbox'),' Show skeleton')),
    tags$div(id='muscleTools',style='display:none;',
      tags$label(tags$input(id='rebuiltOnly',type='checkbox'),' Rebuilt muscles and tendons only'),
      tags$p(class='muted','Hide untouched atlas muscles. Estimated structures may leave gaps. Source review overrides this view.'),
      tags$div(class='tools',tags$select(id='muscleGroup',
        tags$option(value='all','All muscles'),tags$option(value='obturators','Internal & external obturators'),
        tags$option(value='hindlimb','Major pelvic limb muscles'),tags$option(value='hip','Hip & deep gluteal'),tags$option(value='thigh','Thigh'),tags$option(value='crus','Crus'),tags$option(value='calcaneal','Common calcaneal tendon complex'),
        tags$option(value='forelimb','Major thoracic limb muscles'),tags$option(value='shoulder','Shoulder & extrinsic'),tags$option(value='arm','Brachium'),tags$option(value='forearm','Antebrachium')),
        tags$label(tags$input(id='candidate',type='checkbox'),' Preview experimental tendon shape'),tags$button(type='button',id='hideMuscle','Hide selected muscle'),tags$button(type='button',id='restoreMuscles','Restore muscles')),
      tags$p(id='editNote',class='muted'),
      tags$div(class='tools',tags$label(tags$input(id='pawPreview',type='checkbox',checked=NA),' Estimated carpus and forepaw tendons'),
        tags$span(id='pawStatus',class='muted','Inspect both sides in Anatomy lab → Review → Tendon attachments.')),
      tags$div(class='tools',tags$label(tags$input(id='hindPreview',type='checkbox',checked=NA),' Estimated hock and hind paw tendons'),
        tags$span(id='hindStatus',class='muted','Includes origin and junction estimates. Heel edits disable the affected side.')),
      tags$details(open=NA,tags$summary('Hindlimb source anatomy review'),
        tags$p('Diagnostic view only: displays untouched source meshes with reconstructed overlays and experimental deformation excluded. Source names are not anatomical validation. Normal muscle grouping is unchanged.'),
        tags$div(class='tools',tags$label(tags$input(id='sourceReview',type='checkbox'),' Inspect original source muscles'),
          tags$select(id='sourceSide',tags$option(value='L','Left limb'),tags$option(value='R','Right limb')),
          tags$select(id='sourcePart',tags$option(value='all','Compare all three source meshes'),tags$option(value='gm','Original medial gastrocnemius'),tags$option(value='gl','Original lateral gastrocnemius'),tags$option(value='sdf','Original superficial digital flexor')),
          tags$button(type='button',id='sourceExport','Export source geometry audit')),
        tags$p(id='sourceReviewNote',class='muted','Open Muscles and enable source review.')),
      tags$details(open=NA,tags$summary('Common calcaneal tendon — bilateral reconstruction'),
        tags$p('The gastrocnemius and superficial digital flexor remain separate. Biceps femoris, semitendinosus and gracilis each have their own tendon extending to the calcaneal surface, with no standalone accessory tendon mesh. This display preserves their identities even where contributions may merge anatomically. The original source meshes and other insertions are unchanged. The grouped tarsal mesh uses an estimated tuber landmark.'),
        tags$div(class='tools',tags$button(type='button',id='cctBuild','Build calcaneal tendons'),
          tags$select(id='cctSide',tags$option(value='L','Left hock'),tags$option(value='R','Right hock')),
          tags$button(type='button',id='cctFocus','Focus hock'),
          tags$label(tags$input(id='cctPick',type='checkbox'),' Edit calcaneal attachment')),
        tags$p(id='cctNote',class='muted','Reconstruction is generated when the muscle layer opens.'),
        tags$p('Each muscle and its associated tendon components share one selectable name per side. Both gastrocnemius heads and their shared tendon display as Gastrocnemius. Selecting, highlighting, hiding, isolating, focusing and restoring a muscle acts on the entire group. Internal geometry remains separate for development. Digital insertions are not individually segmented.'),
        tags$p(tags$a(href='https://pubmed.ncbi.nlm.nih.gov/16229435/',target='_blank',rel='noopener','Normal canine tendon ultrasonography'),' | ',
          tags$a(href='https://pmc.ncbi.nlm.nih.gov/articles/PMC1636589/',target='_blank',rel='noopener','Common calcaneal tendon anatomy'),' | ',
          tags$a(href='https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-3-distal-pelvic-limb/',target='_blank',rel='noopener','UMN canine dissection'))),

      tags$details(open=NA,tags$summary('Muscle manager — select, isolate, hide and restore'),
        tags$p('Click a muscle on the 3D dog or choose it below. Hide removes it from view only. The camera stays in place; use Focus selected to zoom. Turn off Show skeleton above for a muscle-only view. Turn off Edit landmarks before selecting muscles by clicking.'),
        tags$div(class='tools',style='align-items:flex-start;',
          tags$div(style='flex:1;min-width:230px;',tags$label('Visible / selectable muscles',`for`='muscleList'),
            tags$select(id='muscleList',size='7',style='display:block;width:100%;max-width:500px;')),
          tags$div(style='display:flex;flex-wrap:wrap;gap:6px;max-width:350px;',
            tags$button(type='button',id='soloMuscleBtn','Isolate selected'),
            tags$button(type='button',id='clearSoloMuscleBtn','Exit isolation'),
            tags$button(type='button',id='removeMuscleBtn','Hide selected'),
            tags$button(type='button',id='focusMuscleBtn','Focus selected'),
            tags$button(type='button',id='undoHideBtn','Undo last hide'),
            tags$button(type='button',id='showAllMusclesBtn','Restore all muscles'))),
        tags$div(class='tools',tags$label('Hidden muscles',`for`='hiddenMuscleList'),
          tags$select(id='hiddenMuscleList',style='max-width:320px;'),
          tags$button(type='button',id='restoreOneBtn','Restore selected')),
        tags$p(id='muscleManagerNote',class='muted','Open Muscles to start.')),


      tags$details(open=NA,tags$summary('V0.9 — specimen-informed shoulder reconstruction (experimental)'),
        tags$p('Build six new candidates on the original bones. Green markers show editable landmark seeds. Select a side and muscle, enable landmark editing, and click the requested bone surface to correct each origin/insertion. Initial landmarks are estimates, not automatically recognized anatomical tubercles.'),
        tags$div(class='tools',tags$button(type='button',id='buildShoulder','Build / show six shoulder muscles'),
          tags$select(id='shoulderMuscle',tags$option(value='subscapularis','Subscapularis'),tags$option(value='teres-major','Teres major'),tags$option(value='teres-minor','Teres minor')),
          tags$select(id='shoulderSide',tags$option(value='L','Left'),tags$option(value='R','Right')),
          tags$button(type='button',id='shoulderFocus','Focus shoulder'),
          tags$label(tags$input(id='shoulderPick',type='checkbox'),' Edit landmarks'),
          tags$select(id='shoulderAnchor',tags$option(value='0','Origin center'),tags$option(value='1','Origin edge 1'),tags$option(value='2','Origin edge 2'),tags$option(value='3','Humeral insertion')),
          tags$button(type='button',id='shoulderExport','Export landmarks JSON')),
        tags$p(id='shoulderNote',class='muted','Candidates not built yet.'),
        tags$p(tags$a(href='https://ncstate.pressbooks.pub/unit2musculoskeletal/chapter/__unknown__/',target='_blank',rel='noopener','NC State shoulder dissection'),' | ',
          tags$a(href='https://pressbooks.umn.edu/dogcatanatomylabguide/chapter/part-3-proximal-limb/',target='_blank',rel='noopener','UMN canine dissection'),' | ',
          tags$a(href='https://pubmed.ncbi.nlm.nih.gov/37044376/',target='_blank',rel='noopener','MRI morphometry'))),

      tags$details(tags$summary('Original specimen comparison (STL)'),tags$p('Download and unzip the original greyhound dataset, then select an individual muscle STL. This displays its actual shape separately, not as a registered overlay.'),
        tags$a(href='https://ndownloader.figshare.com/files/13368233',target='_blank',rel='noopener','Download source archive'),
        tags$div(class='tools',tags$input(id='specimenFile',type='file',accept='.stl'),tags$button(type='button',id='returnAtlas','Return to atlas')),tags$p(id='sourceNote',class='muted'))),
    tags$div(class='tools',role='group',`aria-label`='Anatomical views',view_button('left','Left lateral'),view_button('right','Right lateral'),view_button('cranial','Cranial'),view_button('caudal','Caudal'),view_button('ventral','Ventral'),view_button('dorsal','Dorsal'),tags$button(type='button',id='reset','Reset')),
    tags$div(id='view'),tags$h4(id='selected','Skeleton'),tags$p(class='muted','Drag to rotate · Scroll to zoom · Click a structure to highlight'),tags$p(id='status',class='muted','Loading skeleton…'),
    tags$p(class='muted','Private evaluation only. Reference meshes are not validated for teaching or licensed for general commercial redistribution. ',tags$a(href='https://github.com/Ketbome/vet-atlas/blob/main/scripts/build-dog-skeletal.ts',target='_blank',rel='noopener','Skeletal source'),' · ',tags$a(href='https://github.com/Ketbome/vet-atlas/blob/main/scripts/build-dog-muscular.ts',target='_blank',rel='noopener','Muscle source'),' · ',tags$a(href='https://doi.org/10.6084/m9.figshare.7240529.v2',target='_blank',rel='noopener','Greyhound CT dataset')),
    tags$script(HTML(flags)),tags$script(type='module',HTML(js)))
  shiny::runApp(shinyApp(ui,server),launch.browser=getOption("shiny.launch.browser",TRUE))
})
