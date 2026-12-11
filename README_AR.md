# خلية سكواد موبايل — نسخة Godot 4.3 (نموذج أولي 0.1)

**لم تُبنَ ولم تُختبر بعد.** أول تشغيل لخط البناء قد يُظهر أخطاء؛ أرسلها لي وأصلحها.

## الملفات (كلها في مجلد واحد بلا مجلدات فرعية)
project.godot, main.tscn, export_presets.cfg, wind.gdshader,
main.gd, world.gd, player.gd, bot.gd, weapons.gd, settings.gd, loc.gd, ctl.gd, fx.gd, sfx.gd
+ ملف البناء: `.github/workflows/build.yml` (يُنشأ من الواجهة، انظر الخطوات)

## الرفع من الجوال (بدون كمبيوتر)
1. افتح github.com من متصفح الجوال، أنشئ حساباً ومستودعاً جديداً (New repository) باسم khliya-squad.
2. فك ضغط الملف (ZArchiver). ثم في المستودع: Add file ← Upload files، واختر **كل الملفات** (حدد الكل داخل المجلد) وارفعها، ثم Commit.
3. لإنشاء ملف البناء: Add file ← Create new file، في خانة الاسم اكتب بالضبط: `.github/workflows/build.yml` والصق محتوى ملف build.yml الموجود في الحزمة، ثم Commit.
4. تبويب Actions ← Build Android APK ← Run workflow. بعد الانتهاء (5-10 دقائق) افتح التشغيل ونزّل Artifact باسم KhliyaSquadMobile-APK، فك ضغطه وثبّت ملف .apk.

## المتوفر
- FPS بتحكم لمس، 7 أسلحة، مدينة كبيرة (وسط مدينة/أحياء/صحراء/حدائق/قاعدة عسكرية/نهر وجسور/غابات/جبال)، Bots، موت Ragdoll.
- جرافيك: ظلال شمس، دورة ليل/نهار (نوافذ مضيئة ليلاً)، سماء وضباب، عشب وأشجار تتمايل بالرياح (بدون صوت)، تظليل Filmic، توهج في HIGH+.
- جودة LOW/MEDIUM/HIGH/ULTRA + AUTO، 8 لغات (العربية بوصل الحروف تلقائي من Godot)، 32 و64 بت.
## غير موجود
مركبات، متجر/سوق/مخزون/كراج/تخصيص، أونلاين (يحتاج سيرفر)، داخل المباني.
