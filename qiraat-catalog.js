(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co';
const KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);let db,allowed=false;
const val=(f,n)=>String(new FormData(f).get(n)||'').trim();
function alertBox(msg,error=false){const e=$('cat-alert');e.textContent=msg;e.style.background=error?'#fff0ed':'#fff4df';e.style.color=error?'#963a2f':'#70521e';}
function status(id,msg,error=false){const e=$(id);e.textContent=msg;e.className='cat-status'+(error?' error':'');}
function opt(s,v,t){const o=document.createElement('option');o.value=v;o.textContent=t;s.appendChild(o);}
function card(list,title,meta){const d=document.createElement('div');d.className='cat-item';const b=document.createElement('strong');b.textContent=title;d.appendChild(b);const m=document.createElement('small');m.textContent=meta;d.appendChild(m);list.appendChild(d);}
async function init(){
 $('year').textContent=new Date().getFullYear();
 if(!window.supabase?.createClient){alertBox('تعذر تحميل مكتبة الاتصال.',true);return;}
 db=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true}});
 const s=await db.auth.getSession();if(s.error||!s.data.session){alertBox('سجّل الدخول أولاً.');return;}
 const p=await db.rpc('admin_has_permission',{permission_code:'qiraat.catalog.manage'});
 if(p.error||p.data!==true){alertBox('الفهرس الإداري مخصص للمخولين فقط. المحتوى المنشور يظهر عبر صفحات التعلم بعد تسجيل الدخول.',true);return;}
 allowed=true;alertBox('تم التحقق من صلاحية إدارة الفهرس. الإضافات تحفظ كمسودات ولا تعتمد تلقائياً.');await load();
}
async function load(){
 const [a,n,t]=await Promise.all([
 db.from('qiraat_imams').select('id,name_ar,name_latin,content_state').order('name_ar'),
 db.from('qiraat_narrators').select('id,imam_id,name_ar,content_state').order('name_ar'),
 db.from('transmission_paths').select('id,narrator_id,path_name,content_state').order('path_name')
 ]);
 for(const [x,label] of [[a,'الأئمة'],[n,'الرواة'],[t,'الطرق']])if(x.error){alertBox('تعذر تحميل '+label+' من قاعدة البيانات.',true);return;}
 const il=$('imam-list'),nl=$('narrator-list'),tl=$('path-list');il.replaceChildren();nl.replaceChildren();tl.replaceChildren();
 const is=$('narrator-form').elements.imam,ns=$('path-form').elements.narrator;is.replaceChildren();ns.replaceChildren();opt(is,'','اختر الإمام');opt(ns,'','اختر الراوي');
 for(const x of a.data||[]){card(il,x.name_ar,(x.name_latin?x.name_latin+' · ':'')+'الحالة: '+x.content_state);opt(is,x.id,x.name_ar);}
 for(const x of n.data||[]){const parent=(a.data||[]).find(z=>z.id===x.imam_id);card(nl,x.name_ar,(parent?.name_ar||'إمام غير متاح')+' · الحالة: '+x.content_state);opt(ns,x.id,x.name_ar+' — '+(parent?.name_ar||''));}
 for(const x of t.data||[]){const parent=(n.data||[]).find(z=>z.id===x.narrator_id);card(tl,x.path_name,(parent?.name_ar||'راوٍ غير متاح')+' · الحالة: '+x.content_state);}
}
async function submit(formId,table,payload,statusId,success){
 const f=$(formId),b=f.querySelector('button');f.addEventListener('submit',async e=>{e.preventDefault();if(!allowed)return;b.disabled=true;status(statusId,'جارٍ الحفظ…');
 const r=await db.from(table).insert(payload(f)).select('id').single();b.disabled=false;
 if(r.error){status(statusId,'تعذر الحفظ. تحقق من الحقول والصلاحيات.',true);return;}
 f.reset();status(statusId,success+' (مسودة).');await load();
 });
}
submit('imam-form','qiraat_imams',f=>({name_ar:val(f,'name'),name_latin:val(f,'latin')||null,content_state:'draft'}),'imam-status','تمت إضافة الإمام');
submit('narrator-form','qiraat_narrators',f=>({imam_id:val(f,'imam'),name_ar:val(f,'name'),content_state:'draft'}),'narrator-status','تمت إضافة الراوي');
submit('path-form','transmission_paths',f=>({narrator_id:val(f,'narrator'),path_name:val(f,'name'),content_state:'draft'}),'path-status','تمت إضافة الطريق');
window.addEventListener('load',init,{once:true});
})();