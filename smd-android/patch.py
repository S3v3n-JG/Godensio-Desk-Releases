# Turns the decoded Godensio Desk Android app into the stand-alone Song Mastering Desk app.
import re, sys, os
d, ver = sys.argv[1], sys.argv[2]
code = int(''.join(f'{int(x):02d}' for x in ver.split('.')))   # 1.4.3 -> 10403
m = open(f'{d}/AndroidManifest.xml', encoding='utf8').read()
m = m.replace('android:authorities="com.godensio.desk.apk"', 'android:authorities="com.godensio.mastering.apk"')
m = m.replace('android:label="Godensio Desk"', 'android:label="Godensio Song Mastering"')
for cls in ['GdWidget', 'MailAlarm', 'BootReceiver', 'MailJob', 'MailWatch']:   # email, widget and start-at-boot parts are not in this app
    m, n = re.subn(r'<(receiver|service)\b[^>]*android:name="com\.godensio\.desk\.%s"[^>]*?(/>|>.*?</\1>)' % cls, '', m, flags=re.S)
    print('removed', cls, n)
m = re.sub(r'\s*<property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"[^>]*/>', '', m)
# Song Mastering needs no camera, location, alarms, start at boot, background service or app installs
for perm in ['CAMERA', 'ACCESS_COARSE_LOCATION', 'SCHEDULE_EXACT_ALARM', 'USE_EXACT_ALARM', 'USE_FULL_SCREEN_INTENT', 'RECEIVE_BOOT_COMPLETED', 'FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_SPECIAL_USE', 'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS', 'REQUEST_INSTALL_PACKAGES']:
    m, n = re.subn(r'\s*<uses-permission android:name="android\.permission\.%s"[^>]*/>' % perm, '', m); print('permission removed', perm, n)
m = re.sub(r'\s*<uses-feature android:name="android\.hardware\.(camera\.any|location)"[^>]*/>', '', m)
open(f'{d}/AndroidManifest.xml', 'w', encoding='utf8').write(m)
for root, _, fs in os.walk(f'{d}/res'):
    for f in fs:
        if f == 'strings.xml':
            p = os.path.join(root, f); s = open(p, encoding='utf8').read()
            s2 = re.sub(r'(<string name="[^"]+">)Godensio Desk(</string>)', r'\1Godensio Song Mastering\2', s)
            if s2 != s: open(p, 'w', encoding='utf8').write(s2); print('label in', p)
y = open(f'{d}/apktool.yml', encoding='utf8').read()
y = re.sub(r"versionCode: .*", f"versionCode: {code}", y); y = re.sub(r"versionName: .*", f"versionName: {ver}", y)
y = re.sub(r"renameManifestPackage: .*", "renameManifestPackage: com.godensio.mastering", y)
if 'renameManifestPackage' not in y: y += "\nrenameManifestPackage: com.godensio.mastering\n"
open(f'{d}/apktool.yml', 'w', encoding='utf8').write(y)
print(open(f'{d}/apktool.yml').read())
