// Run through tests/browser.py against a loaded Muscles tab.
window.runChecks=()=>{
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  const atlas=[...layers.get('muscular').groups.values()].flat();
  const original=atlas.filter(m=>m.visible);
  $('rebuiltOnly').click();
  const added=[...rebuilt.values()].flat();
  const visible=()=>[...atlas,...added].filter(m=>m.visible);
  check(added.length===94&&visible().length===160,'Incomplete reconstruction');
  for(const m of atlas.filter(m=>m.visible)){
    const d=m.userData;
    check(d.experimentalShoulder||d.experimentalCct||d.elbowFit||
      m.geometry===paws.get(m.name)?.combined,'Atlas overlay '+m.name);
  }
  const keys=[...targetGroups().keys()];
  for(const key of keys){
    check(selectMuscle(key),'Missing selection '+key);
    $('soloMuscleBtn').click();
    check(sameMeshes(visible(),targetGroups().get(key)),'Isolation '+key);
    $('removeMuscleBtn').click();
    check(!targetGroups().has(key),'Hide '+key);
    $('showAllMusclesBtn').click();
    check(visible().length===160,'Restore '+key);
  }
  function sameMeshes(a,b){return a.length===b.length&&a.every(m=>b.includes(m));}
  for(const id of ['pawPreview','hindPreview']){
    $(id).click();
    for(const m of visible())check(!paws.has(m.name)||m.geometry===paws.get(m.name).combined,'Preview fallback');
    $(id).click();
  }
  $('sourceReview').click();
  check(!added.some(m=>m.visible),'Source review overlap');
  $('sourceReview').click();
  $('rebuiltOnly').click();
  check(sameMeshes(visible(),original),'Atlas restoration');
  return [{group:'Rebuilt isolation',passed:keys.length,failed:0}];
};
