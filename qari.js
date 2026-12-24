(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co';
const KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);
let client=null,currentUser=null,students=[],sessions=[];
function showError(message){$('qari-error').textContent=message;$('qari-error').hidden=false;}
function setEmpty(id,message){$(id).replaceChildren();const p=document.createElement('p');p.className='qari-empty';p.textContent=message;$(id).appendChild(p);}
function addText(parent,tag,value,className){const el=document.createElement(tag);el.textContent=value??'';if(className)el.className=className;parent.appendChild(el);return el;}
function dateLabel(value){return value?new Date(value).toLocaleString('ar',{dateStyle:'medium',timeStyle:'short'}):'لم يحدد بعد';}
function statusLabel(value){return ({planned:'مجدولة',completed:'مكتملة',cancelled:'ملغاة',no_show:'لم يحضر'})[value]||value||'—';}
async function init(){
 $('qari-loading').hidden=false;
 if(!window.supabase?.createClient){$('qari-loading').hidden=true;return showError('تعذر تحميل خدمة الحسابات. تحقق من اتصال الإنترنت.');}
 client=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 const {data,error}=await client.auth.getSession();
 if(error){$('qari-loading').hidden=true;return showError('تعذر التحقق من جلسة الدخول.');}
 if(!data.session){$('qari-loading').hidden=true;showError('هذه المساحة مخصصة للمقرئين المسجلين. يرجى تسجيل الدخول أولاً.');const a=document.createElement('a');a.href='./account.html';a.textContent='الانتقال إلى بوابة الحسابات';$('qari-error').appendChild(document.createElement('br'));$('qari-error').appendChild(a);return;}
 currentUser=data.session.user;
 const me=await client.from('users').select('id,display_name,email,status').eq('auth_user_id',currentUser.id).maybeSingle();
 if(me.error||!me.data){$('qari-loading').hidden=true;return showError('تعذر العثور على ملف الحساب المرتبط.');}
 const profile=await client.from('qari_profiles').select('verification_status,biography,verified_at').eq('user_id',me.data.id).maybeSingle();
 $('qari-loading').hidden=true;
 if(profile.error){return showError('تعذر التحقق من ملف المقرئ.');}
 if(!profile.data){$('qari-alert').hidden=false;$('qari-alert').textContent='لا يوجد ملف مقرئ معتمد مرتبط بهذا الحساب. تواصل مع إدارة المنصة لتقديم طلب التحقق؛ لا يمكن تحويل حساب الطالب إلى مقرئ من هذه الصفحة.';return;}
 $('qari-content').hidden=false;
 $('qari-name').textContent=me.data.display_name||'—';$('qari-email').textContent=me.data.email||currentUser.email||'—';
 $('qari-verification').textContent=profile.data.verification_status==='verified'?'مقرئ موثّق':'قيد التحقق أو غير معتمد';
 if(profile.data.verification_status!=='verified'){$('qari-alert').hidden=false;$('qari-alert').textContent='ملف المقرئ غير معتمد بعد. يمكنك الاطلاع على الملف، لكن عرض الطلاب وإنشاء الجلسات محجوبان حتى اعتماد التحقق العلمي والإداري.';return;}
 await loadTeachingData(me.data.id);
}
async function loadTeachingData(myId){
 const a=await client.from('teacher_student_assignments').select('id,student_user_id,starts_at,ends_at,revoked_at').eq('teacher_user_id',myId).is('revoked_at',null).order('starts_at',{ascending:false}).limit(100);
 if(a.error){setEmpty('qari-students','تعذر تحميل الطلاب المرتبطين.');return;}
 const active=a.data.filter(x=>!x.ends_at||new Date(x.ends_at)>new Date());
 const ids=[...new Set(active.map(x=>x.student_user_id))];
 if(ids.length){const u=await client.from('users').select('id,display_name,email,status').in('id',ids);if(u.error){setEmpty('qari-students','تعذر تحميل بيانات الطلاب.');return;}students=u.data||[];}
 $('qari-student-count').textContent=String(students.length);
 renderStudents();populateStudentSelect();
 const [s,f]=await Promise.all([
  client.from('recitation_sessions').select('id,student_user_id,scope_description,status,started_at,completed_at').eq('teacher_user_id',myId).order('started_at',{ascending:false,nullsFirst:false}).limit(100),
  client.from('feedback').select('id,recitation_session_id,student_user_id,note,created_at').eq('teacher_user_id',myId).order('created_at',{ascending:false}).limit(50)
 ]);
 if(s.error){setEmpty('qari-sessions','تعذر تحميل الجلسات.');}
 else{sessions=s.data||[];renderSessions();populateFeedbackSelect();}
 if(f.error){$('feedback-message').textContent='تعذر تحميل سجل الملاحظات السابقة.';}
}
function renderStudents(){
 if(!students.length)return setEmpty('qari-students','لا يوجد طلاب مرتبطون بهذا المقرئ حالياً. يتم الربط من خلال إدارة المنصة بعد التحقق.');
 $('qari-students').replaceChildren();
 students.forEach(student=>{const card=document.createElement('article');card.className='qari-item';addText(card,'strong',student.display_name||'طالب');addText(card,'small',student.email||'بيانات البريد غير متاحة');addText(card,'small',student.status==='active'?'حساب نشط':'حالة الحساب: '+(student.status||'—'));$('qari-students').appendChild(card);});
}
function populateStudentSelect(){
 const select=$('session-student');select.replaceChildren();const first=document.createElement('option');first.value='';first.textContent='اختر طالباً';select.appendChild(first);
 students.forEach(s=>{const o=document.createElement('option');o.value=s.id;o.textContent=s.display_name||'طالب';select.appendChild(o);});
 $('session-form').querySelector('button').disabled=!students.length;
}
function renderSessions(){
 if(!sessions.length)return setEmpty('qari-sessions','لا توجد جلسات مسجلة بعد.');
 $('qari-sessions').replaceChildren();
 sessions.forEach(s=>{const card=document.createElement('article');card.className='qari-item';const student=students.find(x=>x.id===s.student_user_id);addText(card,'strong',student?.display_name||'طالب مرتبط');addText(card,'small',s.scope_description);addText(card,'small',statusLabel(s.status)+' · '+dateLabel(s.started_at));$('qari-sessions').appendChild(card);});
}
function populateFeedbackSelect(){
 const select=$('feedback-session');select.replaceChildren();const first=document.createElement('option');first.value='';first.textContent='اختر جلسة';select.appendChild(first);
 sessions.forEach(s=>{const o=document.createElement('option');o.value=s.id;o.textContent=(students.find(x=>x.id===s.student_user_id)?.display_name||'طالب')+' — '+s.scope_description.slice(0,70);select.appendChild(o);});
 $('feedback-form').querySelector('button').disabled=!sessions.length;
}
$('session-form').addEventListener('submit',async e=>{
 e.preventDefault();const studentId=$('session-student').value,scope=$('session-scope').value.trim();if(!studentId||!scope)return;
 const button=e.currentTarget.querySelector('button');button.disabled=true;$('session-message').textContent='جارٍ إنشاء الجلسة…';
 const {data,error}=await client.from('recitation_sessions').insert({student_user_id:studentId,teacher_user_id:students.length? (await client.from('users').select('id').eq('auth_user_id',currentUser.id).maybeSingle()).data?.id:null,scope_description:scope,status:'planned'}).select('id,student_user_id,scope_description,status,started_at,completed_at').single();
 button.disabled=false;
 if(error){$('session-message').textContent='تعذر إنشاء الجلسة. تحقق من ارتباط الطالب وصلاحية المقرئ.';return;}
 sessions.unshift(data);renderSessions();populateFeedbackSelect();$('session-scope').value='';$('session-message').textContent='تم إنشاء جلسة مجدولة بنجاح.';
});
$('feedback-form').addEventListener('submit',async e=>{
 e.preventDefault();const session=sessions.find(s=>s.id===$('feedback-session').value),note=$('feedback-note').value.trim();if(!session||!note)return;
 const me=await client.from('users').select('id').eq('auth_user_id',currentUser.id).maybeSingle();if(me.error||!me.data)return;
 const button=e.currentTarget.querySelector('button');button.disabled=true;$('feedback-message').textContent='جارٍ حفظ الملاحظة…';
 const {error}=await client.from('feedback').insert({recitation_session_id:session.id,teacher_user_id:me.data.id,student_user_id:session.student_user_id,note});
 button.disabled=false;
 $('feedback-message').textContent=error?'تعذر حفظ الملاحظة. تأكد من أن الجلسة والطالب مرتبطان بك.':'تم حفظ الملاحظة التعليمية.';
 if(!error)$('feedback-note').value='';
});
$('qari-logout').addEventListener('click',async()=>{if(!client)return;const {error}=await client.auth.signOut();if(error)return showError('تعذر تسجيل الخروج.');window.location.href='./account.html';});
$('year').textContent=new Date().getFullYear();window.addEventListener('load',init,{once:true});
})();