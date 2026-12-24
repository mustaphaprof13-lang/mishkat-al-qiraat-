(()=>{'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co',KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);let db,canManage=false,canReview=false,profiles=[],citations=[],sources={};
const claims={kunya:'الكنية',nisbah:'النسبة',alternate_names:'الأسماء الأخرى',era_label:'العصر أو الطبقة',death_year_hijri:'سنة الوفاة الهجرية',death_year_ce:'سنة الوفاة الميلادية',region:'البلد أو الإقليم',biography:'السيرة والتعريف',scholarly_position:'المكانة العلمية',teachers_summary:'الشيوخ',students_summary:'التلاميذ',transmission_summary:'ملخص الرواية أو الطريق',methodological_notes:'الملاحظات المنهجية'};
function status(t,bad=false){$('evidence-status').textContent=t;$('evidence-status').className='evidence-status'+(bad?' error':'');}
function opt(el,v,t){const o=document.createElement('option');o.value=v;o.textContent=t;el.appendChild(o);}
function profileLabel(p){const kind=p.imam_id?'إمام':p.narrator_id?'راوٍ':'طريق';return kind+' · '+p.id.slice(0,8)+' · '+p.profile_status;}
async function init(){
 $('year').textContent=new Date().getFullYear();if(!window.supabase?.createClient){status('تعذر تحميل مكتبة الاتصال.',true);return;}
 db=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true}});
 const s=await db.auth.getSession();if(s.error||!s.data.session){status('سجّل الدخول أولاً.',true);return;}
 const [m,r]=await Promise.all([db.rpc('admin_has_permission',{permission_code:'qiraat.catalog.manage'}),db.rpc('admin_has_permission',{permission_code:'content.review'})]);
 canManage=!m.error&&m.data===true;canReview=!r.error&&r.data===true;
 if(!canManage&&!canReview){status('تحتاج إلى صلاحية مدير الفهرس أو المراجع العلمي.',true);return;}
 if(canManage){$('evidence-form').hidden=false;await loadOptions();}
 status(canManage&&canReview?'تم التحقق من صلاحيات الإدارة والمراجعة.':canManage?'وضع مدير الفهرس: ربط الأدلة وإرسالها للمراجعة.':'وضع المراجع: مراجعة الأدلة المعلقة فقط.');
 await loadEvidence();
}
async function loadOptions(){
 const [p,c,s]=await Promise.all([
  db.from('qiraat_entity_profiles').select('id,imam_id,narrator_id,transmission_path_id,profile_status').neq('profile_status','verified').order('created_at',{ascending:false}),
  db.from('citations').select('id,source_id,volume,page,section,locator_type,verification_status').order('id'),
  db.from('sources').select('id,title,author,verification_status')
 ]);
 if(p.error||c.error||s.error){status('تعذر تحميل الملفات أو الاستشهادات. تحقق من صلاحية المكتبة المرجعية.',true);return;}
 profiles=p.data||[];citations=c.data||[];for(const x of s.data||[])sources[x.id]=x;
 const ps=$('profile-select'),cs=$('citation-select');ps.replaceChildren();cs.replaceChildren();opt(ps,'','اختر الملف');opt(cs,'','اختر الاستشهاد');
 for(const x of profiles)opt(ps,x.id,profileLabel(x));
 for(const x of citations){const src=sources[x.source_id];opt(cs,x.id,(src?.title||'مصدر غير متاح')+' · '+[x.volume&&('ج '+x.volume),x.page&&('ص '+x.page),x.section].filter(Boolean).join(' / ')+' · '+x.verification_status);}
}
async function loadEvidence(){
 const id=$('profile-select').value;const box=$('evidence-list');box.replaceChildren();
 let q=db.from('qiraat_profile_citations').select('id,profile_id,citation_id,claim_key,claim_note,review_status,created_by,reviewed_by,reviewed_at,review_note').order('created_at',{ascending:false});
 if(id)q=q.eq('profile_id',id);
 const r=await q;if(r.error){box.textContent='تعذر تحميل الأدلة المرتبطة.';return;}
 const rows=r.data||[];if(!rows.length){box.textContent=id?'لا توجد أدلة مرتبطة بهذا الملف بعد.':'لا توجد روابط أدلة ظاهرة لهذا الحساب.';return;}
 for(const x of rows){const cite=citations.find(c=>c.id===x.citation_id);const src=sources[cite?.source_id];const card=document.createElement('article');card.className='evidence-item';const title=document.createElement('strong');title.textContent=(claims[x.claim_key]||x.claim_key)+' · '+(src?.title||'مرجع');card.appendChild(title);const meta=document.createElement('small');meta.textContent='حالة الدليل: '+x.review_status+' · الاستشهاد: '+(cite?.verification_status||'غير متاح')+' · المصدر: '+(src?.verification_status||'غير متاح')+' · '+[cite?.volume&&('ج '+cite.volume),cite?.page&&('ص '+cite.page),cite?.section].filter(Boolean).join(' / ');card.appendChild(meta);const note=document.createElement('p');note.textContent=x.claim_note;card.appendChild(note);if(x.review_note){const n=document.createElement('small');n.textContent='ملاحظة المراجع: '+x.review_note;card.appendChild(n);}
 if(canReview&&x.review_status==='pending'){const actions=document.createElement('div');actions.className='evidence-actions';for(const decision of ['verified','rejected']){const b=document.createElement('button');b.className=decision==='rejected'?'reject':'';b.textContent=decision==='verified'?'تحقق من الدليل':'ارفض الدليل';b.addEventListener('click',()=>review(x.id,decision));actions.appendChild(b);}card.appendChild(actions);}
 if(canManage&&x.review_status==='pending'){const actions=document.createElement('div');actions.className='evidence-actions';const b=document.createElement('button');b.className='reject';b.textContent='حذف الربط المعلق';b.addEventListener('click',()=>removeLink(x.id));actions.appendChild(b);card.appendChild(actions);}
 box.appendChild(card);}
}
async function review(id,decision){const note=prompt(decision==='verified'?'أدخل ملاحظة المراجعة وأساس التحقق:':'أدخل سبب رفض الدليل:');if(!note?.trim())return;const r=await db.rpc('review_qiraat_profile_citation',{p_link_id:id,p_decision:decision,p_note:note.trim()});if(r.error){status('تعذرت المراجعة: '+r.error.message,true);return;}status('تم تسجيل قرار المراجع في قاعدة البيانات.');await loadEvidence();}
async function removeLink(id){if(!confirm('حذف رابط الدليل المعلق؟ لن يحذف المصدر أو الاستشهاد.'))return;const r=await db.from('qiraat_profile_citations').delete().eq('id',id);if(r.error){status('تعذر حذف الرابط: '+r.error.message,true);return;}status('حُذف رابط الدليل المعلق فقط.');await loadEvidence();}
$('profile-select').addEventListener('change',loadEvidence);
$('evidence-form').addEventListener('submit',async e=>{e.preventDefault();if(!canManage)return;const b=e.currentTarget.querySelector('button');b.disabled=true;const r=await db.from('qiraat_profile_citations').insert({profile_id:$('profile-select').value,citation_id:$('citation-select').value,claim_key:$('claim-select').value,claim_note:$('claim-note').value.trim()}).select('id').single();b.disabled=false;if(r.error){status('لم تتم إضافة الدليل: '+r.error.message,true);return;} $('claim-note').value='';status('أضيف الدليل بحالة «معلق» وينتظر مراجعاً مستقلاً.');await loadEvidence();});
window.addEventListener('load',init,{once:true});
})();