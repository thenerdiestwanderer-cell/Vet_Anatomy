// Run through tests/browser.py against a loaded Muscles tab.
window.runChecks=async()=>{
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  const atlas=[...layers.get('muscular').groups.values()].flat();
  const original=atlas.filter(m=>m.visible);
  $('rebuiltOnly').click();
  const added=[...rebuilt.values()].flat();
  const visible=()=>[...atlas,...added].filter(m=>m.visible);
  check(added.length===142&&visible().length===208,'Incomplete reconstruction');
  const {MeshBVH}=await import('./vet_osteology_model/three-mesh-bvh-0.8.3.js');
  const sources=new Map(),bones=new Map();
  for(const [id,layer] of layers)for(const [key,[m]] of layer.groups){
    sources.set(key,m);
    if(id==='skeletal')bones.set(key,auditGeometry(m,MeshBVH));
  }
  const fitted=new Map();
  for(const side of ['L','R'])for(const region of ['flexors','triceps','quadriceps']){
    for(const r of attachmentPlan(sources,region,side)){
      if(!r.from?.startsWith('dog_muscular_'))continue;
      if(!fitted.has(r.from)){
        const key='dog_muscular_'+stem(r.from)+'-belly_rebuilt_'+side;
        const m=rebuilt.get(key)[0],g=auditGeometry(m,MeshBVH);
        const p=g.attributes.position;
        uniquePositions(g,key);
        const original=auditGeometry(sources.get(r.from),MeshBVH);
        const changed=Array.from({length:p.count},(_,i)=>original.boundsTree.closestPointToPoint(V3().fromBufferAttribute(p,i)).distance);
        check(Math.max(...changed)>.01&&Math.max(...changed)<=(key.includes('triceps-brachii_long')?16:1.501),'Fit displacement '+key);
        for(const [bone,b] of bones)if(contact(g,b)){
          check(!bone.includes('ribs_')&&contact(original,b),'Unexpected crossing '+key+' '+bone);
        }
        if(key.includes('triceps-brachii_long'))check(contact(g,bones.get('dog_skeletal_scapula_'+side)),'Lost scapular contact');
        original.dispose();fitted.set(r.from,g);
      }
      const tree=fitted.get(r.from).boundsTree;
      for(let i=0;i<r.ring;i++){
        const v=V3().fromBufferAttribute(r.geometry.attributes.position,i).multiplyScalar(1000);
        check(tree.closestPointToPoint(v).distance<.05,'Detached '+r.key);
      }
    }
  }
  check(fitted.size===18,'Missing bilateral belly');
  function uniquePositions(g,key){
    const p=g.attributes.position,coords=new Set();
    for(let i=0;i<p.count;i++)coords.add(V3().fromBufferAttribute(p,i).toArray().join());
    check(coords.size===p.count,'Duplicate position '+key);
  }
  for(const side of ['L','R']){
    const fit=name=>rebuilt.get('dog_muscular_'+name+'_rebuilt_'+side)[0];
    const trunk=sources.get('dog_muscular_common-calcaneal-tendon_gastrocnemius-common-trunk_candidate_'+side);
    const shaft=trunk.geometry.clone(),faces=[];
    for(let i=0;i<shaft.index.count;i+=3){
      const face=shaft.index.array.slice(i,i+3);
      if(face.every(j=>j<shaft.attributes.position.count-24))faces.push(...face);
    }
    shaft.setIndex(faces);
    const trunkBody=auditGeometry({geometry:shaft,matrixWorld:trunk.matrixWorld},MeshBVH);
    check(!contact(trunkBody,bones.get('dog_skeletal_tarsus_'+side)),'Gastrocnemius tarsal crossing '+side);
    shaft.dispose();trunkBody.dispose();
    const heelSlip=sources.get("dog_muscular_common-calcaneal-tendon_biceps-femoris-tendon_candidate_"+side).geometry;
    uniquePositions(heelSlip,"Biceps heel "+side);
    const span=(g,i,j)=>V3().fromBufferAttribute(g.attributes.position,i).distanceTo(V3().fromBufferAttribute(g.attributes.position,j));
    check(span(heelSlip,6,18)>2*span(heelSlip,24*36+6,24*36+18),"Biceps heel taper "+side);
    const sheet=fit("biceps-femoris-patella-attachment").geometry;
    check(span(sheet,16*8+4,16*8+12)>.004,"Biceps stifle sheet "+side);
    const center=name=>new THREE.Box3().setFromObject(fit(name+'-belly'),true).getCenter(V3());
    check(center('sartorius_cranial').z<center('sartorius_caudal').z,'Sartorius order '+side);
    check(Math.abs(center('gracilis').x)<Math.abs(center('adductor').x),'Medial layer '+side);
    check(Math.abs(center('biceps-femoris').x)>Math.abs(center('semimembranosus').x),'Lateral layer '+side);
    for(const [name,{heel,ends}] of Object.entries(thighFits)){
      const m=fit(name+'-belly'),body=auditGeometry(m,MeshBVH);
      uniquePositions(m.geometry,name);
      const src=auditGeometry(sources.get('dog_muscular_'+name+'_'+side),MeshBVH);
      const changed=Array.from({length:body.attributes.position.count},(_,i)=>src.boundsTree.closestPointToPoint(V3().fromBufferAttribute(body.attributes.position,i)).distance);
      check(Math.max(...changed)>.001&&Math.max(...changed)<1.501,'Thigh fit '+name);
      for(const [key,b] of bones)check(!contact(body,b)||contact(src,b),'New bone crossing '+name+' '+key);
      if(heel){
        const point=cctRecords.get(side).anchors[heel].p.clone().multiplyScalar(1000);
        check(body.boundsTree.closestPointToPoint(point).distance<.05,'Heel connection '+name);
        if(heel==='bf')for(let i=0;i<24;i++){
          const rim=V3().fromBufferAttribute(heelSlip.attributes.position,i).multiplyScalar(1000);
          check(body.boundsTree.closestPointToPoint(rim).distance<.05,'Biceps heel rim '+side+' '+i);
        }
      }
      for(const [bone] of ends){
        const g=fit(name+'-'+bone+'-attachment').geometry,p=g.attributes.position;
        uniquePositions(g,name+' '+bone);
        for(const [first,target] of [[0,body],[p.count-16,bones.get('dog_skeletal_'+bone+'_'+side)]]){
          for(let i=first;i<first+16;i++){
            const gap=target.boundsTree.closestPointToPoint(V3().fromBufferAttribute(p,i).multiplyScalar(1000)).distance;
            check(gap<.05,'Thigh attachment gap '+name+' '+bone+' '+i);
          }
        }
        const full=auditGeometry({geometry:g,matrixWorld:identity},MeshBVH),ids=full.index.array;
        const fold=full.boundsTree.bvhcast(full.boundsTree,identity,{intersectsTriangles:(a,b,i,j)=>{
          if(i>=j)return false;
          for(let x=3*i;x<3*i+3;x++)for(let y=3*j;y<3*j+3;y++)if(ids[x]===ids[y])return false;
          return a.intersectsTriangle(b);
        }});
        check(!fold,'Folded thigh attachment '+name+' '+bone);
        full.dispose();
        const shaft=g.clone(),idx=[];
        for(let i=0;i<g.index.count;i+=3){
          const face=g.index.array.slice(i,i+3);
          if(face.every(j=>j>=16&&j<p.count-16))idx.push(...face);
        }
        shaft.setIndex(idx);
        const a=auditGeometry({geometry:shaft,matrixWorld:identity},MeshBVH);
        for(const [key,b] of bones)check(!contact(a,b),'Thigh shaft crossing '+name+' '+bone+' '+key);
        shaft.dispose();a.dispose();
      }
      src.dispose();body.dispose();
    }
  }
  // Check teaching relationships on each side without importing private study files.
  for(const side of ['L','R']){
    const belly=name=>fitted.get('dog_muscular_'+name+'_'+side);
    const quad=head=>belly('quadriceps-femoris_'+head);
    const center=g=>g.boundingBox.getCenter(V3());
    const lateral=g=>Math.abs(center(g).x);
    const rf=quad('rectus-femoris'),vi=quad('vastus-intermedius');
    check(lateral(quad('vastus-medialis'))<lateral(vi)&&lateral(vi)<lateral(quad('vastus-lateralis')),'Vasti order '+side);
    check(center(rf).z<center(vi).z,'Rectus femoris cranial to intermedius '+side);
    check(lateral(belly('triceps-brachii_medial'))<lateral(belly('triceps-brachii_lateral')),'Triceps order '+side);
  }
  for(const name of ['biceps-brachii','brachialis','triceps-brachii_long','triceps-brachii_lateral','triceps-brachii_medial','triceps-brachii_accessory']){
    const {Innervation,Action,Insertion}=guide.get(name).fields;
    const extensor=name.startsWith('triceps');
    check(Innervation===(extensor?'Radial':'Musculocutaneous'),'Arm supply '+name);
    check(Action.includes(extensor?'Extend elbow':'Flex elbow'),'Arm action '+name);
    check(extensor?/olecranon/i.test(Insertion):/radial/i.test(Insertion)&&/ulnar/i.test(Insertion),'Elbow targets '+name);
  }
  check(guide.get('biceps-brachii').fields.Action.includes('extend shoulder'),'Biceps shoulder action');
  check(guide.get('triceps-brachii_long').fields.Action.includes('flex shoulder'),'Long triceps shoulder action');
  for(const m of atlas.filter(m=>m.visible)){
    const d=m.userData;
    check(d.experimentalShoulder||d.experimentalCct||d.elbowFit||
      m.geometry===paws.get(m.name)?.combined,'Atlas overlay '+m.name);
  }
  const keys=[...targetGroups().keys()],aspect=camera.aspect,view=direction.clone(),rows=[];
  for(const key of keys){
    check(selectMuscle(key),'Missing selection '+key);
    $('soloMuscleBtn').click();
    check(sameMeshes(visible(),targetGroups().get(key)),'Isolation '+key);
    if(key.includes('-belly_rebuilt_')){
      const p=visible()[0].geometry.attributes.position,v=V3();
      for(let i=0;i<100;i++){
        const angle=i*2.39996323;
        camera.aspect=.45+2*(i%17)/16;
        frame(V3().set(Math.cos(angle),i/50-1,Math.sin(angle)));
        camera.updateMatrixWorld();
        for(let j=0;j<p.count;j++){
          v.fromBufferAttribute(p,j).project(camera);
          check(Math.max(Math.abs(v.x),Math.abs(v.y),Math.abs(v.z))<1,'Clipped '+key);
        }
      }
      rows.push({group:key,passed:100,failed:0});
      camera.aspect=aspect;frame(view);
    }
    $('removeMuscleBtn').click();
    check(!targetGroups().has(key),'Hide '+key);
    $('showAllMusclesBtn').click();
    check(visible().length===208,'Restore '+key);
  }
  function sameMeshes(a,b){return a.length===b.length&&a.every(m=>b.includes(m));}
  for(const id of ['pawPreview','hindPreview']){
    $(id).click();
    for(const m of visible())check(!paws.has(m.name)||m.geometry===paws.get(m.name).combined,'Preview fallback');
    $(id).click();
  }
  for(const side of ['L','R'])for(const name of Object.keys(hindFans)){
    const key='dog_muscular_'+name+'-belly_rebuilt_'+side;
    const color=rebuilt.get(key)[0].geometry.attributes.color;
    let transition=0,root=0;
    for(let i=0;i<color.count;i++){
      const blue=color.getZ(i);
      if(blue>.39)root++;
      else if(blue>.06)transition++;
    }
    check(root>0&&transition>0,'Missing transition '+key);
  }
  check(junctionViews.size===16,'Missing junction views');
  let viewIndex=0;
  for(const [id,{side,pattern}] of junctionViews){
    $('muscleGroup').value=id;
    $('muscleGroup').onchange();
    const shown=visible();
    for(const bone of ["femur","tibia","patella"])for(const leg of ["L","R"]){
      const key="dog_skeletal_"+bone+"_"+leg;
      check(sources.get(key)?.visible===(leg===side),id+" bone context "+key);
    }
    check(shown.length===[3,6,3,9,2,2,5,5][viewIndex++%8]&&
      shown.every(m=>m.name.endsWith('_'+side)&&pattern.test(m.name)),id+' '+shown.map(m=>m.name));
  }
  $('muscleGroup').value='all';
  $('muscleGroup').onchange();
  $('context').checked=true;
  update();
  $('sourceReview').click();
  check(!added.some(m=>m.visible),'Source review overlap');
  $('sourceReview').click();
  $('rebuiltOnly').click();
  check(!junctionViews.size,'Stale junction views');
  check(sameMeshes(visible(),original),'Atlas restoration');
  check(rows.length===34,'Missing camera trials');
  return [...rows,{group:'Rebuilt isolation',passed:keys.length,failed:0}];
};
