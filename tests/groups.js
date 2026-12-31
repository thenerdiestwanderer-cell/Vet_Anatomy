// Run 100 independent select, focus, isolate, hide and restore scenarios per region.
window.runChecks = async () => {
  const expected = {all:127,obturators:4,hindlimb:60,hip:18,thigh:24,crus:18,
                    calcaneal:10,forelimb:54,shoulder:30,arm:10,forearm:14};
  const rows=[], meshes=[...layers.get('muscular').groups.values()].flat();
  const optionKeys = id=>[...$(id).options].map(o=>o.value).filter(Boolean);
  const set = (id,value)=>{
    const el=$(id);
    if(typeof value==='boolean')el.checked=value;
    else el.value=value;
    el.dispatchEvent(new Event('change'));
  };
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  const same=(a,b)=>a.length===b.length&&a.every(x=>b.includes(x));
  const visible=()=>meshes.filter(m=>m.visible);
  const filters=optionKeys('muscleGroup');
  check(same(filters,Object.keys(expected)),'Filter inventory');
  const all=new Set(), originalAspect=camera.aspect;
  // Check accessory ownership independently of the app's display-key function.
  const members=new Map();
  for(const mesh of meshes){
    let key=mesh.name;
    if(mesh.userData.experimentalCct){
      const owner=['gastrocnemius','semitendinosus','gracilis','biceps-femoris'].find(s=>key.includes(s))
                  || 'flexor-digitorum-superficialis-pelvic';
      key='dog_muscular_'+owner+key.slice(-2);
    }else key=key.replace(/gastrocnemius_(medial|lateral)_/,'gastrocnemius_');
    const id='muscular|'+key;
    if(!members.has(id))members.set(id,[]);
    members.get(id).push(mesh);
  }
  for(const group of filters){
    set('muscleGroup',group);
    const keys=optionKeys('muscleList'), errors=[];
    check(keys.length===expected[group],group+': expected '+expected[group]+', got '+keys.length);
    const region=keys.flatMap(k=>members.get(k));
    const cases=Math.max(100,keys.length);
    for(let i=0;i<cases;i++){
      const key=keys[i%keys.length], owned=members.get(key);
      const first=i%2?'muscleList':'structure';
      try{
        check(same(visible(),region)&&same(optionKeys('structure'),keys),'region membership');
        const bones=!!(i&2);
        set('context',bones);
        set(first,key);
        check(selected===key && $('muscleList').value===key && menu.value===key,'selection mismatch');
        check(same(meshes.filter(m=>m.material===muscleHighlight),owned),'component highlight');
        $('soloMuscleBtn').click();
        check(same(visible(),owned),'isolate leaked or dropped a component');
        check([...layers.get('skeletal').groups.values()].flat().every(m=>m.visible===bones),'bone context');
        // Span portrait and landscape camera frames, independently of the CSS viewport.
        camera.aspect=.5+1.7*i/(cases-1);
        const dir=Object.keys(directions)[Math.floor(i/3)%6];
        document.querySelector('[data-dir="'+dir+'"]').click();
        $('focusMuscleBtn').click();
        camera.updateMatrixWorld();
        for(const m of owned){
          const box=new THREE.Box3().setFromObject(m,true);
          for(const point of [box.min,box.max,box.getCenter(V3())]){
            const v=point.project(camera);
            check(Math.max(Math.abs(v.x),Math.abs(v.y),Math.abs(v.z))<=1.001,'focus clipping '+dir);
          }
        }
        if(i%4===0)$('clearSoloMuscleBtn').click();
        $(i%2?'hideMuscle':'removeMuscleBtn').click();
        check(!selected&&!$('isolate').checked&&same(optionKeys('hiddenMuscleList'),[key]),'hide state');
        check(same(visible(),region.filter(m=>!owned.includes(m))),'hide visibility');
        if(i%5===0){
          set('muscleGroup',group==='all'?'hip':'all');
          check(!optionKeys('muscleList').includes(key)&&owned.every(m=>!m.visible),'cross-region hidden state');
          set('muscleGroup',group);
        }
        if(i%3===0)$('undoHideBtn').click();
        if(i%3===1){set('hiddenMuscleList',key);$('restoreOneBtn').click();}
        if(i%3===2)$('showAllMusclesBtn').click();
        check(same(visible(),region)&&!hiddenMuscles.size&&same(optionKeys('muscleList'),keys),'restoration');
        all.add(key);
      }catch(e){
        errors.push({i,key,message:e.message});
        $('showAllMusclesBtn').click();
        set('muscleGroup',group);
      }
    }
    camera.aspect=originalAspect;
    camera.updateProjectionMatrix();
    console.log('QA '+group+' '+cases+' cases, '+errors.length+' failures '+JSON.stringify(errors[0]||''));
    rows.push({group,passed:cases-errors.length,failed:errors.length,errors});
    await new Promise(resolve=>setTimeout(resolve,0));
  }
  if(!rows.some(r=>r.failed))check(all.size===127,'Missing muscle identity');
  console.log('QA '+all.size+' display identities exercised successfully');
  return rows;
};
