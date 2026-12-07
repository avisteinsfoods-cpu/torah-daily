"""Copies the Android extras (widget, lock screen, reminder) into the generated
Flutter Android project. Run by the GitHub build after `flutter create`."""
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAIN = os.path.join(ROOT, 'android', 'app', 'src', 'main')
KT = os.path.join(MAIN, 'kotlin', 'com', 'avi', 'torah_daily')

os.makedirs(KT, exist_ok=True)
src_kt = os.path.join(ROOT, 'native', 'kotlin')
for f in os.listdir(src_kt):
    shutil.copy(os.path.join(src_kt, f), os.path.join(KT, f))

# remove a Java MainActivity if the template made one
java = os.path.join(MAIN, 'java', 'com', 'avi', 'torah_daily', 'MainActivity.java')
if os.path.exists(java):
    os.remove(java)

shutil.copytree(os.path.join(ROOT, 'native', 'res'), os.path.join(MAIN, 'res'), dirs_exist_ok=True)

path = os.path.join(MAIN, 'AndroidManifest.xml')
m = open(path, encoding='utf-8').read()
perms = ('    <uses-permission android:name="android.permission.INTERNET"/>\n'
         '    <uses-permission android:name="android.permission.SET_WALLPAPER"/>\n'
         '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
         '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n')
if 'SET_WALLPAPER' not in m:
    i = m.index('<application')
    m = m[:i] + perms + '    ' + m[i:]
receiver = ('        <receiver android:name=".ShabbatWidget" android:exported="false"'
            ' android:label="Torah Daily">\n'
            '            <intent-filter>\n'
            '                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>\n'
            '            </intent-filter>\n'
            '            <meta-data android:name="android.appwidget.provider"'
            ' android:resource="@xml/shabbat_widget_info"/>\n'
            '        </receiver>\n'
            '        <receiver android:name=".DailyReceiver" android:exported="true">\n'
            '            <intent-filter>\n'
            '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
            '            </intent-filter>\n'
            '        </receiver>\n')
if 'ShabbatWidget' not in m:
    i = m.index('</application>')
    m = m[:i] + receiver + '    ' + m[i:]
m = m.replace('android:label="torah_daily"', 'android:label="Torah Daily"')
open(path, 'w', encoding='utf-8').write(m)
print('Android extras applied')
