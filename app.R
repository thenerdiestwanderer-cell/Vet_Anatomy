# Vet Anatomy Lab V0.7 | experimental regional 3D tissue expansion (R 4.0+)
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
      code <- download.file(paste0('https://raw.githubusercontent.com/Ketbome/vet-atlas/main/public/models/dog/', name), tmp, mode='wb', quiet=TRUE)
      identical(as.integer(code), 0L) && valid(tmp) && file.copy(tmp, target, overwrite=TRUE)
    }, error=function(e) { message(conditionMessage(e)); FALSE })
    if (!ok && required) stop('Could not download skeletal.glb. Check internet access and try again.')
    ok
  }
  get_model('skeletal.glb', TRUE)
  muscle_ok <- get_model('muscular.glb')
  optional <- c('ligaments','cartilage','menisci','joint_capsules','intervertebral_discs')
  available <- c(muscular=muscle_ok, setNames(vapply(file.path(folder,paste0(optional,'.glb')),valid,logical(1)),optional))
  if ('vet_osteology_model' %in% names(shiny::resourcePaths())) shiny::removeResourcePath('vet_osteology_model')
  shiny::addResourcePath('vet_osteology_model', folder)
  flags <- paste0('window.vetAvailable={',paste(sprintf('"%s":%s',names(available),ifelse(available,'true','false')),collapse=','),'};')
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
 const resize=()=>{const w=host.clientWidth,h=host.clientHeight;if(w&&h){renderer.setSize(w,h);camera.aspect=w/h;camera.updateProjectionMatrix();}};
 new ResizeObserver(resize).observe(host);resize();renderer.setAnimationLoop(()=>{controls.update();renderer.render(scene,camera);});
 const names={skeletal:'Skeletal & Joint Anatomy',muscular:'Musculature'};
 const categories={bones:'Bones',sesamoids:'Sesamoid bones',cartilage:'Cartilage',menisci:'Menisci',ligaments:'Ligaments',joint_capsules:'Joint capsules',intervertebral_discs:'Intervertebral discs'};
 const tabs={skeletal:['bones','sesamoids','cartilage','menisci','ligaments','joint_capsules','intervertebral_discs'],muscular:[]};
 const colors={skeletal:0xe4d9c0,muscular:0xb65248,ligaments:0xe4e0cc,cartilage:0x85b9c5,menisci:0xa9c5bc,joint_capsules:0xc2c7b3,intervertebral_discs:0x8caaa6};
 const mats=Object.fromEntries(Object.entries(colors).map(([id,color])=>[id,new THREE.MeshStandardMaterial({color,roughness:.82})]));
 const muscleHighlight=new THREE.MeshStandardMaterial({color:0x0eac8d,roughness:.65});
 const layers=new Map(),loading=new Map();let active='skeletal',selected='',request=0,busy=false;
 const enabled=new Set(['bones','sesamoids',...Object.keys(window.vetAvailable).filter(id=>id!=='muscular'&&window.vetAvailable[id])]);
 const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);

 // Region membership is based on the source mesh names, not inferred geometry.
 const priority={
  obturators:/^obturator-(internus|externus)(?:_|$)/i,
  hip:/^(obturator|gluteus|gemell|quadratus-femoris|iliopsoas|tensor-fasciae-latae|piriformis)/i,
  thigh:/^(quadriceps-femoris|rectus-femoris|vastus|biceps-femoris|semitendinosus|semimembranosus|sartorius|gracilis|pectineus|adductor)/i,
  crus:/^(gastrocnemius|popliteus|tibialis|fibularis|peroneus|extensor-digitorum-(longus|lateralis)|flexor-digitorum-(superficialis|profundus)-pelvic)/i,
  shoulder:/^(supraspinatus|infraspinatus|subscapularis|deltoid|teres|coracobrachialis|serratus-ventralis|pectorales|latissimus-dorsi|trapezius|rhomboideus|brachiocephalicus|omotransversarius)/i,
  arm:/^(biceps-brachii|triceps-brachii|brachialis|anconeus|tensor-fasciae-antebrachii)/i,
  forearm:/^(extensor-carpi|flexor-carpi|extensor-digitorum-(communis|lateralis-thoracic)|flexor-digitorum-(superficialis|profundus)-thoracic|pronator|supinator|abductor-digiti|extensor-pollicis)/i
 };
 const slug=key=>key.replace(/^dog_muscular_/,'');
 const priorityGroup=key=>Object.keys(priority).some(g=>priority[g].test(slug(key)));
 // Experimental cross-section deformation: original vertices only; no subdivision.
 // Width is a transverse dimension, not a uniform scale of the whole model.
 function profile(key){const k=slug(key);
  if(/^obturator-(internus|externus)(?:_|$)/i.test(k))return {width:.14,depth:.04,cap:.0015,belly:true};
  if(/^flexor-digitorum-superficialis-pelvic/i.test(k))return {width:.48,depth:-.12,cap:.0025};
  if(/^gastrocnemius/i.test(k))return {width:.32,depth:.10,cap:.0025};
  if(/^(biceps-femoris|gracilis|semitendinosus)/i.test(k))return {width:.35,depth:-.05,cap:.0025};
  if(/^(quadriceps-femoris|rectus-femoris|vastus)/i.test(k))return {width:.28,depth:.04,cap:.002};
  if(/^(tibialis-cranialis|fibularis|extensor-digitorum-(longus|lateralis)|flexor-digitorum-profundus-pelvic)/i.test(k))return {width:.18,depth:.04,cap:.0015};
  return null;
 }
 function volumeCandidate(g,key){
  const cfg=profile(key),p=g.getAttribute('position'),n=p.count;
  if(!cfg||n<12)return null;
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
   if(move.length()>cfg.cap)move.setLength(cfg.cap);
   const y=x.clone().add(move);dst.set([y.x,y.y,y.z],i*3);const dist=move.length();max=Math.max(max,dist);if(dist>1e-7)moved++;
  }
  if(!moved){out.dispose();return null;}
  out.setAttribute('position',new THREE.BufferAttribute(dst,3));out.computeVertexNormals();out.computeBoundingBox();out.computeBoundingSphere();return {geometry:out,max,moved,weightSource:!!f};
 }

 let specimen=null,hiddenMuscles=new Set();
 function clearSpecimen(){if(specimen){scene.remove(specimen);specimen.geometry.dispose();specimen.material.dispose();specimen=null;}$('specimenFile').value='';$('sourceNote').textContent='';}
 function applyCandidate(){let count=0,max=0,fail=0;const show=$('candidate').checked;
  for(const [key,meshes] of layers.get('muscular')?.groups||[]){if(!profile(key))continue;for(const m of meshes){if(!m.userData.baseGeometry)m.userData.baseGeometry=m.geometry;
   if(show&&m.userData.candidate===undefined){try{m.userData.candidate=volumeCandidate(m.userData.baseGeometry,key);if(!m.userData.candidate)m.userData.candidate=false;}catch(e){fail++;console.warn('Surface candidate failed',key,e);}}
   if(show&&m.userData.candidate){m.geometry=m.userData.candidate.geometry;max=Math.max(max,m.userData.candidate.max);count++;}else m.geometry=m.userData.baseGeometry;}}
  $('editNote').textContent=show?count+' target meshes reshaped; maximum displacement '+(max*1000).toFixed(3)+' mm'+(fail?' · '+fail+' failed':'')+'. Original vertex counts; geometric ends pinned. Experimental shape, not anatomy-validated.':'Original atlas surfaces; no extra vertices.';
 }
 const directions={left:[-1,0,0],right:[1,0,0],cranial:[0,0,-1],caudal:[0,0,1],dorsal:[0,1,.0001],ventral:[0,-1,-.0001]};
 let direction=new THREE.Vector3(...directions.left);
 function label(id){return id.replace(/^dog_(skeletal|muscular|ligaments|cartilage|menisci|joint_capsules|intervertebral_discs)_/,'').replace(/_L(?=_|$)/,' (left)').replace(/_R(?=_|$)/,' (right)').replace(/[-_]/g,' ').replace(/^./,s=>s.toUpperCase());}
 function isSesamoid(id){return /patella|sesamoid|fabell/i.test(id);}
 async function load(id){
  if(layers.has(id))return layers.get(id);
  if(loading.has(id))return loading.get(id);
  const promise=(async()=>{const gltf=await loader.loadAsync('vet_osteology_model/'+id+'.glb');const root=gltf.scene,groups=new Map();let n=0;const audit={before:0,after:0,meshes:0,failed:[]};const cache=new Map();
   root.traverse(m=>{if(m.isMesh){if(id==='muscular'){const n=m.geometry.getAttribute('position').count;audit.before+=n;audit.after+=n;audit.meshes++;}const key=m.name||'unnamed_'+(++n);if(!groups.has(key))groups.set(key,[]);groups.get(key).push(m);m.userData.key=id+'|'+key;m.userData.layer=id;m.userData.originalMaterial=m.material;m.visible=false;}});
   if(!groups.size)throw Error('No geometry found in '+id);if(id==='muscular')console.info('Original muscle vertex audit',audit);scene.add(root);const layer={root,groups,audit};layers.set(id,layer);return layer;})();
  loading.set(id,promise);try{return await promise;}finally{loading.delete(id);}
 }
 function availableCategory(id){if(id==='bones')return true;if(id==='sesamoids')return [...(layers.get('skeletal')?.groups.keys()||[])].some(isSesamoid);return busy?!!window.vetAvailable[id]:layers.has(id);}
 function targetGroups(){const result=new Map();for(const [id,layer] of layers){for(const [key,meshes] of layer.groups){const category=id==='skeletal'?(isSesamoid(key)?'sesamoids':'bones'):id;
  const filter=$('muscleGroup').value;const target=active==='muscular'?id==='muscular'&&!hiddenMuscles.has(id+'|'+key)&&(filter==='all'||(filter==='hindlimb'?['hip','thigh','crus'].some(g=>priority[g].test(slug(key))):filter==='forelimb'?['shoulder','arm','forearm'].some(g=>priority[g].test(slug(key))):priority[filter]?.test(slug(key)))):tabs[active].includes(category)&&enabled.has(category);if(target)result.set(id+'|'+key,meshes);}}return result;}
 function displayLabel(key){return label(key.substring(key.indexOf('|')+1));}
 function update(){const candidates=targetGroups(),iso=$('isolate').checked,context=$('context').checked;if(selected&&!candidates.has(selected))selected='';for(const [id,layer] of layers){for(const [key,meshes] of layer.groups){const full=id+'|'+key,target=candidates.has(full);const boneContext=id==='skeletal'&&active!=='skeletal'&&context;for(const m of meshes){m.visible=!specimen&&((target&&(!iso||!selected||full===selected))||boneContext);m.material=target&&full===selected?muscleHighlight:(id==='muscular'?m.userData.originalMaterial:mats[id]);}}}
 menu.value=selected;$('selected').textContent=specimen?'Original STL specimen — unregistered':selected?displayLabel(selected):names[active];$('hideMuscle').disabled=active!=='muscular'||!selected||!!specimen;}
 function fillMenu(){const candidates=targetGroups();if(selected&&!candidates.has(selected))selected='';menu.replaceChildren(new Option('All visible structures',''));for(const id of [...candidates.keys()].sort((a,b)=>displayLabel(a).localeCompare(displayLabel(b))))menu.add(new Option(displayLabel(id),id));menu.disabled=candidates.size===0;menu.value=selected;}
 function drawCategories(){const panel=$('categories');panel.replaceChildren();for(const id of tabs[active]){const row=document.createElement('label'),input=document.createElement('input'),avail=availableCategory(id);input.type='checkbox';input.checked=avail&&enabled.has(id);input.disabled=!avail||busy;row.append(input,document.createTextNode(' '+categories[id]+(avail?'':' (not available yet)')));if(!avail)row.className='muted';input.onchange=()=>{if(input.checked)enabled.add(id);else enabled.delete(id);fillMenu();update();frame();};panel.append(row);}panel.hidden=active==='muscular';}
 function frame(dir=direction){direction=dir.clone().normalize();const box=new THREE.Box3();for(const {groups} of layers.values())for(const meshes of groups.values())for(const m of meshes)if(m.visible&&(!($('isolate').checked&&selected)||m.userData.key===selected))box.expandByObject(m);if(specimen)box.expandByObject(specimen);if(box.isEmpty())return;
  const center=box.getCenter(new THREE.Vector3()),r=Math.max(box.getSize(new THREE.Vector3()).length()/2,.005),v=THREE.MathUtils.degToRad(camera.fov),h=2*Math.atan(Math.tan(v/2)*camera.aspect),d=r/Math.sin(Math.min(v,h)/2)*1.10;
  controls.target.copy(center);camera.position.copy(center).addScaledVector(direction,d);camera.near=Math.max(r/1000,.00001);camera.far=d+10*r;camera.updateProjectionMatrix();controls.update();}
 async function switchTab(id){clearSpecimen();$('muscleTools').hidden=id!=='muscular';$('muscleTools').style.display=id==='muscular'?'block':'none';const ticket=++request;active=id;selected='';busy=true;$('isolate').checked=false;$('context').checked=id!=='skeletal';$('context').disabled=id==='skeletal';for(const b of document.querySelectorAll('[data-layer]')){const current=b.dataset.layer===id;b.classList.toggle('active',current);b.setAttribute('aria-pressed',String(current));}
  drawCategories();fillMenu();update();status.textContent='Loading '+names[id]+'…';const needed=id==='muscular'?['muscular']:tabs[id].filter(c=>c!=='bones'&&c!=='sesamoids'&&window.vetAvailable[c]);const errors=[];
  for(const part of needed){if(!window.vetAvailable[part])continue;try{await load(part);}catch(e){errors.push(part+': '+e.message);}}
  if(ticket!==request)return;busy=false;if(id==='muscular')applyCandidate();drawCategories();fillMenu();update();frame();const count=targetGroups().size;
  if(errors.length)status.textContent='Some geometry failed to load: '+errors.join('; ');
  else if(id==='muscular'){const a=layers.get('muscular')?.audit;status.textContent=count&&a?count+' muscle entries · '+a.before.toLocaleString()+' original vertices · no subdivision · experimental regional volume edits toggleable.':'Muscle model unavailable; skeleton shown for reference.';}
  else if(id==='skeletal')status.textContent=count+' visible skeletal/joint mesh entries · Not yet validated. Some costal cartilage is merged with ribs; other unavailable tissues are disabled.';

 }
 menu.onchange=()=>{clearSpecimen();selected=menu.value;update();if($('isolate').checked)frame();};
 $('isolate').onchange=()=>{update();frame();};$('context').onchange=()=>{update();frame();};
 $('reset').onclick=()=>{clearSpecimen();selected='';$('isolate').checked=false;update();frame(new THREE.Vector3(...directions.left));};
 for(const b of document.querySelectorAll('[data-dir]'))b.onclick=()=>frame(new THREE.Vector3(...directions[b.dataset.dir]));
 for(const b of document.querySelectorAll('[data-layer]'))b.onclick=()=>switchTab(b.dataset.layer);
 $('muscleGroup').onchange=()=>{clearSpecimen();selected='';fillMenu();update();frame();};
 $('candidate').onchange=()=>{clearSpecimen();applyCandidate();update();frame();};
 $('hideMuscle').onclick=()=>{if(selected){hiddenMuscles.add(selected);selected='';fillMenu();update();}};
 $('restoreMuscles').onclick=()=>{hiddenMuscles.clear();fillMenu();update();frame();};
 $('returnAtlas').onclick=()=>{clearSpecimen();update();frame();};
 $('specimenFile').onchange=async()=>{const file=$('specimenFile').files[0];if(!file)return;const ticket=request;try{
  const buffer=await file.arrayBuffer();if(ticket!==request||active!=='muscular')return;const geometry=new STLLoader().parse(buffer);geometry.computeBoundingBox();const box=geometry.boundingBox,extent=box.getSize(new THREE.Vector3()).length();if(!Number.isFinite(extent)||extent<=0)throw Error('Empty or invalid STL');
  const center=box.getCenter(new THREE.Vector3());geometry.translate(-center.x,-center.y,-center.z);geometry.scale(0.4/extent,0.4/extent,0.4/extent);geometry.computeVertexNormals();clearSpecimen();
  specimen=new THREE.Mesh(geometry,new THREE.MeshStandardMaterial({color:0xa64d45,roughness:.8,side:THREE.DoubleSide}));scene.add(specimen);$('sourceNote').textContent=file.name+' · '+(geometry.getAttribute('position').count/3).toLocaleString()+' STL triangles · native shape, display normalized; orientation and position NOT registered. Return to atlas to use anatomical views.';update();frame();
 }catch(e){$('sourceNote').textContent='STL could not load: '+e.message;}};
 const ray=new THREE.Raycaster(),p=new THREE.Vector2();let start;
 renderer.domElement.addEventListener('pointerdown',e=>start=[e.clientX,e.clientY]);renderer.domElement.addEventListener('pointerup',e=>{if(!start||Math.hypot(e.clientX-start[0],e.clientY-start[1])>5)return;const b=renderer.domElement.getBoundingClientRect();p.set((e.clientX-b.left)/b.width*2-1,-(e.clientY-b.top)/b.height*2+1);ray.setFromCamera(p,camera);const hit=ray.intersectObjects([...targetGroups().values()].flat().filter(m=>m.visible),false)[0];if(hit){selected=hit.object.userData.key;update();}});
 await load('skeletal');await switchTab('skeletal');
 }catch(e){status.textContent='Viewer failed: '+e.message+'. Check internet access and WebGL.';console.error(e);}
})();
)---"
  layer_button <- function(id,label) tags$button(type='button',`data-layer`=id,`aria-pressed`='false',label)
  view_button <- function(id,label) tags$button(type='button',`data-dir`=id,label)
  ui <- fluidPage(
    tags$head(tags$title('Vet Anatomy Lab'),
      tags$style(HTML('body{background:#f3f5f6;color:#23313a} .container-fluid{max-width:1500px;margin:auto;padding:22px} #view{height:65vh;min-height:350px;border:1px solid #d6dde0;border-radius:10px;overflow:hidden} #view canvas{display:block} .tools{display:flex;align-items:center;gap:9px;flex-wrap:wrap;margin:12px 0} #structure{max-width:320px;padding:7px} button{background:white;border:1px solid #cbd5d9;border-radius:6px;padding:7px 12px} button.active{background:#176d60;border-color:#176d60;color:white} .muted{color:#5c6b73;font-size:13px} label{margin:0}')),
      tags$script(type='importmap',HTML('{"imports":{"three":"https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js","three/addons/":"https://cdn.jsdelivr.net/npm/three@0.170.0/examples/jsm/"}}'))),
    tags$h2('Vet Anatomy Lab'),tags$p('Canine anatomy'),
    tags$div(class='tools',role='group',`aria-label`='Anatomical layers',layer_button('skeletal','Bones'),layer_button('muscular','Muscles')),
    tags$div(id='categories',class='tools',`aria-label`='Tissue visibility'),
    tags$div(class='tools',tags$select(id='structure',tags$option(value='','All structures')),tags$label(tags$input(id='isolate',type='checkbox'),' Isolate'),tags$label(tags$input(id='context',type='checkbox'),' Show skeleton')),
    tags$div(id='muscleTools',style='display:none;',
      tags$div(class='tools',tags$select(id='muscleGroup',
        tags$option(value='all','All muscles'),tags$option(value='obturators','Internal & external obturators'),
        tags$option(value='hindlimb','Major pelvic limb muscles'),tags$option(value='hip','Hip & deep gluteal'),tags$option(value='thigh','Thigh'),tags$option(value='crus','Crus'),
        tags$option(value='forelimb','Major thoracic limb muscles'),tags$option(value='shoulder','Shoulder & extrinsic'),tags$option(value='arm','Brachium'),tags$option(value='forearm','Antebrachium')),
        tags$label(tags$input(id='candidate',type='checkbox',checked='checked'),' Preview tissue expansion'),tags$button(type='button',id='hideMuscle','Hide selected muscle'),tags$button(type='button',id='restoreMuscles','Restore muscles')),
      tags$p(id='editNote',class='muted'),
      tags$details(tags$summary('Original specimen comparison (STL)'),tags$p('Download and unzip the original greyhound dataset, then select an individual muscle STL. This displays its actual shape separately, not as a registered overlay.'),
        tags$a(href='https://ndownloader.figshare.com/files/13368233',target='_blank',rel='noopener','Download source archive'),
        tags$div(class='tools',tags$input(id='specimenFile',type='file',accept='.stl'),tags$button(type='button',id='returnAtlas','Return to atlas')),tags$p(id='sourceNote',class='muted'))),
    tags$div(class='tools',role='group',`aria-label`='Anatomical views',view_button('left','Left lateral'),view_button('right','Right lateral'),view_button('cranial','Cranial'),view_button('caudal','Caudal'),view_button('ventral','Ventral'),view_button('dorsal','Dorsal'),tags$button(type='button',id='reset','Reset')),
    tags$div(id='view'),tags$h4(id='selected','Skeletal & Joint Anatomy'),tags$p(class='muted','Drag to rotate · Scroll to zoom · Click a structure to highlight'),tags$p(id='status',class='muted','Loading skeleton…'),
    tags$p(class='muted','Private evaluation only. Reference meshes are not validated for teaching or licensed for general commercial redistribution. ',tags$a(href='https://github.com/Ketbome/vet-atlas/blob/main/scripts/build-dog-skeletal.ts',target='_blank',rel='noopener','Skeletal source'),' · ',tags$a(href='https://github.com/Ketbome/vet-atlas/blob/main/scripts/build-dog-muscular.ts',target='_blank',rel='noopener','Muscle source'),' · ',tags$a(href='https://doi.org/10.6084/m9.figshare.7240529.v2',target='_blank',rel='noopener','Greyhound CT dataset')),
    tags$script(HTML(flags)),tags$script(type='module',HTML(js)))
  shiny::runApp(shinyApp(ui,function(input,output,session){}),launch.browser=TRUE)
})
