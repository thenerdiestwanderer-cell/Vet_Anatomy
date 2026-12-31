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
  check(soft.length===141&&keys.length===256&&candidate.length===26,'inventory');
  check(soft.every(k=>description(k)&&expectedKeys().includes(k)),'study coverage');
  check(fibers.length>0,'fiber data unavailable');
  for(const k of soft){
    const g=meshes.get(k).geometry;
    const original=layers.get('muscular').groups.get(k)[0];
    const source=original.userData.baseGeometry||original.geometry;
    check(g!==source&&g.attributes.position.array.every((x,i)=>x===source.attributes.position.array[i]),k);
    check(targetsFor(k).every(([,target])=>meshes.has(target)),'Missing target '+k);
  }
  // Cross-check the indexed endpoint distances against a direct triangle search.
  const rims=[],targets=new Map();
  for(const side of ['L','R'])for(const region in attachmentNames){
    for(const r of attachmentPlan(meshes,region,side)){
      const p=r.geometry.attributes.position;
      for(const [key,first] of [[r.from,0],[r.to,p.count-r.ring]]){
        if(!key)continue;
        const m=(first===0?r.stump:r.toe)||meshes.get(key);
        if(!targets.has(m))targets.set(m,{surface:worldSurface(m),g:auditGeometry(m,MeshBVH)});
        rims.push({p,first,n:r.ring,...targets.get(m)});
      }
      if(!r.existing)r.geometry.dispose();
    }
  }
  check(rims.length===78,'terminal rings');
  // A correct count or zero group distance alone cannot detect a wrong toe.
  // Compare each fitted component's bounding center with the measured atlas.
  const centers={II:[60.8,18.5,228],III:[65.7,4.1,230],IV:[74.5,8,229],V:[79.5,8,207]};
  for(const [key,paw] of paws){
    for(const r of paw.branches){
      if(!r.toe)continue;
      const toe=r.name.split('-').pop(),[x,y,z]=centers[toe];
      const c=worldSurface(r.toe).box.getCenter(V3()).multiplyScalar(1000);
      check(c.distanceTo(new THREE.Vector3(key.endsWith('_L')?-x:x,y,-z))<1.5,'wrong phalanx '+r.key);
      check(r.stump.geometry.attributes.position.count<meshes.get(key).geometry.attributes.position.count,'stale distal strand');
    }
  }
  await change('Review');
  for(const side of ['L','R']){
    const key='dog_muscular_extensor-digitorum-communis_'+side,m=meshes.get(key);
    pick.value=key;pick.onchange();
    check(m.geometry===paws.get(key).proximal&&links.children.length===7,'forepaw display');
    $('showLinks').click();
    check(m.geometry===m.userData.source&&links.children.every(x=>!x.visible),'restore original paw');
    $('showLinks').click();
    await change('Dissect');
    check(m.geometry===paws.get(key).combined&&!links.children.length,'dissection paw');
    await change('Review','dog_muscular_brachialis_'+side);
  }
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
  return {seed,results,maxError,fiberFields:fibers.length,
          movementSurfaces:[...dog.muscles.keys(),...dog.bones.keys()]};
};

window.testWrongToe=async()=>{
  const {MeshBVH}=await import('./vet_osteology_model/three-mesh-bvh-0.8.3.js');
  const geom=new Map();
  for(const [k,m] of meshes){
    if(k.startsWith('dog_skeletal_')||/brachii|brachialis|quadriceps|common-calcaneal-tendon/.test(k))geom.set(k,auditGeometry(m,MeshBVH));
  }
  const branches=paws.get('dog_muscular_extensor-digitorum-communis_L').branches;
  const four=branches.find(r=>r.name.endsWith('-IV'));
  const five=branches.find(r=>r.name.endsWith('-V'));
  const orig=five.geometry;
  try{
    // Reproduce a false positive in the group distance test. Use digit IV's
    // complete path as digit V while the assigned target is still V.
    five.geometry=four.geometry;
    const result=auditAttachments(meshes,geom,MeshBVH);
    if(result.errors.length)throw Error(result.errors.join(' '));
    const row=result.rows[five.key],p=five.geometry.attributes.position;
    const old=geom.get(five.to).boundsTree;
    const groupGap=Math.max(...Array.from({length:16},(_,i)=>old.closestPointToPoint(V3().fromBufferAttribute(p,p.count-1-i).multiplyScalar(1000)).distance));
    if(groupGap>.05||!(row.endMm>10)||!row.flags.includes('Contact with a different phalanx'))
      throw Error('Missed misassigned digit');
    return {groupGap,assignedDigitGap:row.endMm,flags:row.flags};
  }finally{five.geometry=orig;}
};
