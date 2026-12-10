# CountMarble ERP — نظام حسابات وفواتير الرخام المتكامل

مشروع تجاري متكامل مبني بـ **Flutter** و**Supabase** و**Vercel**، يُخرج 3 نسخ حقيقية من نواة واحدة مع استقلالية تامة في تصميم الكمبيوتر عن الهاتف:
- **نسخة كمبيوتر أصلية (`Windows .exe`)**
- **تطبيق أندرويد حقيقي (`Android .apk`)**
- **ويب أب للأيفون (`Flutter Web PWA` على Vercel)**

## خطوات التشغيل السريع

### 1. تهيئة قاعدة البيانات المؤمّنة على Supabase
افتح **SQL Editor** في مشروعك `https://tzhxoutkaaeluewrazri.supabase.co` وشغّل الملفات بالترتيب:
1. `supabase/01_schema_and_encryption.sql` (الجداول + تشفير `pgcrypto` AES-256 + قيد الـ 10 أجهزة + منع تعديل سجل التدقيق)
2. `supabase/02_rls_security_policies.sql` (سياسات العزل الكامل لكل شركة `Multi-Tenant RLS`)
3. `supabase/03_rpc_atomic_transactions.sql` (معاملة حفظ الفاتورة وكشف الحساب الذرية الآمنة للمزامنة أوفلاين)

أنشئ Bucket خاص في **Supabase Storage** باسم `encrypted-backups` لحفظ النسخ الاحتياطية السحابية المشفرة.

### 2. بورتال توليد مفاتيح التفعيل (سري ومحلي فقط)
- افتح `keygen_portal/CountMarble_Keygen_Local.html` محلياً على جهازك الخاص فقط بدون إنترنت.
- **تنبيه أمني:** مجلد `keygen_portal/` مضاف تلقائياً في `.gitignore` لمنع رفعه على GitHub نهائياً. المفتاح العام فقط مضمّن داخل التطبيق للتحقق بتوقيع `Ed25519`.

### 3. الرفع على GitHub والنشر على Vercel
```bash
git init
git remote add origin https://github.com/emontal303-rgb/CountMarble.git
git add .
git commit -m "Initial CountMarble v1.0 Commercial Release"
git push -u origin main
```
اربط المستودع على **Vercel** وسيقرأ ملف `vercel.json` تلقائياً لنشر ويب أب الأيفون.

### 4. بناء النسخ التجارية المشوّشة (`.exe` و `.apk` و `Web`)
```powershell
./scripts/build_all.ps1 -SupabaseAnonKey "YOUR_SUPABASE_ANON_KEY"
```
