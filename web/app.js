const $=s=>document.querySelector(s);let inventory=JSON.parse(localStorage.getItem('hf_inventory')||'[]');let designs=JSON.parse(localStorage.getItem('hf_designs')||'[]');let placed=[];
function persist(){localStorage.setItem('hf_inventory',JSON.stringify(inventory));localStorage.setItem('hf_designs',JSON.stringify(designs));renderInventory();syncSelects()}
function renderInventory(){$('#count').textContent=inventory.reduce((n,x)=>n+x.qty,0)+' pieces';$('#items').innerHTML=inventory.map((x,i)=>'<div class="item"><div><b>'+esc(x.name)+'</b><small>'+esc(x.category)+' · '+x.qty+' available</small></div><div><button data-minus="'+i+'" class="secondary">−</button><button data-plus="'+i+'">+</button></div></div>').join('')||'<p class="hint">Your inventory is empty. Add items you own to start planning.</p>'}
function esc(s){return String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))}
$('#addItem').onclick=()=>{let name=$('#itemName').value.trim(),qty=Math.max(1,Math.min(999,Number($('#qty').value)||1)),category=$('#category').value;if(!name)return;let found=inventory.find(x=>x.name.toLowerCase()===name.toLowerCase()&&x.category===category);if(found)found.qty+=qty;else inventory.push({name,category,qty});$('#itemName').value='';persist()};
$('#items').onclick=e=>{let m=e.target.dataset.minus,p=e.target.dataset.plus;if(m!==undefined){inventory[m].qty--;if(inventory[m].qty<=0)inventory.splice(m,1);persist()}if(p!==undefined){inventory[p].qty++;persist()}};
$('#saveProfile').onclick=()=>{localStorage.setItem('hf_player',$('#player').value);localStorage.setItem('hf_level',$('#level').value);alert('Profile saved on this device.')};
$('#player').value=localStorage.getItem('hf_player')||'';$('#level').value=localStorage.getItem('hf_level')||10;
document.querySelectorAll('.tab').forEach(b=>b.onclick=()=>{document.querySelectorAll('.tab,.view').forEach(x=>x.classList.remove('active'));b.classList.add('active');$('#'+b.dataset.tab).classList.add('active')});
$('#theme').onclick=()=>document.body.classList.toggle('dark');
$('#imageInput').onchange=e=>{let f=e.target.files[0];if(!f)return;let img=$('#preview');img.src=URL.createObjectURL(f)};
function syncSelects(){let options=inventory.map((x,i)=>'<option value="'+i+'">'+esc(x.name)+' ('+x.qty+')</option>').join('');$('#placeItem').innerHTML='<option value="">Select inventory item</option>'+options;$('#layoutSelect').innerHTML='<option value="">Choose a design</option>'+designs.map((d,i)=>'<option value="'+i+'">'+esc(d.name)+'</option>').join('')}
$('#generate').onclick=()=>{if(!inventory.length){alert('Add your real items to inventory first.');return}let styles=[['Royal Garden','Royal'],['Nature Retreat','Nature'],['Organized Farm','Organized']];designs=styles.map(([name,style])=>{let cells=[];let n=0;inventory.forEach(it=>{for(let k=0;k<it.qty&&n<144;k++,n++){let x=n%12,y=Math.floor(n/12);if(style==='Nature')y=(y+(x%2))%12;cells.push({name:it.name,category:it.category,x,y})}});return{name,style,cells}});localStorage.setItem('hf_designs',JSON.stringify(designs));$('#designs').innerHTML=designs.map((d,i)=>'<article class="design-card"><label>'+d.style.toUpperCase()+' CONCEPT</label><h3>'+d.name+'</h3><p>'+d.cells.length+' pieces · uses only your entered inventory</p><button data-use="'+i+'">Open in editor</button></article>').join('');syncSelects()};
$('#designs').onclick=e=>{if(e.target.dataset.use!==undefined){$('#layoutSelect').value=e.target.dataset.use;loadDesign();document.querySelector('[data-tab="editor"]').click()}};
function drawGrid(){let grid=$('#grid');grid.innerHTML='';for(let i=0;i<144;i++){let c=document.createElement('button');c.className='cell'+(placed[i]?' filled':'');c.textContent=placed[i]?placed[i].name.slice(0,2):'';c.title=placed[i]?.name||'Empty';c.onclick=()=>{if(placed[i])placed[i]=null;else{let item=inventory[Number($('#placeItem').value)];if(!item){alert('Select an inventory item first.');return}let used=placed.filter(x=>x&&x.name===item.name).length;if(used>=item.qty){alert('You have used all available '+item.name+' items.');return}placed[i]={name:item.name,category:item.category}}drawGrid()};grid.append(c)}}
function loadDesign(){let d=designs[Number($('#layoutSelect').value)];placed=Array(144).fill(null);if(d)d.cells.forEach(c=>{let i=c.y*12+c.x;if(i<144)placed[i]={name:c.name,category:c.category}});drawGrid()}
$('#layoutSelect').onchange=loadDesign;$('#clearGrid').onclick=()=>{placed=Array(144).fill(null);drawGrid()};
$('#export').onclick=()=>{let canvas=document.createElement('canvas'),ctx=canvas.getContext('2d'),size=720,cell=60;canvas.width=canvas.height=size;ctx.fillStyle='#e4ecd9';ctx.fillRect(0,0,size,size);for(let i=0;i<144;i++){let x=i%12*cell,y=Math.floor(i/12)*cell;ctx.strokeStyle='#c3d4b9';ctx.strokeRect(x,y,cell,cell);if(placed[i]){ctx.fillStyle='#315c3d';ctx.font='12px sans-serif';ctx.fillText(placed[i].name.slice(0,8),x+3,y+32)}}let a=document.createElement('a');a.download='haider-farm-layout.png';a.href=canvas.toDataURL();a.click()};
renderInventory();syncSelects();placed=Array(144).fill(null);drawGrid();if(designs.length)$('#designs').innerHTML=designs.map((d,i)=>'<article class="design-card"><h3>'+esc(d.name)+'</h3><p>'+d.cells.length+' items</p><button data-use="'+i+'">Open in editor</button></article>').join('');
const FARM_AI_ENDPOINT='https://haider-farm-design-ai.haider-sabba.workers.dev/v1/design/interpret';
let pendingAI=null;
const aiResult=$('#aiResult'),aiApply=$('#aiApply');
$('#aiInterpret').onclick=async()=>{
  const command=$('#aiCommand').value.trim();
  if(!command){aiResult.textContent='Write a design request first.';return}
  if(!placed.some(Boolean)){aiResult.textContent='Open a design in the editor first so AI has a real layout to inspect.';return}
  $('#aiInterpret').disabled=true;aiApply.disabled=true;pendingAI=null;aiResult.textContent='AI is interpreting your request…';
  try{
    const payload={command,provider:$('#aiProvider').value,inventory:inventory.map(x=>({name:x.name,category:x.category,quantity:x.qty})),layout:{width:12,height:12,items:placed.map((x,i)=>x?({name:x.name,category:x.category,x:i%12,y:Math.floor(i/12)}):null).filter(Boolean)}};
    let data;
    if(payload.provider==='puter'){
      if(!window.puter?.ai?.chat)throw new Error('Puter.js did not load. Check your internet connection and reload.');
      const prompt=['You interpret commands for an independent Hay Day farm planner. Return ONLY JSON with action, category, explanation.','Allowed actions: remove_category, move_category, symmetry, compact, unsupported.','Allowed categories exactly: Decorations, Trees & bushes, Paths & fences, Buildings, Animals.','Only remove/move categories currently present in placed items. Use symmetry for mirror requests and compact for space-saving. For creating new objects, screenshot recognition, water, bridges, roads, 3D previews or unsupported edits, return unsupported.','Never invent items, quantities or placements. This endpoint only interprets a safe action. Ambiguous requests => unsupported.','Command: '+command,'Inventory: '+JSON.stringify(payload.inventory),'Placed layout: '+JSON.stringify(payload.layout)].join('\\n');
      const result=await puter.ai.chat(prompt,{model:'gpt-5.4-nano',temperature:0.1,max_tokens:300});
      const content=typeof result==='string'?result:result?.message?.content;
      if(!content)throw new Error('Puter returned an empty response.');
      const cleaned=String(content).trim().replace(/^\x60{3}(?:json)?/i,'').replace(/\x60{3}$/i,'').trim();
      const first=cleaned.indexOf('{'),last=cleaned.lastIndexOf('}');
      if(first<0||last<=first)throw new Error('Puter did not return a valid action.');
      data=JSON.parse(cleaned.slice(first,last+1));data.provider='Puter';
    }else{
      const response=await fetch(FARM_AI_ENDPOINT,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)});
      data=await response.json();
      if(!response.ok)throw new Error(data.message||data.error||'AI request failed (HTTP '+response.status+')');
    }
    const count=placed.filter(x=>x&&(data.category?x.category===data.category:true)).length;
    if(data.action==='unsupported'||!['remove_category','move_category','symmetry','compact'].includes(data.action))throw new Error(data.explanation||'This request is not supported by the current editor.');
    if((data.action==='remove_category'||data.action==='move_category')&&count===0)throw new Error('No placed items match the requested category.');
    pendingAI={...data};
    aiResult.textContent=(data.explanation||'AI suggestion ready.')+' · '+count+' affected items · '+(data.provider||'AI')+'. Review, then apply.';
    aiApply.disabled=false;
  }catch(error){aiResult.textContent='No changes made: '+error.message;pendingAI=null}
  finally{$('#aiInterpret').disabled=false}
};
aiApply.onclick=()=>{
  if(!pendingAI)return;
  const next=placed.slice(),action=pendingAI.action,category=pendingAI.category;
  if(action==='remove_category'){
    for(let i=0;i<144;i++)if(next[i]&&next[i].category===category)next[i]=null;
  }else if(action==='move_category'){
    const moving=[];for(let i=0;i<144;i++)if(next[i]&&next[i].category===category){moving.push(next[i]);next[i]=null}
    const free=[];for(let i=0;i<144;i++)if(!next[i])free.push(i);
    if(free.length<moving.length){aiResult.textContent='Not enough free cells. No changes made.';return}
    moving.forEach((item,i)=>next[free[i]]=item);
  }else if(action==='compact'){
    const items=next.filter(Boolean);for(let i=0;i<144;i++)next[i]=items[i]||null;
  }else if(action==='symmetry'){
    const items=next.filter(Boolean),mirrored=Array(144).fill(null);
    for(const item of items){const original=next.findIndex(x=>x===item);const target=Math.floor(original/12)*12+(11-(original%12));if(!mirrored[target])mirrored[target]=item;else{const free=mirrored.findIndex(x=>!x);if(free<0){aiResult.textContent='Symmetry needs more free cells. No changes made.';return}mirrored[free]=item}}
    for(let i=0;i<144;i++)next[i]=mirrored[i];
  }
  const counts=new Map();for(const item of next.filter(Boolean)){const key=item.name+'|'+item.category;counts.set(key,(counts.get(key)||0)+1)}
  for(const [key,used] of counts){const [name,cat]=key.split('|'),owned=inventory.find(x=>x.name===name&&x.category===cat)?.qty||0;if(used>owned){aiResult.textContent='Inventory validation failed. No changes made.';return}}
  placed=next;drawGrid();pendingAI=null;aiApply.disabled=true;aiResult.textContent='AI proposal applied to this browser draft. Your saved designs and Hay Day game were not changed.';
};
