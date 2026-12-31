// Render each loaded surface alone on a 10 by 10 grid of camera directions.
window.runChecks = async () => {
  const sources = [];
  function collect(group, name, geometry, matrix) {
    const mesh = new THREE.Mesh(geometry, material);
    if (matrix) mesh.applyMatrix4(matrix);
    sources.push({group, name, mesh});
  }
  const material = new THREE.MeshBasicMaterial({color:0xffffff, side:THREE.DoubleSide});
  if (!$('pawPreview').checked || !$('hindPreview').checked || paws.size!==32) throw Error('Missing paw preview');
  for (const [key,paw] of paws) {
    const m=layers.get('muscular').groups.get(key)[0];
    if (m.geometry!==paw.combined) throw Error('Original strand visible '+key);
    collect(paw.region==='paw'?'Forepaw':'Hind',key,m.geometry,m.matrixWorld);
    if(paw.heel){
      const heel=layers.get('muscular').groups.get(paw.heel.part)[0];
      if(heel.geometry!==paw.heel.geometry)throw Error('Missing heel adjustment '+key);
      collect('HeelFit',heel.name,heel.geometry,heel.matrixWorld);
    }
    if(paw.tail){
      const tail=layers.get('muscular').groups.get(plantarPart+key.slice(-1))[0];
      if(tail.geometry!==paw.tail||tail.geometry===tail.userData.baseGeometry)throw Error('Stale plantar continuation');
      collect('Hind',tail.name,tail.geometry,tail.matrixWorld);
    }
  }
  $('pawPreview').click();
  $('hindPreview').click();
  for (const [name, meshes] of layers.get('muscular').groups) {
    for (const mesh of meshes) {
      mesh.updateWorldMatrix(true,false);
      const group = mesh.userData.experimentalCct ? 'Calcaneal' :
                    mesh.userData.elbowFit ? 'Elbow' : mesh.userData.experimentalShoulder ? 'Shoulder' : mesh.userData.forearmFit ? 'Forearm belly' : 'Atlas';
      collect(group, name, mesh.geometry, mesh.matrixWorld);
    }
  }
  const rest = new Map();
  for (const layer of ['skeletal','muscular']) {
    for (const [key,[m]] of layers.get(layer).groups) rest.set(key,m);
  }
  for (const side of ['L','R']) {
    for (const region of ['flexors','triceps','quadriceps','paw','hind','rootsFore','rootsHind']) {
      for (const r of attachmentPlan(rest,region,side)) collect('Attachments',r.key,r.geometry);
    }
  }
  for (const r of girdleModel(rest)) {
    collect('Extrinsic',r.key,r.geometry);
    if(r.belly){
      collect('Muscle belly',r.key,r.belly);
      collect('Connective tissue',r.key,r.connective);
    }
  }
  $('candidate').click();
  for (const [name, meshes] of layers.get('muscular').groups) {
    for (const mesh of meshes) {
      if (!mesh.userData.candidate) continue;
      const before=mesh.userData.baseGeometry.getAttribute('position');
      const after=mesh.geometry.getAttribute('position');
      if (before.count!==after.count) throw Error('Changed vertex count: '+name);
      const delta=V3(), a=V3(), linear=new THREE.Matrix3().setFromMatrix4(mesh.matrixWorld);
      let max=0;
      for(let i=0;i<after.count;i++){
        delta.fromBufferAttribute(after,i).sub(a.fromBufferAttribute(before,i)).applyMatrix3(linear);
        max=Math.max(max,delta.length());
      }
      if (!(max>0 && max<=.0015001)) throw Error('Preview displacement in metres: '+max+' '+name);
      collect('Preview',name,mesh.geometry,mesh.matrixWorld);
    }
  }
  console.log('QA '+$('editNote').textContent);
  $('candidate').click();
  for (const meshes of layers.get('muscular').groups.values()) {
    for (const m of meshes) {
      if (m.userData.baseGeometry && m.geometry!==m.userData.baseGeometry)
        throw Error('Original surface not restored: '+m.name);
    }
  }
  for (const [name,g] of dog.muscles) collect('MusculoskeletalDog',name,g);
  greyhound.forEach((g,i)=>collect('Greyhound', ['Lateral','Medial','Flexor'][i],g));

  const tile = 96, width = 10*tile, pixels = new Uint8Array(width*width*4);
  const target = new THREE.WebGLRenderTarget(width,width);
  const view = new THREE.OrthographicCamera(-1,1,1,-1,0.01,8);
  const stage = new THREE.Scene(), rows = [];
  const angles = Array.from({length:100}, (_,i)=>{
    const y = 1-(2*i+1)/100, r = Math.sqrt(1-y*y), az = i*Math.PI*(3-Math.sqrt(5));
    return new THREE.Vector3(r*Math.cos(az),y,r*Math.sin(az));
  });
  const gpu = new THREE.WebGLRenderer();
  gpu.setRenderTarget(target);
  gpu.setClearColor(0);
  gpu.autoClear = false;
  for (const {group,name,mesh} of sources) {
    const g = mesh.geometry, pos = g.getAttribute('position'), idx = g.index;
    if (!pos.count || !pos.array.every(Number.isFinite) ||
        (idx && (!idx.count || !idx.array.every(x=>x<pos.count))) || (idx||pos).count%3)
      throw Error('Invalid geometry: '+name);
    const box = new THREE.Box3().setFromObject(mesh,true);
    const radius = box.getSize(V3()).length()/2;
    if (!(radius>0 && Number.isFinite(radius))) throw Error('Invalid bounds: '+name);
    mesh.position.sub(box.getCenter(V3())).multiplyScalar(.90/radius);
    mesh.scale.multiplyScalar(.90/radius);
    stage.add(mesh);
    gpu.clear();
    angles.forEach((v,i)=>{
      target.viewport.set(i%10*tile, Math.floor(i/10)*tile, tile,tile);
      gpu.setRenderTarget(target);
      view.position.copy(v).multiplyScalar(3);
      view.lookAt(0,0,0);
      gpu.render(stage,view);
    });
    gpu.readRenderTargetPixels(target,0,0,width,width,pixels);
    if (gpu.getContext().getError() || gpu.getContext().isContextLost()) throw Error('WebGL error '+name);
    const hits = new Uint32Array(100), clipped = new Set();
    for (let y=0;y<width;y++) for (let x=0;x<width;x++) {
      if (!pixels[4*(x+y*width)]) continue;
      const i = Math.floor(y/tile)*10+Math.floor(x/tile);
      hits[i]++;
      if (x%tile===0||y%tile===0||x%tile===tile-1||y%tile===tile-1) clipped.add(i);
    }
    const bad = angles.map((_,i)=>i).filter(i=>!hits[i]||clipped.has(i));
    rows.push({group,name,passed:100-bad.length,failed:bad.length,minPixels:Math.min(...hits),bad});
    stage.remove(mesh);
    if (rows.length%25===0) {
      console.log('QA rendered '+rows.length+' / '+sources.length);
      await new Promise(resolve=>setTimeout(resolve,0));
    }
  }
  gpu.setRenderTarget(null);
  target.dispose();material.dispose();gpu.dispose();
  for(const [group,n] of Object.entries({Elbow:8,Atlas:115,Shoulder:6,Calcaneal:20,Attachments:132,Extrinsic:68,'Muscle belly':66,'Connective tissue':66,'Forearm belly':8,Forepaw:14,Hind:20,HeelFit:6,Preview:12,MusculoskeletalDog:262,Greyhound:3})){
    if(rows.filter(r=>r.group===group).length!==n)throw Error('Incomplete '+group+' inventory');
  }
  return rows;
};
