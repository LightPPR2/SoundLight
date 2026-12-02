import re
import shutil
import sys
from pathlib import Path

app = Path("android/app")

# 1) build.gradle.kts
g = app / "build.gradle.kts"
if not g.exists():
    sys.exit("ERRO: android/app/build.gradle.kts nao encontrado")
s = g.read_text()

s, n = re.subn(r"minSdk\s*=\s*[^\n]+", "minSdk = 24", s)
if n == 0:
    sys.exit("ERRO: minSdk nao encontrado no build.gradle.kts")

if "useLegacyPackaging" not in s:
    s, n = re.subn(
        r"android\s*\{",
        "android {\n    packaging {\n        jniLibs {\n            useLegacyPackaging = true\n        }\n    }",
        s,
        count=1,
    )
    if n == 0:
        sys.exit("ERRO: bloco android {} nao encontrado")

if "youtubedl-android" not in s:
    s += (
        "\ndependencies {\n"
        '    implementation("io.github.junkfood02.youtubedl-android:library:0.17.2")\n'
        '    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:0.17.2")\n'
        "}\n"
    )
g.write_text(s)

# 2) Manifest: activity principal passa a ser a MainActivity do overlay
m = app / "src/main/AndroidManifest.xml"
t = m.read_text()
t, n = re.subn(r'(<activity\b[^>]*?android:name=")[^"]+(")', r"\1.MainActivity\2", t, count=1)
if n == 0:
    sys.exit("ERRO: <activity> nao encontrada no AndroidManifest.xml")
m.write_text(t)

# 3) Copia o MainActivity.kt
dest = app / "src/main/kotlin/com/soundlight/soundlight"
dest.mkdir(parents=True, exist_ok=True)
shutil.copy("android_overlay/MainActivity.kt", dest / "MainActivity.kt")

print("patch_android OK")
