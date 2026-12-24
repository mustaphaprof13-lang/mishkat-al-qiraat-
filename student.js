(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co';
const KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);
let client=null;
function error(text){$('student-error').textContent=text;$('student-error').hidden=false;}
function empty(id,text){$(id).innerHTML='';const p=document.createElement('p');p.className='empty-state';p.textContent=text;$(id).appendChild(p);}
function item(container,title,detail,tag){const el=document.createElement('div');el.className='data-item';const strong=document.createElement('strong');strong.textContent=title||'عنصر تعليمي';el.appendChild(strong);if(tag){const badge=document.createElement('span');badge.className='status-pill';badge.textContent=tag;el.appendChild(badge);}if(detail){const small=document.createElement('small');small.textContent=detail;el.appendChild(small);}$(container).appendChild(el);}
function failSoft(container,message){empty(container,message);}
async function load(session){
 $('student-loading').hidden=true;$('student-content').hidden=false;
 const auth=session.user;
 $('student-email').textContent=auth.email||'—';
 const userRes=await client.from('users').select('id,display_name,status,email_verified_at').eq('auth_user_id',auth.id).maybeSingle();
 if(userRes.error){error('تعذر قراءة ملفك من قاعدة البيانات. قد تحتاج إعدادات Data API أو صلاحيات القراءة إلى مراجعة.');return;}
 const user=userRes.data;
 if(!user){error('لم يُعثر على ملف الطالب المرتبط بحساب المصادقة. يرجى التواصل مع إدارة المنصة.');return;}
 $('student-name').textContent=user.display_name||'طالب مشكاة القراءات';
 $('student-status').textContent=user.status==='active'?'نشط':user.status==='pending'?'قيد التفعيل':user.status==='suspended'?'موقوف مؤقتاً':user.status||'—';
 const profileRes=await client.from('student_profiles').select('preferred_language').eq('user_id',user.id).maybeSingle();
 $('student-language').textContent=profileRes.data?.preferred_language==='ar'?'العربية':profileRes.data?.preferred_language||'العربية';
 const [coursesRes,enrollRes,sessionsRes]=await Promise.all([
  client.from('courses').select('id,title,description,level_code').eq('content_status','approved').order('created_at',{ascending:false}).limit(30),
  client.from('enrollments').select('id,status,enrolled_at,courses(title,level_code)').eq('student_user_id',user.id).order('enrolled_at',{ascending:false}).limit(20),
  client.from('recitation_sessions').select('id,scope_description,status,started_at,completed_at').eq('student_user_id',user.id).order('started_at',{ascending:false}).limit(10)
 ]);
 if(coursesRes.error)failSoft('student-courses','تعذر تحميل الدورات حالياً.');
 else if(!coursesRes.data?.length)failSoft('student-courses','لا توجد دورات منشورة ومعتمدة بعد. ستظهر هنا عند اعتماد أول دورة علمياً.');
 else{ $('student-courses').innerHTML='';coursesRes.data.forEach(c=>item('student-courses',c.title,(c.level_code||'')+' · '+(c.description||'').slice(0,150),'متاحة')); }
 if(enrollRes.error)failSoft('student-enrollments','تعذر تحميل تسجيلاتك حالياً.');
 else if(!enrollRes.data?.length)failSoft('student-enrollments','لم تسجل في أي دورة بعد. ستظهر دوراتك هنا بعد تفعيل التسجيل.');
 else{$('student-enrollments').innerHTML='';enrollRes.data.forEach(e=>item('student-enrollments',e.courses?.title||'دورة تعليمية',e.enrolled_at?new Date(e.enrolled_at).toLocaleDateString('ar'): '',e.status||'مسجل'));}
 if(sessionsRes.error)failSoft('student-sessions','تعذر تحميل الجلسات حالياً.');
 else if(!sessionsRes.data?.length)failSoft('student-sessions','لا توجد جلسات تلقي مسجلة في حسابك بعد.');
 else{$('student-sessions').innerHTML='';sessionsRes.data.forEach(s=>item('student-sessions',s.scope_description||'جلسة تلاوة',s.started_at?new Date(s.started_at).toLocaleString('ar'): '',s.status||'جلسة'));}
 $('student-summary').textContent='الدورات المتاحة: '+(coursesRes.data?.length||0)+' · التسجيلات: '+(enrollRes.data?.length||0)+' · الجلسات: '+(sessionsRes.data?.length||0);
}
async function init(){
 if(!window.supabase?.createClient){$('student-loading').hidden=true;error('تعذر تحميل خدمة الحسابات. تحقق من اتصال الإنترنت.');return;}
 client=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 const {data,error:sessionError}=await client.auth.getSession();
 if(sessionError){$('student-loading').hidden=true;return error('تعذر التحقق من جلسة الدخول. أعد المحاولة من بوابة الحسابات.');}
 if(!data.session){$('student-loading').hidden=true;error('هذه المساحة مخصصة للمستخدمين المسجلين. يرجى تسجيل الدخول أولاً.');const a=document.createElement('a');a.href='./account.html';a.textContent='الانتقال إلى بوابة الحسابات';a.style.color='#315541';$('student-error').appendChild(document.createElement('br'));$('student-error').appendChild(a);return;}
 await load(data.session);
 client.auth.onAuthStateChange((event,session)=>{if(event==='SIGNED_OUT'){window.location.href='./account.html';}});
}
$('student-logout').addEventListener('click',async()=>{if(!client)return;const {error:e}=await client.auth.signOut();if(e)return error('تعذر تسجيل الخروج. حاول مجدداً.');window.location.href='./account.html';});
$('year').textContent=new Date().getFullYear();window.addEventListener('load',init,{once:true});
})();