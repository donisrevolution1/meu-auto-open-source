"""Ajusta o projeto Android gerado pelo `flutter create` para o Meu Auto.

Executado no GitHub Actions depois de `flutter create --platforms android .`.
Idempotente: pode rodar mais de uma vez.
"""
import pathlib
import re
import shutil
import sys

root = pathlib.Path(__file__).resolve().parent.parent  # pasta app/
android = root / "android"
app_dir = android / "app"
APP_ID = "com.adonias.meuauto"


def fail(msg):
    print("ERRO:", msg)
    sys.exit(1)


# ------------------------------------------------------------ build.gradle(.kts)
gradle = app_dir / "build.gradle.kts"
if not gradle.exists():
    fail("android/app/build.gradle.kts não encontrado")
g = gradle.read_text(encoding="utf-8")

if "keystoreProperties" not in g:
    g = (
        "import java.util.Properties\nimport java.io.FileInputStream\n\n"
        + g
    )
    g = g.replace(
        "android {",
        'val keystoreProperties = Properties()\n'
        'val keystoreFile = rootProject.file("../android_extra/keystore/key.properties")\n'
        "if (keystoreFile.exists()) keystoreProperties.load(FileInputStream(keystoreFile))\n\n"
        "android {",
        1,
    )

g = re.sub(r'applicationId = "[^"]+"', f'applicationId = "{APP_ID}"', g)
g = re.sub(r"minSdk = [^\n]+", "minSdk = 23", g)
g = re.sub(r"compileSdk = [^\n]+", "compileSdk = 37", g)

if "isCoreLibraryDesugaringEnabled" not in g:
    g = re.sub(r"compileOptions \{", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", g, count=1)

# Assinatura fixa: cria a configuração "release" logo no início do bloco android {}
# e, no FIM do arquivo, força o build de release a usá-la (vale mais que qualquer
# configuração do modelo do Flutter, que muda de versão para versão).
SIGNING_BLOCK = """android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
            storeType = keystoreProperties["storeType"] as String
        }
    }
"""
if 'create("release")' not in g:
    g = g.replace("android {", SIGNING_BLOCK, 1)
g = re.sub(r'\n\s*signingConfig = signingConfigs\.getByName\("debug"\)', "", g)
if "MEU_AUTO_RELEASE_SIGNING" not in g:
    g += (
        "\n// MEU_AUTO_RELEASE_SIGNING\n"
        'android.buildTypes.getByName("release").signingConfig = android.signingConfigs.getByName("release")\n'
    )

if "desugar_jdk_libs" not in g:
    g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")\n}\n'

gradle.write_text(g, encoding="utf-8")

# ---------------------------------------------------------------- Manifest
manifest = app_dir / "src/main/AndroidManifest.xml"
m = manifest.read_text(encoding="utf-8")
m = re.sub(r'android:label="[^"]*"', 'android:label="Meu Auto"', m, count=1)

perms = [
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.VIBRATE",
]
for p in perms:
    if p not in m:
        m = m.replace("<application", f'<uses-permission android:name="{p}"/>\n    <application', 1)

if "ScheduledNotificationReceiver" not in m:
    receivers = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
    m = m.replace("</application>", receivers + "    </application>", 1)

if "android.intent.action.DIAL" not in m:
    queries = """
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
"""
    if "<queries>" in m:
        m = m.replace("<queries>", "<queries>" + queries, 1)
    else:
        m = m.replace("</manifest>", "    <queries>" + queries + "    </queries>\n</manifest>", 1)

manifest.write_text(m, encoding="utf-8")

# ------------------------------------------------------- ícone de notificação
res_src = root / "android_extra/res"
res_dst = app_dir / "src/main/res"
for f in res_src.rglob("*"):
    if f.is_file():
        dest = res_dst / f.relative_to(res_src)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(f, dest)

print("=== build.gradle.kts ===")
print(gradle.read_text(encoding="utf-8"))
print("=== AndroidManifest.xml ===")
print(manifest.read_text(encoding="utf-8"))
