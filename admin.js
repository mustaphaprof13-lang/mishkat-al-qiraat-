(() => {
'use strict';
const URL='https://jsiqcukwssuvrkvoaxpy.supabase.co',KEY='sb_publishable_FF1gAS2SVVfrVjtHXu6rfw_9MO0-D2c';
const $=id=>document.getElementById(id);let db,profileId,users=[],qariProfiles=[],students=[],credentials=[],assignments=[];
function msg(id,t){$(id).textContent=t;$(id).hidden=false;}
function el(parent,tag,t,cls){const x=document.createElement(tag);x.textContent=String(t??'—');if(cls)x.className=cls;parent.appendChild(x);return x;}
function empty(id,t){$(id).replaceChildren();el($(id),'p',t,'admin-note');}

function showAdminLogin(){
 const host=$('admin-error');host.hidden=true;
 const panel=document.createElement('section');panel.className='admin-card';panel.style.maxWidth='520px';panel.style.margin='18px auto';
 const title=document.createElement('h2');title.textContent='تسجيل دخول الإدارة';panel.appendChild(title);
 const note=document.createElement('p');note.className='admin-status';note.textContent='أدخل بيانات حسابك الإداري هنا مباشرة. كلمة المرور لا تُرسل إلى أي جهة غير Supabase ولا تشاركها في المحادثة.';panel.appendChild(note);
 const form=document.createElement('form');form.className='admin-form';
 const emailLabel=document.createElement('label');emailLabel.textContent='البريد الإلكتروني';
 const email=document.createElement('input');email.type='email';email.required=true;email.autocomplete='username';email.dir='ltr';email.placeholder='البريد المسجل في المنصة';emailLabel.appendChild(email);
 const passLabel=document.createElement('label');passLabel.textContent='كلمة المرور';
 const pass=document.createElement('input');pass.type='password';pass.required=true;pass.autocomplete='current-password';pass.dir='ltr';passLabel.appendChild(pass);
 const button=document.createElement('button');button.type='submit';button.className='primary';button.textContent='دخول لوحة الإدارة';
 const status=document.createElement('p');status.className='admin-status';status.setAttribute('role','status');
 form.append(emailLabel,passLabel,button,status);panel.appendChild(form);$('admin-loading').after(panel);
 form.addEventListener('submit',async e=>{
  e.preventDefault();button.disabled=true;status.textContent='جارٍ التحقق من الحساب…';
  const result=await db.auth.signInWithPassword({email:email.value.trim(),password:pass.value});
  button.disabled=false;
  if(result.error){status.textContent='تعذر تسجيل الدخول. تحقق من البريد وكلمة المرور ثم أعد المحاولة.';console.error('Admin sign-in failed',result.error);return;}
  pass.value='';panel.remove();$('admin-loading').hidden=false;$('admin-loading').textContent='تم تسجيل الدخول؛ جارٍ التحقق من الصلاحيات…';await init();
 });
}
async function init(){
 if(!window.supabase?.createClient){$('admin-loading').hidden=true;return msg('admin-error','تعذر تحميل مكتبة الحسابات.');}
 db=window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 let sessionResult=null,sessionError=null;
 for(let attempt=0;attempt<4;attempt++){
   const result=await db.auth.getSession();sessionResult=result.data?.session||null;sessionError=result.error||null;
   if(sessionResult||sessionError)break;
   await new Promise(resolve=>setTimeout(resolve,500));
 }
 if(sessionError){$('admin-loading').hidden=true;console.error('Admin session read failed',sessionError);return msg('admin-error','تعذر قراءة جلسة الدخول من التخزين المحلي للمتصفح. افتح بوابة الحسابات ولوحة الإدارة في المتصفح نفسه، ثم أعد المحاولة.');}
 if(!sessionResult){$('admin-loading').hidden=true;return showAdminLogin();}
 const verified=await db.auth.getUser();if(verified.error||!verified.data.user){$('admin-loading').hidden=true;return msg('admin-error','تعذر التحقق من هوية الجلسة. سجّل الخروج ثم ادخل مجدداً.');}
 const activeEmail=verified.data.user.email||'غير متاح';
 const me=await db.from('users').select('id').eq('auth_user_id',verified.data.user.id).maybeSingle();
 if(me.error||!me.data){$('admin-loading').hidden=true;console.error('Admin profile lookup failed',me.error);return msg('admin-error',me.error?'تعذر قراءة ملف الحساب من قاعدة البيانات. البريد المسجل في الجلسة الحالية: '+activeEmail+'. سجّل الخروج ثم ادخل بالبريد mustaphaprof13@gmail.com.':'لا يوجد ملف مرتبط بالجلسة الحالية ('+activeEmail+'). سجّل الخروج ثم ادخل بالبريد mustaphaprof13@gmail.com.');}profileId=me.data.id;
 const p=await db.rpc('admin_has_permission',{permission_code:'admin.dashboard.read'});$('admin-loading').hidden=true;
 if(p.error||p.data!==true)return msg('admin-error','لا تملك صلاحية فتح لوحة الإدارة. يجب منح حسابك دوراً مناسباً من قناة إدارية موثوقة.');
 $('admin-content').hidden=false;await load();
}
async function load(){
 const [u,q,c,s,a]=await Promise.all([
 db.from('users').select('id,display_name,email,status,created_at').order('created_at',{ascending:false}).limit(200),
 db.from('qari_profiles').select('user_id,verification_status,verified_at').limit(200),
 db.from('qari_credentials').select('id,qari_user_id,credential_title,issuer,scope_description,verification_status,created_at').order('created_at',{ascending:false}).limit(200),
 db.from('student_profiles').select('user_id').limit(500),
 db.from('teacher_student_assignments').select('id,teacher_user_id,student_user_id,starts_at,ends_at,revoked_at').order('starts_at',{ascending:false}).limit(100)]);
 for(const [r,n] of [[u,'الحسابات'],[q,'ملفات المقرئين'],[c,'المؤهلات'],[s,'الطلاب'],[a,'الإسنادات']])if(r.error)return msg('admin-error','تعذر تحميل '+n+'.');
 users=u.data||[];qariProfiles=q.data||[];credentials=c.data||[];students=s.data||[];assignments=a.data||[];
 $('stat-users').textContent=users.length;$('stat-qari').textContent=qariProfiles.length;$('stat-pending').textContent=credentials.filter(x=>x.verification_status==='pending').length;
 renderCredentials();renderUsers();renderAssignments();populateSelects();
}
function renderCredentials(){
 const root=$('credentials-list');root.replaceChildren();if(!credentials.length)return empty('credentials-list','لا توجد مؤهلات مقدمة للمراجعة بعد.');
 credentials.forEach(c=>{const card=document.createElement('article');card.className='admin-item';const u=users.find(x=>x.id===c.qari_user_id);el(card,'strong',u?.display_name||'مقرئ غير معروف');el(card,'small',c.credential_title+' · '+(c.issuer||'جهة الإصدار غير محددة'));el(card,'small',c.scope_description);el(card,'small','الحالة: '+c.verification_status);
 if(c.verification_status==='pending'){const yes=el(card,'button','اعتماد المؤهل','primary');yes.type='button';yes.onclick=()=>verify(c,true);const no=el(card,'button','رفض المؤهل');no.type='button';no.onclick=()=>verify(c,false);}root.appendChild(card);});
}
async function verify(c,ok){
 if(!confirm(ok?'تأكيد اعتماد المؤهل بعد التحقق من المستندات؟':'تأكيد رفض المؤهل؟'))return;
 const now=new Date().toISOString(),status=ok?'verified':'rejected';
 const r=await db.from('qari_credentials').update({verification_status:status,verified_by:profileId,verified_at:now}).eq('id',c.id);
 if(r.error)return msg('admin-error','تعذر تحديث المؤهل. تحقق من الصلاحيات.');
 const others=credentials.some(x=>x.qari_user_id===c.qari_user_id&&x.id!==c.id&&x.verification_status==='pending');
 if(ok&&!others){const p=await db.from('qari_profiles').update({verification_status:'verified',verified_by:profileId,verified_at:now}).eq('user_id',c.qari_user_id);if(p.error)return msg('admin-error','تم تحديث المؤهل لكن تعذر تحديث ملف المقرئ.');}
 if(!ok){const p=await db.from('qari_profiles').update({verification_status:'rejected',verified_by:profileId,verified_at:now}).eq('user_id',c.qari_user_id);if(p.error)return msg('admin-error','تم رفض المؤهل لكن تعذر تحديث ملف المقرئ.');}
 msg('admin-success','تم حفظ قرار المراجعة.');await load();
}
function renderUsers(){const root=$('users-list');root.replaceChildren();if(!users.length)return empty('users-list','لا توجد حسابات مسجلة.');users.slice(0,100).forEach(u=>{const c=document.createElement('article');c.className='admin-item';el(c,'strong',u.display_name);el(c,'small',u.email||'لا يوجد بريد');el(c,'small','الحالة: '+u.status+' · '+new Date(u.created_at).toLocaleDateString('ar'));root.appendChild(c);});}
function renderAssignments(){const root=$('assignments-list');root.replaceChildren();if(!assignments.length)return empty('assignments-list','لا توجد إسنادات مسجلة.');assignments.forEach(a=>{const c=document.createElement('article');c.className='admin-item';const q=users.find(x=>x.id===a.teacher_user_id),s=users.find(x=>x.id===a.student_user_id);el(c,'strong',(q?.display_name||'مقرئ')+' ← '+(s?.display_name||'طالب'));el(c,'small',a.revoked_at?'منتهٍ':a.ends_at&&new Date(a.ends_at)<new Date()?'انتهى':'نشط');if(!a.revoked_at){const b=el(c,'button','إنهاء الإسناد');b.type='button';b.onclick=()=>revoke(a);}root.appendChild(c);});}
function populateSelects(){const s=$('assignment-student'),q=$('assignment-qari');s.replaceChildren();q.replaceChildren();el(s,'option','اختر الطالب').value='';el(q,'option','اختر المقرئ').value='';students.forEach(x=>{const u=users.find(y=>y.id===x.user_id);if(u)el(s,'option',u.display_name).value=x.user_id;});qariProfiles.filter(x=>x.verification_status==='verified').forEach(x=>{const u=users.find(y=>y.id===x.user_id);if(u)el(q,'option',u.display_name).value=x.user_id;});}
$('assignment-form').addEventListener('submit',async e=>{e.preventDefault();const student=$('assignment-student').value,qari=$('assignment-qari').value;if(!student||!qari)return;const b=e.currentTarget.querySelector('button');b.disabled=true;$('assignment-status').textContent='جارٍ إنشاء الإسناد…';const r=await db.from('teacher_student_assignments').insert({teacher_user_id:qari,student_user_id:student,assigned_by:profileId});b.disabled=false;if(r.error){$('assignment-status').textContent='تعذر إنشاء الإسناد؛ تحقق من الصلاحيات أو وجود إسناد نشط.';return;}$('assignment-status').textContent='تم إنشاء الإسناد.';await load();});
async function revoke(a){if(!confirm('إنهاء ارتباط الطالب بالمقرئ؟'))return;const r=await db.from('teacher_student_assignments').update({revoked_at:new Date().toISOString()}).eq('id',a.id);if(r.error)return msg('admin-error','تعذر إنهاء الإسناد.');msg('admin-success','تم إنهاء الإسناد.');await load();}
$('year').textContent=new Date().getFullYear();window.addEventListener('load',init,{once:true});
})();