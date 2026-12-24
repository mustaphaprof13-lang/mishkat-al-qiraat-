# نموذج البيانات القرائية — تحديث المرحلة العاشرة

يرتبط هذا النموذج بمخطط PostgreSQL في `db/migrations/001_initial_schema.sql`.

## فصل المجالات
- **الهوية:** users وroles وpermissions وuser_roles.
- **التعليم والتلقي:** student_profiles وqari_profiles وteacher_student_assignments وcourses وlessons وmajalis وrecitation_sessions.
- **الصوت:** consents وaudio_submissions وfeedback.
- **المحتوى القرائي:** qiraat_imams وqiraat_narrators وtransmission_paths وreading_rules.
- **المراجع والاعتماد:** sources وcitations وcontent_reviews وcontent_versions.
- **التدقيق:** audit_events.

## قواعد لا يجوز تجاوزها
- وجود سجل إمام أو راوٍ أو طريق لا يعني اعتماد بياناته.
- لا تنشأ علاقة طريق أو وجه بالاستنتاج الآلي.
- لا تنشر مادة إلا بعد قرار علمي موثق وحالة معتمدة.
- تسجيل الإجازة يوثق إقرار المقرئ بعد التلقي، ولا ينشئه النظام تلقائياً.
- التسجيلات خاصة، والموافقة على التسجيل منفصلة عن الموافقة على استخدامه في تدريب النماذج.
- يلزم تقييد وصول المقرئ بسجلات الطلاب المسندين إليه.

## ملاحظة
هذا نموذج أولي يحتاج مراجعة لجنة علمية ومهندس قواعد بيانات ومختص أمن قبل اعتماده إنتاجياً.
