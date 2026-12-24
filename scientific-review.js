(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co';
const KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);
let db,canReview=false,canPublish=false,currentProfileId=null;
function node(parent,tag,value,cls){const n=document.createElement(tag);n.textContent=String(value??'');if(cls)n.className=cls;parent.appendChild(n);return n;}
function alert(text,error=false){const a=$('review-alert');a.textContent=text;a.style.background=error?'#fff0ed':'#fff4df';a.style.color=error?'#8a3529':'#72531d';}
function decisionLabel(d){return ({approve:'موافقة',request_changes:'طلب تعديل',reject:'رفض',hold:'إيقاف للمراجعة'})[d]||d;}
async function start(){
 $('year').textContent=new Date().getFullYear();
 if(!window.supabase?.createClient){alert('تعذر تحميل مكتبة الاتصال. أعد تحميل الصفحة.',true);return;}
 db=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 const s=await db.auth.getSession();
 if(s.error||!s.data.session){alert('يلزم تسجيل الدخول أولاً. افتح بوابة الحسابات ثم عُد إلى هذه الصفحة.');const a=node($('review-list'),'a','فتح بوابة الحسابات');a.href='./account.html';return;}
 const authUser=await db.auth.getUser();\n if(authUser.error||!authUser.data.user){alert('تعذر التحقق من هوية الحساب.',true);return;}\n const profile=await db.from('users').select('id').eq('auth_user_id',authUser.data.user.id).maybeSingle();\n if(profile.error||!profile.data){alert('لا يوجد ملف حساب مرتبط بالجلسة.',true);return;}\n currentProfileId=profile.data.id;\n const [r,p]=await Promise.all([
  db.rpc('admin_has_permission',{permission_code:'content.review'}),
  db.rpc('admin_has_permission',{permission_code:'content.publish'})
 ]);
 if(r.error||p.error){alert('تعذر التحقق من صلاحيات المراجعة. حاول لاحقاً.',true);return;}
 canReview=r.data===true;canPublish=p.data===true;
 if(!canReview&&!canPublish){alert('هذا القسم مخصص لأعضاء المراجعة والنشر المخولين فقط.',true);return;}
 alert('تم التحقق من صلاحياتك. لا تُنشر أي مادة إلا بعد موافقتين مستقلتين.');
 await load();
}
async function load(){
 const root=$('review-list');root.replaceChildren();
 const result=await db.from('reading_rules').select('id,title,topic,description,scope_description,content_state,version,created_by,created_at').in('content_state',['draft','under_review','needs_update']).order('created_at',{ascending:true});
 if(result.error){alert('تعذر تحميل المواد قيد المراجعة. تحقق من الاتصال والصلاحيات.',true);return;}
 if(!result.data?.length){node(root,'div','لا توجد حالياً مواد قرائية مرسلة للمراجعة. عند إدراج مواد موثقة ستظهر هنا، ولن تُنشأ مادة علمية تلقائياً.','review-empty');return;}
 for(const item of result.data){
  const card=node(root,'article','','review-item');
  node(card,'h2',item.title);
  node(card,'p',item.description||'لا يوجد وصف مضاف.');
  node(card,'div','المجال: '+item.topic+' · النطاق: '+item.scope_description,'review-meta');
  node(card,'div','الحالة: '+item.content_state+' · الإصدار: '+item.version,'review-meta');
  const reviews=await db.from('content_reviews').select('reviewer_user_id,decision,notes,reviewed_at').eq('reading_rule_id',item.id).order('reviewed_at',{ascending:true});
  if(reviews.error){node(card,'p','تعذر قراءة سجل المراجعات.','review-status error');continue;}
  const decisions=reviews.data||[];
  const approvals=decisions.filter(x=>x.decision==='approve').length;
  const blocked=decisions.some(x=>['reject','request_changes','hold'].includes(x.decision));
  const box=node(card,'div','','review-decisions');
  node(box,'strong','المراجعات المسجلة: '+decisions.length+' · الموافقات: '+approvals+'/2');
  if(!decisions.length)node(box,'p','لم تسجل مراجعات بعد.','decision');
  decisions.forEach(d=>node(box,'div',decisionLabel(d.decision)+' — '+d.notes+' · '+new Date(d.reviewed_at).toLocaleDateString('ar'),'decision'));
  if(canReview&&item.created_by!==currentProfileId){
   const form=node(card,'div','','review-actions');
   const notes=node(form,'textarea','');notes.placeholder='اكتب ملاحظات علمية واضحة (10 أحرف على الأقل)';notes.minLength=10;notes.maxLength=4000;
   const select=node(form,'select','');
   [['approve','موافقة علمية'],['request_changes','طلب تعديلات'],['reject','رفض'],['hold','إيقاف للمراجعة']].forEach(([v,t])=>{const o=node(select,'option',t);o.value=v;});
   const btn=node(form,'button','حفظ قرار المراجعة');btn.type='button';
   const status=node(form,'div','','review-status');
   btn.addEventListener('click',async()=>{if(notes.value.trim().length<10){status.textContent='اكتب ملاحظات لا تقل عن عشرة أحرف.';status.className='review-status error';return;}btn.disabled=true;status.textContent='جارٍ حفظ القرار…';const saved=await db.rpc('review_reading_rule',{p_reading_rule_id:item.id,p_decision:select.value,p_notes:notes.value.trim()});btn.disabled=false;if(saved.error){status.textContent='تعذر حفظ القرار. قد تكون المادة من إنشائك أو لا تملك الصلاحية.';status.className='review-status error';return;}status.textContent='تم حفظ قرار المراجعة.';await load();});
  }else if(canReview){node(card,'p','لا يمكنك مراجعة مادة أنشأتها بنفسك.','review-status');}
  if(canPublish&&approvals>=2&&!blocked){
   const pub=node(card,'button','نشر المادة بعد استيفاء المراجعتين','');pub.type='button';pub.style.cssText='margin-top:12px;background:#0d3027;color:white;border:0;padding:11px 16px;font:inherit;cursor:pointer';
   const status=node(card,'div','','review-status');
   pub.addEventListener('click',async()=>{if(!confirm('تأكيد نشر المادة؟ ستصبح متاحة وفق سياسات المحتوى المعتمد.'))return;pub.disabled=true;status.textContent='جارٍ التحقق والنشر…';const out=await db.rpc('publish_reading_rule',{p_reading_rule_id:item.id});pub.disabled=false;if(out.error){status.textContent='لم يتم النشر؛ تحقق من اكتمال المراجعات وعدم وجود قرار معلق.';status.className='review-status error';return;}status.textContent='تم نشر المادة بعد تحقق قاعدة البيانات من الشروط.';await load();});
  }
 }
}
window.addEventListener('load',start,{once:true});
})();