(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co';
const KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);let db,allowed=false;
const val=(form,name)=>String(new FormData(form).get(name)||'').trim();
function status(id,msg,error=false){const e=$(id);e.textContent=msg;e.className='lib-status'+(error?' error':'');}
function notify(msg,error=false){const e=$('lib-alert');e.textContent=msg;e.style.background=error?'#fff0ed':'#fff4df';e.style.color=error?'#963a2f':'#70521e';}
function option(parent,value,label){const o=document.createElement('option');o.value=value;o.textContent=label;parent.appendChild(o);}
async function init(){
 $('year').textContent=new Date().getFullYear();
 if(!window.supabase?.createClient){notify('تعذر تحميل مكتبة الاتصال.',true);return;}
 db=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true}});
 const s=await db.auth.getSession();if(s.error||!s.data.session){notify('سجّل الدخول أولاً ثم افتح المكتبة من جديد.');return;}
 const perm=await db.rpc('admin_has_permission',{permission_code:'content.source.manage'});
 if(perm.error||perm.data!==true){notify('هذه المكتبة مخصصة لمسؤول فهرسة المصادر المخول فقط.',true);return;}
 allowed=true;notify('تم التحقق من صلاحيتك. يمكنك تسجيل المصادر والاستشهادات؛ وستبقى غير متحقق منها حتى المراجعة.');await load();
}
async function load(){
 const {data,error}=await db.from('sources').select('id,title,author,edition,publisher,publication_year,source_type,verification_status').order('created_at',{ascending:false});
 if(error){notify('تعذر تحميل المصادر. تحقق من الاتصال والصلاحيات.',true);return;}
 const list=$('source-list'),select=$('citation-form').elements.source;list.replaceChildren();select.replaceChildren();option(select,'','اختر مصدراً');
 if(!data?.length){const p=document.createElement('p');p.textContent='لا توجد مصادر مسجلة بعد.';list.appendChild(p);return;}
 for(const s of data){option(select,s.id,s.title);const card=document.createElement('div');card.className='lib-source';const title=document.createElement('strong');title.textContent=s.title;card.appendChild(title);const meta=document.createElement('small');meta.textContent=[s.author,s.edition,s.publisher,s.publication_year,'الحالة: '+s.verification_status].filter(Boolean).join(' · ');card.appendChild(meta);list.appendChild(card);}
}
$('source-form').addEventListener('submit',async e=>{
 e.preventDefault();if(!allowed)return;const f=e.currentTarget,b=f.querySelector('button');b.disabled=true;status('source-status','جارٍ الحفظ…');
 const year=val(f,'year');const {data,error}=await db.rpc('register_scientific_source',{p_title:val(f,'title'),p_author:val(f,'author')||null,p_edition:val(f,'edition')||null,p_publisher:val(f,'publisher')||null,p_publication_year:year?Number(year):null,p_source_type:val(f,'type'),p_language_code:val(f,'language')||'ar',p_isbn:val(f,'isbn')||null,p_doi:val(f,'doi')||null,p_catalog_url:val(f,'url')||null,p_bibliographic_notes:val(f,'notes')});
 b.disabled=false;if(error){status('source-status','لم يتم الحفظ. راجع البيانات والصلاحيات ثم أعد المحاولة.',true);return;}f.reset();status('source-status','تم تسجيل المصدر بحالة غير متحقق منها.');await load();
});
$('citation-form').addEventListener('submit',async e=>{
 e.preventDefault();if(!allowed)return;const f=e.currentTarget,b=f.querySelector('button');b.disabled=true;status('citation-status','جارٍ الحفظ…');
 const {data,error}=await db.rpc('register_scientific_citation',{p_source_id:val(f,'source'),p_volume:val(f,'volume')||null,p_page:val(f,'page')||null,p_section:val(f,'section')||null,p_locator_type:val(f,'locator'),p_quotation_text:val(f,'quote')||null,p_quotation_note:val(f,'note')||null});
 b.disabled=false;if(error){status('citation-status','لم يتم الحفظ. يلزم تحديد موضع واحد على الأقل.',true);return;}f.reset();status('citation-status','تم تسجيل الاستشهاد بحالة غير متحقق منها.');await load();
});
window.addEventListener('load',init,{once:true});
})();