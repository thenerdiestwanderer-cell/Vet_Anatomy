// Injected at setupLab's return by release.py. Never exposed by the application.
window.testLab = async ({seed, names, cases}) => {
  const {MeshBVH}=await import('./vet_osteology_model/three-mesh-bvh-0.8.3.js');
  const results=[];
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  const set=(id,x)=>{
    const el=$(id);
    if(typeof x==='boolean')el.checked=x;else el.value=x;
    el.dispatchEvent(new Event('input'));
  };
  const sample=list=>list[Math.floor(random()*list.length)];
  // Mulberry32. A fixed test size and separate stream per family.
  let state;
  function random(){
    let x=state=(state+0x6D2B79F5)>>>0;
    x=Math.imul(x^x>>>15,x|1);
    x^=x+Math.imul(x^x>>>7,x|61);
    return ((x^x>>>14)>>>0)/4294967296;
  }
  function trials(group,fn){
    state=(seed^Math.imul(results.length+1,0x9e3779b9))>>>0;
    const failed=[];
    for(let i=0;i<cases.length;i++){
      try{fn(i);}catch(e){failed.push([i,e.message]);}
    }
    results.push({group,passed:cases.length-failed.length,failed});
    console.log('QA '+group+' '+failed.length+' failures '+JSON.stringify(failed.slice(0,2)));
  }
  const keys=[...meshes.keys()],soft=keys.filter(k=>k.startsWith('dog_muscular_'));
  const fibers=soft.filter(k=>meshes.get(k).userData.fiber);
  const candidate=soft.filter(k=>k.includes('_candidate_'));
  check(soft.length===157&&keys.length===272&&candidate.length===42,'inventory');
  check(soft.every(k=>description(k)&&expectedKeys().includes(k)),'study coverage');
  check(fibers.length>0,'fiber data unavailable');
  for(const k of soft){
    const g=meshes.get(k).geometry;
    const original=layers.get('muscular').groups.get(k)[0];
    const source=original.userData.baseGeometry||original.geometry;
    check(g!==source&&g.attributes.position.array.every((x,i)=>x===source.attributes.position.array[i]),k);
    check(targetsFor(k).every(([,target])=>meshes.has(target)),'Missing target '+k);
  }
  function uniqueNodes(key,g){
    const pos=g.attributes.position,seen=new Set();
    for(let i=0;i<pos.count;i++)seen.add([pos.getX(i),pos.getY(i),pos.getZ(i)].join(','));
    check(seen.size===pos.count,'duplicate node '+key);
    const f=g.index.array;
    for(let i=0;i<f.length;i+=3){
      const a=f[i],b=f[i+1],c=f[i+2];
      if(a===b||b===c||a===c||Math.max(a,b,c)>=pos.count)throw Error('invalid triangle '+key);
    }
  }
  for(const key of soft){
    const paw=paws.get(key);
    uniqueNodes(key,paw?.combined||meshes.get(key).geometry);
    if(paw)uniqueNodes(key,paw.unmounted);
  }
  // Check each seated end separately. Only faces sharing the two
  // terminal rings may contact bone on the new elbow muscles.
  for(const side of ['L','R']){
    const bones=new Map(['humerus','radius','ulna'].map(name=>
      [name,auditGeometry(meshes.get('dog_skeletal_'+name+'_'+side),MeshBVH)]));
    for(const [id,target] of Object.entries({anconeus:'ulna','triceps-brachii_accessory':'ulna',
      supinator:'radius','pronator-teres':'radius'})){
      const key='dog_muscular_'+id+'_candidate_'+side;
      const g=meshes.get(key).geometry.clone(),pos=g.attributes.position;
      check(pos.count===127*36,'elbow sections '+key);
      for(const [bone,start] of [['humerus',0],[target,pos.count-36]]){
        const surface=bones.get(bone).boundsTree;
        for(let i=start;i<start+36;i++){
          const point=V3().fromBufferAttribute(pos,i).multiplyScalar(1000);
          check(surface.closestPointToPoint(point).distance<.001,'unseated '+bone+' '+key);
        }
      }
      const strip=6*36;
      g.setIndex(Array.from(g.index.array.slice(strip,125*strip)));
      const body=auditGeometry(new THREE.Mesh(g),MeshBVH);
      for(const [name,bone] of bones)check(!contact(body,bone),'bone crossing '+key+' '+name);
      body.dispose();g.dispose();
    }
    for(const bone of bones.values())bone.dispose();
  }
  // Cross-check the indexed endpoint distances against a direct triangle search.
  const rims=[],targets=new Map();
  for(const side of ['L','R'])for(const region in attachmentNames){
    const paths=attachmentPlan(meshes,region,side);
    for(const r of paths){
      const p=r.geometry.attributes.position;
      for(const [key,first] of [[r.from,0],[r.to,p.count-r.ring]]){
        if(!key)continue;
        const m=(first===0?r.stump:r.toe)||meshes.get(key)||new THREE.Mesh(paths.find(t=>t.key===key).geometry,pawMaterial);
        if(!targets.has(m))targets.set(m,{surface:worldSurface(m),g:auditGeometry(m,MeshBVH)});
        rims.push({p,first,n:r.ring,...targets.get(m)});
      }
      if(!r.existing)r.geometry.dispose();
    }
  }
  check(rims.length===258,'terminal rings');
  // Check arrangement in the actual fitted mesh, not just the path names.
  for(const side of ['L','R']){
    const paths=attachmentPlan(meshes,'paw',side);
    const ringAt=(name,height)=>{
      const r=paths.find(row=>row.name===name),pos=r.geometry.attributes.position;
      let closest;
      for(let i=0;i<pos.count;i+=r.ring){
        const center=V3();
        for(let j=0;j<r.ring;j++)center.add(V3().fromBufferAttribute(pos,i+j));
        center.multiplyScalar(1000/r.ring);
        if(!closest||Math.abs(center.y-height)<Math.abs(closest.y-height))closest=center;
      }
      check(Math.abs(closest.y-height)<2,'missing section '+name);
      return closest;
    };
    // The four slips stay lateral to ECR in the wrist and fan out over the paw.
    const bundle=y=>['II','III','IV','V'].map(d=>Math.abs(ringAt('common-digital-extensor-'+d,y).x));
    const wrist=bundle(88),paw=bundle(42);
    for(const row of [wrist,paw])check(row.every((x,i)=>!i||x>row[i-1]),'digital slip order '+side);
    check(wrist[0]>Math.abs(ringAt('radial-extensor-MC-III',88).x)&&
      wrist[3]-wrist[0]<.4*(paw[3]-paw[0]),'premature extensor spread '+side);
    // Bracket the actual oblique crossing instead of prescribing a single
    // height. The abductor must pass superficial to both radial tendons.
    for(const digit of ['II','III']){
      const separation=y=>{
        const a=ringAt('abductor-MC-I',y),b=ringAt('radial-extensor-MC-'+digit,y);
        return {lateral:Math.abs(a.x)-Math.abs(b.x),superficial:b.z-a.z};
      };
      let prev=separation(110),crossings=0;
      for(let y=109;y>=90;y--){
        const next=separation(y);
        if(prev.lateral>0&&next.lateral<=0){
          check(Math.min(prev.superficial,next.superficial)>0,'abductor depth '+side+digit);
          crossings++;
        }
        prev=next;
      }
      check(crossings===1,'abductor crossing '+side+digit);
    }
    for(const path of paths)path.geometry.dispose();
    const bones=[...meshes].filter(([key])=>key.startsWith('dog_skeletal_')&&key.endsWith('_'+side))
      .map(([key,m])=>[key,auditGeometry(m,MeshBVH)]);
    const biceps=auditGeometry(meshes.get('dog_muscular_biceps-brachii_'+side),MeshBVH);
    const previous=[['biceps brachii',biceps]];
    for(const [key,paw] of paws){
      if(paw.region!=='paw'||!key.endsWith('_'+side))continue;
      const belly=auditGeometry(paw.origins[0].stump,MeshBVH);
      if(meshes.get(key).userData.forearmFit){
        for(const [name,part] of [...bones,...previous])
          check(!contact(belly,part),'belly crossing '+key+' '+name);
      }
      previous.push([key,belly]);
    }
    for(const [,part] of [...bones,...previous])part.dispose();
  }
  // A correct count or zero group distance alone cannot detect a wrong toe.
  // Compare each fitted component's bounding center with the measured atlas.
  const centers={II:[60.8,18.5,228],III:[65.7,4.1,230],IV:[74.5,8,229],V:[79.5,8,207]};
  const distal={II:[74.9,17.1,271.9],III:[79.6,6.7,261.6],IV:[86.8,5.1,265.6],V:[90.5,18.3,277.2]};
  const middle={II:[73.3,19,276.7],III:[79.4,9.1,268.6],IV:[87.2,7.4,272.7],V:distal.V};
  for(const [key,paw] of paws){
    const {trace,rgb}=paw.band;
    check(trace.length>=16&&trace.length%2===0&&trace.every(v=>Number.isFinite(v.length())),'missing contour '+key);
    check(rgb.length===paw.proximal.attributes.position.count*3&&rgb.every(Number.isFinite),'band colors '+key);
    const shades=rgb.filter((_,i)=>i%3===1);
    check(Math.min(...shades)<.05&&Math.max(...shades)>.52&&shades.some(v=>v>.15&&v<.45),'no graded transition '+key);
    if(paw.heel){
      const g=paw.heel.geometry,tri=new THREE.Triangle(),source=meshes.get(paw.heel.part).userData.source;
      check(g.attributes.position.count===source.attributes.position.count,'heel topology');
      for(let i=0;i<g.index.count;i+=3){
        tri.setFromAttributeAndIndices(g.attributes.position,g.index.getX(i),g.index.getX(i+1),g.index.getX(i+2));
        check(tri.getArea()>0,'collapsed heel face '+key);
      }
      check(g.attributes.position.array.every((x,i)=>i<12*24*3||x===source.attributes.position.array[i]),'heel moved');
    }
    const surface=auditGeometry(paw.origins[0].stump,MeshBVH);
    for(const v of trace){
      check(surface.boundsTree.closestPointToPoint(v.clone().multiplyScalar(1000)).distance<.001,'floating trace '+key);
    }
    surface.dispose();
    for(const r of paw.branches){
      if(!r.toe)continue;
      const fore=paw.region==='paw',toe=r.name.split('-').pop();
      if(fore&&toe==='I'){
        const c=worldSurface(r.toe).box.getCenter(V3()).multiplyScalar(1000);
        check(Math.abs(Math.abs(c.x)-62.5)<1&&Math.abs(c.y-64.8)<1&&Math.abs(c.z+178)<1,'wrong MC I '+r.key);
        continue;
      }
      const targets=fore?centers:r.name.startsWith('superficial')?middle:distal;
      const [x,y,z]=targets[toe];
      const c=worldSurface(r.toe).box.getCenter(V3()).multiplyScalar(1000);
      check(c.distanceTo(new THREE.Vector3(key.endsWith('_L')?-x:x,y,fore?-z:z))<1.5,'wrong phalanx '+r.key);
      check(paw.proximal.attributes.position.count<meshes.get(key).geometry.attributes.position.count,'stale distal strand');
    }
  }
  await change('Review');
  for(const side of ['L','R']){
    const key='dog_muscular_extensor-digitorum-communis_'+side,m=meshes.get(key);
    pick.value=key;pick.onchange();
    check(m.geometry===paws.get(key).proximal&&links.children.length===15,'forepaw display');
    $('showLinks').click();
    check(m.geometry===m.userData.source&&links.children.every(x=>!x.visible),'restore original paw');
    $('showLinks').click();
    await change('Dissect');
    check(m.geometry===paws.get(key).combined&&!links.children.length,'dissection paw');
    const hind='dog_muscular_extensor-digitorum-longus_'+side,tail=meshes.get(plantarPart+side);
    check(tail.visible&&tail.geometry===paws.get(pelvicSdf+side).tail,'plantar continuation');
    pick.value=tail.name;pick.onchange();$('labHide').click();
    check(!tail.visible,'hide continuation');$('labUndo').click();check(tail.visible,'restore continuation');
    await change('Review',hind);
    check(links.children.length===17&&meshes.get(hind).geometry===paws.get(hind).proximal,'hind display');
    $('showLinks').click();
    check(tail.geometry===tail.userData.source&&meshes.get(hind).geometry===meshes.get(hind).userData.source,'restore hind');
    await change('Review','dog_muscular_brachialis_'+side);
  }
  for(const side of ['L','R'])for(const region of ['rootsFore','rootsHind']){
    attachments.value=region+'_'+side;attachments.onchange();
    check(routes.length===(region==='rootsFore'?9:11),'origin count');
    for(const r of routes){
      slip.value=r.key;selectSlip();
      const m=meshes.get(r.from);
      check(m.geometry===paws.get(r.from).unmounted&&meshes.get(r.to).visible,'origin context '+r.key);
      $('focusBand').click();
      check(contour.visible&&paws.get(r.from).band.bounds.containsPoint(orbit.target),'junction focus');
      $('showBoundary').click();check(!contour.visible,'hide trace');$('showBoundary').click();
      $('focusFoot').click();check(orbit.target.distanceTo(r.end)<1e-7,'origin focus');
      $('showLinks').click();check(!contour.visible&&m.geometry===m.userData.source,'raw surface '+r.key);
      $('showLinks').click();
    }
  }
  await change('Review','dog_muscular_brachialis_L');
  check(!contour.visible&&!links.children.length,'clear origin view');
  trials('Review',()=>{
    const size=1+random()*80,sep=(random()-.5)*size;
    const a=new THREE.Mesh(new THREE.BoxGeometry(size,size,size));
    const b=new THREE.Mesh(new THREE.BoxGeometry(size,size,size));
    const rot=new THREE.Euler(random(),random(),random());
    a.rotation.copy(rot);b.rotation.copy(rot);
    a.position.set(random()*500,random()*500,random()*500);
    b.position.copy(a.position).add(new THREE.Vector3(size+sep,size*.1,size*.2).applyEuler(rot));
    a.updateMatrixWorld();b.updateMatrixWorld();
    const ga=auditGeometry(a,MeshBVH),gb=auditGeometry(b,MeshBVH);
    check(contact(ga,gb)===(sep<0)&&contact(gb,ga)===(sep<0),'rotated contact');
    check(Math.abs(gap(ga,gb)/1000-Math.max(0,sep))<.0002,'distance');
    const {p,first,n,surface,g}=sample(rims);
    const v=V3().fromBufferAttribute(p,first+Math.floor(n*random()));
    const distance=()=>g.boundsTree.closestPointToPoint(v.clone().multiplyScalar(1000)).distance;
    check(distance()<.05,'detached rim');
    v.addScaledVector(new THREE.Vector3(random()-.5,random()-.5,random()-.5).normalize(),.001+.02*random());
    const expected=1000*v.distanceTo(closestSurface(surface,v));
    check(Math.abs(distance()-expected)<.001,'displaced sample distance');
    ga.dispose();gb.dispose();a.geometry.dispose();b.geometry.dispose();a.material.dispose();b.material.dispose();
  });
  for(const {g} of targets.values())g.dispose();
  await change('Fibers');
  trials('Fibers',()=>{
    const key=sample(fibers),m=meshes.get(key),g=m.geometry;
    const f=m.userData.fiber,i=Math.floor(f.count*random());
    pick.value=key;set('fiberShow',true);
    check(m.visible&&m.material.vertexColors&&atlas.children.filter(x=>x.visible).length===1,'isolation');
    const t=Math.max(0,Math.min(1,(f.getW(i)-.05)/.9));
    const expected=new THREE.Color(0xb53532).lerp(new THREE.Color(0xdfcca2),t*t*(3-2*t));
    const delta=V3().fromBufferAttribute(g.attributes.color,i).distanceTo(V3().fromArray(expected.toArray()));
    check(delta<1e-5,'belly/tendon blend');
    const p=lines.geometry.attributes.position;
    check(p.count>0&&p.array.every(Number.isFinite),'fiber positions');
    const a=V3().fromBufferAttribute(p,0),b=V3().fromBufferAttribute(p,1);
    const dir=V3().fromBufferAttribute(f,0).transformDirection(m.matrixWorld);
    check(b.sub(a).normalize().dot(dir)>.999,'fiber direction');
    set('fiberShow',false);check(!lines,'clear fibers');
  });
  await change('Move');
  check(rig?.joints.size===12&&rig.skins.length===262,'movement model');
  const skins=names.map(name=>rig.skins.find(s=>s.name===name));
  let maxError=0;
  trials('Move',i=>{
    const {angles,index,xyz}=cases[i];
    rig.pose(angles);
    for(const [j,s] of skins.entries()){
      const error=V3().fromBufferAttribute(s.mesh.geometry.attributes.position,index[j]).distanceTo(V3().fromArray(xyz[j]));
      maxError=Math.max(maxError,error);
      check(error<1e-5,s.name+' '+error+' m');
    }
  });
  for(const joint of rig.joints.values()){
    $('joint').value=joint.name;resetJoint();
    check(rig.skins.filter(s=>s.mesh.material.opacity===1).length===2,'pair '+joint.name);
    for(const gait of ['Joint cycle','Walk','Trot','Run'])for(let i=0;i<32;i++){
      for(const [name,angle] of Object.entries(cycle(gait,i*Math.PI/16,joint))){
        const j=rig.joints.get(name);
        check(j&&angle>=j.min&&angle<=j.max,'cycle limit '+name);
      }
    }
  }
  await change('Dissect');
  trials('Dissect',()=>{
    $('labRestore').click();
    const key=sample(keys),depth=sample([1,2,3,4]),alpha=Math.floor(random()*101);
    pick.value=key;pick.onchange();$('labHide').click();
    check(!meshes.get(key).visible,'remove');
    $('labUndo').click();check(meshes.get(key).visible,'undo');
    set('labPeel',depth);set('labAlpha',alpha);
    const axis=sample(['x','y','z']),percent=Math.floor(random()*101),flip=random()<.5;
    set('labPlane',axis);set('labSlice',percent);set('labReverse',flip);
    const pos=bounds.min[axis]+bounds.getSize(V3())[axis]*percent/100;
    for(const [k,m] of meshes){
      const bone=k.startsWith('dog_skeletal_');
      check(m.visible===(bone||description(k).depth>=depth),'layer '+k);
      if(!m.visible)continue;
      check(m.material.opacity===(bone?1:alpha/100),'opacity');
      const plane=m.material.clippingPlanes[0],v=V3();v[axis]=pos+.01;
      check(Math.abs(plane.distanceToPoint(v)-(flip?-.01:.01))<1e-7,'cut '+k);
    }
  });
  await change('Study');
  for(const side of ['L','R']){
    for(const [name,origin,site] of [
      ['latissimus-dorsi','last two or three ribs','teres major tuberosity'],
      ['teres-major_candidate','caudal border of the scapula','teres major tuberosity'],
      ['teres-minor_candidate','Infraglenoid tubercle','Teres minor tuberosity'],
      ['iliopsoas','L2 and L3','lesser trochanter']
    ]){
      pick.value='dog_muscular_'+name+'_'+side;pick.onchange();
      const fields=description(pick.value).fields;
      check(fields.Origin.includes(origin)&&fields.Insertion.includes(site),'landmarks '+pick.value);
      check(!$('siteReading').hidden&&$('siteOrigin').protocol==='https:'&&$('siteEnd').protocol==='https:','sources '+pick.value);
      check($('siteBook').textContent.includes(name==='iliopsoas'?'2-51':'2-16'),'dissection figure '+name);
    }
    const lumbar=targetsFor(pick.value).filter(([role])=>role==='Context').map(([,bone])=>bone);
    check(lumbar.join(',')==='dog_skeletal_vertebrae-lumbar_l2,dog_skeletal_vertebrae-lumbar_l3','lumbar context');
  }
  trials('Study',()=>{
    const key=sample(soft),card=description(key);
    pick.value=key;pick.onchange();
    const values=[...$('fields').querySelectorAll('dd')].map(e=>e.textContent);
    check(Object.values(card.fields).every(x=>values.includes(x)),'study notes');
    check($('chapter').href===chapters[card.chapter]&&$('chapter').protocol==='https:','source');
    quiz(card,random);
    const opts=[...$('answer').options].map(o=>o.value).slice(1);
    const right=card.fields[$('exam').querySelector('label').textContent.split('? ')[1]];
    check(opts.length>=2&&new Set(opts).size===opts.length&&opts.includes(right),'options');
    const correct=random()<.5;
    $('answer').value=correct?right:sample(opts.filter(x=>x!==right));
    $('grade').click();
    check(($('mark').textContent==='Correct.')===correct&&!$('reading').hidden,'grading');
    pick.onchange();check($('exam').hidden,'reset');
  });
  await change('Extrinsic');
  check(extraParts.length===68&&girdle.visible&&!atlas.visible&&!rig.group.visible,'extrinsic isolation');
  const foreCounts={trapezius:2,rhomboid:3,brachio:3,omo:1,latissimus:1,superficial:2,deep:2,serratus:13};
  const hindCounts={iliopsoas:3,minor:1,quadratus:1,gluteal:1,piriformis:1};
  // Test the outer shell and a single copy of each internal contact
  // together. The second, reversed copy intentionally coincides with it.
  function checkFolds(r){
    const g=r.connective.clone(),index=Array.from(r.geometry.index.array);
    for(const b of r.bands)index.push(...g.index.array.slice(b.contactStart,b.contactStart+b.contactCount));
    g.setIndex(index);
    const m=auditGeometry({geometry:g,matrixWorld:identity},MeshBVH);
    const ids=m.index.array;
    const fold=m.boundsTree.bvhcast(m.boundsTree,identity,{intersectsTriangles:(a,b,i,j)=>{
      if(i>=j)return false;
      for(let x=3*i;x<3*i+3;x++)for(let y=3*j;y<3*j+3;y++)if(ids[x]===ids[y])return false;
      return a.intersectsTriangle(b);
    }});
    g.dispose();m.dispose();
    check(!fold,'self-intersection '+r.key);
  }
  for(const r of extraParts){
    if(r.belly)checkFolds(r);
    const g=r.geometry,markings=r.bands;
    if(r.name==='Latissimus dorsi'){
      const rim=Array.from({length:32},(_,i)=>Math.abs(g.attributes.position.getX(i)));
      check(rim.every(x=>x>0&&x<.003),'dorsal midline clearance '+r.key);
      check(markings[0].offsets[0]>markings[0].offsets[16],'caudal sheet extent '+r.key);
    }
    check(g.attributes.color.array.every(Number.isFinite),'color '+r.key);
    check(markings.length===(r.name==='Common iliopsoas tendon'?0:2),'transitions '+r.key);
    check(r.trace.geometry.attributes.position.count===markings.length*64,'trace '+r.key);
    if(r.belly)for(const layer of [r.belly,r.connective]){
      const edges=new Map();
      for(let i=0;i<layer.index.count;i+=3)for(let j=0;j<3;j++){
        const a=layer.index.getX(i+j),b=layer.index.getX(i+(j+1)%3);
        const edge=Math.min(a,b)*layer.attributes.position.count+Math.max(a,b);
        edges.set(edge,(edges.get(edge)||0)+1);
      }
      check([...edges.values()].every(n=>n===2),'open tissue '+r.key);
    }
  }
  // Verify the report on damaged copies, with no changes to the visible anatomy.
  const broken=extraParts.filter(r=>r.side==='R'&&r.group==='iliopsoas')
    .map(r=>({...r,geometry:r.geometry.clone(),trace:null,
      belly:r.belly?.clone(),connective:r.connective?.clone()}));
  const boneIndex=new Map(broken.flatMap(r=>[r.from,r.to]).filter(Boolean)
    .map(k=>[k,auditGeometry(meshes.get(k),MeshBVH)]));
  const muscleEnd=broken.find(r=>r.name==='Psoas major').geometry.attributes.position;
  muscleEnd.setXYZ(muscleEnd.count-3,0,0,0);
  const tendon=broken.find(r=>r.to).geometry.attributes.position;
  tendon.setXYZ(tendon.count-3,0,0,0);
  const split=broken.find(r=>r.name==='Iliacus');
  split.belly.attributes.position.setXYZ(split.belly.index.getX(split.bands[1].bodyStart),0,0,0);
  const fault=auditGirdles(broken,boneIndex,MeshBVH);
  for(const g of boneIndex.values())g.dispose();
  check(fault['Psoas major_R'].joinMm>100&&fault['Psoas major_R'].flags.length,'missed broken join');
  check(fault['Common iliopsoas tendon_R'].endMm>100&&fault['Common iliopsoas tendon_R'].flags.length,'missed rim');
  check(fault.Iliacus_R.interfaces[1].maxGapMm>100&&fault.Iliacus_R.flags.length,'missed detached sheet');
  // Compare both ends with the close-ups selected for the review viewer.
  const skeletonVisible=()=>girdle.children.some(m=>m.material===context&&m.visible);
  const bonePicker=$('extraBones');
  check(bonePicker.value==='auto','default skeleton');
  for(const r of extraParts.filter(r=>r.belly)){
    region.value=Object.hasOwn(foreCounts,r.group)?'fore':'hind';
    laterality.value=r.side;chooseRegion();muscle.value=r.group;chooseGroup();
    component.value=r.name;drawGirdle();
    for(const end of [0,1]){
      const tight=r.group==='serratus'||r.group==='quadratus'||
        (r.group==='rhomboid'&&(end===1||r.name!=='Rhomboideus cervicis'));
      showInterface(end);camera.updateMatrixWorld();
      check(skeletonVisible()!==tight,'automatic bones '+r.key);
      const projected=r.bands[end].trace.map(p=>p.clone().project(camera));
      check(projected.every(p=>Math.max(Math.abs(p.x),Math.abs(p.y),Math.abs(p.z))<1),'trace clipped '+r.key);
      if(tight){
        const size=new THREE.Box3().setFromPoints(projected).getSize(V3());
        check(Math.max(size.x,size.y)>.15,'small junction too far away '+r.key);
        bonePicker.value='ends';drawGirdle(false);
        check(skeletonVisible(),'manual bones '+r.key);
        bonePicker.value='auto';drawGirdle(false);
        check(!skeletonVisible(),'return to automatic bones '+r.key);
      }
      frameGirdle();
      check(skeletonVisible(),'restore bones '+r.key);
    }
  }
  for(const side of ['L','R']){
    laterality.value=side;example('fore');
    for(const button of ['shoulderCourse','shoulderEnds']){
      $(button).click();camera.updateMatrixWorld();
      const angle=camera.matrixWorld.clone(),lat=visibleParts()[0];
      for(const layer of ['both','teres','minor','latissimus']){
        shoulderLayer.value=layer;shoulderLayer.onchange();
        camera.updateMatrixWorld();teres.updateMatrixWorld();
        check(angle.equals(camera.matrixWorld),'camera moved on layer change');
        check(teres.visible===(layer!=='latissimus'),'overlay visibility');
        check(lat.mesh.visible===['both','latissimus'].includes(layer),'latissimus visibility');
        if(teres.visible){
          const key='dog_muscular_teres-'+(layer==='minor'?'minor':'major')+'_candidate_'+side;
          const source=meshes.get(key);
          check(teres.geometry===source.geometry&&teres.matrixWorld.equals(source.matrixWorld),'shoulder registration '+key);
        }
      }
    }
    $('shoulderCourse').click();example('hind');
    check(!teres.visible&&$('shoulderCompare').hidden,'overlay leaked into hindlimb');
  }
  trials('Extrinsic',()=>{
    const front=random()<.5,counts=front?foreCounts:hindCounts;
    const id=sample(Object.keys(counts)),side=sample(['L','R']),aspect=.45+random()*1.95;
    const boneMode=sample(['all','ends','off']),trace=random()<.5,which=sample([0,1]);
    const part=Math.floor(random()*(counts[id]+1));
    const layer=sample(['intact','inside','tendon','belly']);
    tissue.value=layer;
    region.value=front?'fore':'hind';laterality.value=side;chooseRegion();
    camera.aspect=aspect;camera.updateProjectionMatrix();
    muscle.value=id;chooseGroup();
    check(component.options.length===counts[id]+1,'picker '+id);
    component.selectedIndex=part;
    $('extraBones').value=boneMode;$('extraTrace').checked=trace;
    drawGirdle();camera.updateMatrixWorld();
    const active=extraParts.filter(r=>r.mesh.visible),v=V3();
    const includeTendon=id==='iliopsoas'&&[1,2].includes(part)&&layer!=='belly';
    check(active.length===(part?1+Number(includeTendon):counts[id]),'part selection '+id);
    const endpoints=new THREE.Box3(),boneKeys=new Set();
    for(const r of active){
      check(r.group===id&&r.side===side&&r.trace.visible===(trace&&!!r.belly),'side or trace '+r.key);
      if(part)check(r.name===component.value||(includeTendon&&!r.belly),'part mismatch');
      if(r.belly){
        check(r.outer.visible===(layer==='intact')&&!r.cover,'outer surface '+r.key);
        check(r.body.visible===(layer==='belly'||layer==='inside'),'belly '+r.key);
        check(r.tip.visible===(layer==='tendon'||layer==='inside'),'tendon '+r.key);
      }
      for(const k of [r.from,r.to])if(k)boneKeys.add(k);
      if(r.name==='Latissimus dorsi'){
        for(let i=7;i<=13;i++)boneKeys.add('dog_skeletal_vertebrae-thoracic_t'+i);
        boneKeys.add('dog_skeletal_vertebra-l1');
        for(let i=2;i<=4;i++)boneKeys.add('dog_skeletal_vertebrae-lumbar_l'+i);
      }
      if(r.name==='Psoas major')boneKeys.add('dog_skeletal_vertebrae-lumbar_l3');
      endpoints.expandByPoint(girdleEnd(r,which));
      const p=r.geometry.attributes.position;
      for(let i=0;i<p.count;i++){
        v.fromBufferAttribute(p,i).project(camera);
        check(Math.abs(v.x)<1&&Math.abs(v.y)<1&&Math.abs(v.z)<1,'outside camera '+r.key);
      }
    }
    for(const m of girdle.children)if(m.material===context){
      if(boneMode!=='all')check(m.visible===(boneMode==='ends'&&boneKeys.has(m.name)),'bone visibility');
      if(m.visible&&/_[LR]$/.test(m.name))check(m.name.endsWith(side),'opposite skeleton');
    }
    const muscles=active.filter(r=>r.belly);
    if(muscles.length){
      showInterface(which);camera.updateMatrixWorld();
      for(const r of muscles)for(const x of r.bands[which].trace){
        v.copy(x).project(camera);
        check(Math.abs(v.x)<1&&Math.abs(v.y)<1&&Math.abs(v.z)<1,'junction framing '+r.key);
      }
    }
    frameGirdle(which);
    check(orbit.target.distanceTo(endpoints.getCenter(v))<1e-7&&camera.position.distanceTo(orbit.target)>.02,'end zoom');
  });
  resizePlot();
  await change('Review');
  check(!girdle.visible&&atlas.visible,'restore atlas');
  return {seed,results,maxError,fiberFields:fibers.length,
          movementSurfaces:[...dog.muscles.keys(),...dog.bones.keys()]};
};

window.testWrongToe=async()=>{
  const {MeshBVH}=await import('./vet_osteology_model/three-mesh-bvh-0.8.3.js');
  const geom=new Map();
  for(const [k,m] of meshes){
    if(k.startsWith('dog_skeletal_')||/brachii|brachialis|quadriceps|common-calcaneal-tendon/.test(k))geom.set(k,auditGeometry(m,MeshBVH));
  }
  // Substitute digit IV's path for V. The grouped mesh still reports
  // contact, but each assigned component must reject the substitution.
  const cases=['extensor-digitorum-communis_L','extensor-digitorum-longus_L',
               'flexor-digitorum-profundus-pelvic_lateral_R','flexor-digitorum-superficialis-pelvic_L'].map(id=>{
    const branches=paws.get('dog_muscular_'+id).branches;
    const four=branches.find(r=>r.name.endsWith('-IV')),five=branches.find(r=>r.name.endsWith('-V'));
    return {four,five,original:five.geometry};
  });
  try{
    for(const {four,five} of cases)five.geometry=four.geometry;
    const result=auditAttachments(meshes,geom,MeshBVH);
    if(result.errors.length)throw Error(result.errors.join(' '));
    return cases.map(({five})=>{
      const row=result.rows[five.key],p=five.geometry.attributes.position;
      const old=geom.get(five.to).boundsTree;
      const groupGap=Math.max(...Array.from({length:five.ring},(_,i)=>
        old.closestPointToPoint(V3().fromBufferAttribute(p,p.count-1-i).multiplyScalar(1000)).distance));
      if(groupGap>.05||!(row.endMm>5)||!row.flags.includes('Contact with a different phalanx'))
        throw Error('Missed misassigned digit '+five.key);
      return {path:five.key,groupGap,assignedDigitGap:row.endMm,flags:row.flags};
    });
  }finally{for(const {five,original} of cases)five.geometry=original;}
};
