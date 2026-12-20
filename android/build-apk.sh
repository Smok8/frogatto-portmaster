#!/usr/bin/env bash
# build-apk.sh — APK de Frogatto sin Gradle: javac + d8 + aapt2 + zipalign
# + apksigner (firma debug). Reproducible con el toolchain del spike
# (../toolchain/env.sh: JDK17, SDK34, build-tools 34, NDK r27d); no usa
# red ni sdkmanager/Gradle.
#
# Entradas:
#   ../native/build/libmain.so        motor Anura (frente nativo)
#   ../deps/lib/libSDL2.so            SDL2 2.32.10 arm64
#   ../deps/lib/libSDL2_image.so      SDL2_image 2.8.8 arm64
#   ../deps/sdl2-java/                fuentes Java de SDLActivity
#   ../touch-controls/src/main/java/  overlay tactil
#   ../../portmaster-frogatto/package/frogatto/{data,images,modules}
#                                     datos del juego -> assets/game.zip
# Salida: build/frogatto-<version>.apk (firmado debug, instalable)
#
# Uso:
#   ./build-apk.sh                  build normal (exige libmain.so real)
#   ./build-apk.sh --dummy-libmain  prueba del pipeline sin motor: compila
#                                   un libmain.so de pega (SDL_main que
#                                   devuelve 0) y el APK sale marcado
#                                   -DUMMY en el nombre. NO es el juego.
#   ./build-apk.sh --reuse-game-zip reutiliza build/assets/game.zip si ya
#                                   existe (iterar Java sin rezipear 580 MB)
# Variables: VERSION_CODE (1), VERSION_NAME (0.1-spike), GAME_SRC (ruta al
# paquete PortMaster), LIBMAIN (ruta alternativa a libmain.so).
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$APP_DIR/.." && pwd)"
cd "$APP_DIR"

DUMMY=0
REUSE_GAME_ZIP=0
for arg in "$@"; do
    case "$arg" in
        --dummy-libmain) DUMMY=1 ;;
        --reuse-game-zip) REUSE_GAME_ZIP=1 ;;
        -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
        *) echo "opcion desconocida: $arg (ver --help)" >&2; exit 2 ;;
    esac
done

VERSION_CODE="${VERSION_CODE:-1}"
VERSION_NAME="${VERSION_NAME:-0.1-spike}"
GAME_SRC="${GAME_SRC:-$ROOT_DIR/../portmaster-frogatto/package/frogatto}"
LIBMAIN="${LIBMAIN:-$ROOT_DIR/native/build/libmain.so}"
BUILD="$APP_DIR/build"
ASSETS="$BUILD/assets"

# Toolchain del spike (JDK17/SDK34/NDK r27d), sin tocar el sistema.
if [ -f "$ROOT_DIR/toolchain/env.sh" ]; then
    # shellcheck disable=SC1091
    . "$ROOT_DIR/toolchain/env.sh"
fi
: "${JAVA_HOME:?falta JAVA_HOME (toolchain/env.sh)}"
: "${ANDROID_HOME:?falta ANDROID_HOME (toolchain/env.sh)}"
ANDROID_JAR="$ANDROID_HOME/platforms/android-34/android.jar"
BUILD_TOOLS="$ANDROID_HOME/build-tools/34.0.0"
for tool in javac keytool python3; do
    command -v "$tool" >/dev/null || { echo "falta $tool en PATH" >&2; exit 1; }
done
for tool in aapt2 d8 zipalign apksigner; do
    [ -x "$BUILD_TOOLS/$tool" ] || { echo "falta $BUILD_TOOLS/$tool" >&2; exit 1; }
done
[ -f "$ANDROID_JAR" ] || { echo "falta $ANDROID_JAR" >&2; exit 1; }

mkdir -p "$BUILD" "$ASSETS" "$BUILD/dex" "$BUILD/classes"

# ---------------------------------------------------------------- libmain
if [ "$DUMMY" = 1 ]; then
    echo "=================================================================="
    echo "AVISO: --dummy-libmain: libmain.so DE PEGA (SDL_main devuelve 0)."
    echo "El APK resultante prueba el pipeline, NO contiene el juego."
    echo "=================================================================="
    mkdir -p "$BUILD/dummy"
    cat > "$BUILD/dummy/dummy_main.c" <<'EOF'
/* libmain de pega para probar el pipeline APK sin el motor.
 * SDLActivity lo carga y llama SDL_main, que sale al instante. */
#include <android/log.h>
int SDL_main(int argc, char *argv[]) {
    (void)argc; (void)argv;
    __android_log_print(ANDROID_LOG_WARN, "FrogattoDummy",
                        "libmain DUMMY: esto no es el juego");
    return 0;
}
EOF
    NDK_CLANG="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"
    [ -x "$NDK_CLANG" ] || { echo "falta clang del NDK: $NDK_CLANG" >&2; exit 1; }
    "$NDK_CLANG" -shared -fPIC -O2 \
        -Wl,-z,max-page-size=16384 -Wl,-soname,libmain.so \
        -o "$BUILD/dummy/libmain.so" "$BUILD/dummy/dummy_main.c" -llog
    LIBMAIN="$BUILD/dummy/libmain.so"
elif [ ! -f "$LIBMAIN" ]; then
    echo "ERROR: no existe $LIBMAIN" >&2
    echo "Compila primero el frente nativo (../native) o prueba el" >&2
    echo "pipeline con: ./build-apk.sh --dummy-libmain" >&2
    exit 1
fi

for so in "$LIBMAIN" "$ROOT_DIR/deps/lib/libSDL2.so" "$ROOT_DIR/deps/lib/libSDL2_image.so"; do
    [ -f "$so" ] || { echo "falta $so" >&2; exit 1; }
    # ELF AArch64: e_machine (offset 18, LE) == 183.
    python3 - "$so" <<'EOF'
import struct, sys
with open(sys.argv[1], "rb") as f:
    head = f.read(20)
if head[:4] != b"\x7fELF" or struct.unpack("<H", head[18:20])[0] != 183:
    sys.exit(f"{sys.argv[1]} no es ELF AArch64")
EOF
done
echo "libmain: $LIBMAIN"

# ------------------------------------------------------------- game.zip
# Datos del juego segun ANALISIS-ANURA-ANDROID.md §9: data/ + images/ +
# modules/ (+ licencias). SIN master-config.cfg (duplicaria --module;
# los argumentos van por getArguments()), sin binarios Linux, sin
# libs.aarch64/gl4es.aarch64/conf/, sin cover/screenshot, sin logs.
# Dentro del zip, ogg/png/jpg van STORED (ya comprimidos) y el resto
# DEFLATED (wav/svg/cfg comprimen bien). Fechas fijas: zip reproducible.
if [ "$REUSE_GAME_ZIP" = 1 ] && [ -f "$ASSETS/game.zip" ] && [ -f "$ASSETS/data-version.txt" ]; then
    echo "game.zip: reutilizado (--reuse-game-zip)"
else
    [ -d "$GAME_SRC/data" ] && [ -d "$GAME_SRC/modules/frogatto4" ] || {
        echo "GAME_SRC no parece el paquete PortMaster: $GAME_SRC" >&2; exit 1; }
    echo "game.zip: empaquetando desde $GAME_SRC (puede tardar)..."
    GAME_SRC="$GAME_SRC" DEPS_DIR="$ROOT_DIR/deps" ASSETS="$ASSETS" python3 - <<'EOF'
import hashlib, os, zipfile

src = os.environ["GAME_SRC"]
deps = os.environ["DEPS_DIR"]
assets = os.environ["ASSETS"]
out_zip = os.path.join(assets, "game.zip")
FIXED_DATE = (2026, 1, 1, 0, 0, 0)
STORED_EXT = {".ogg", ".png", ".jpg", ".jpeg", ".webp"}
EXCLUDE_NAMES = {"master-config.cfg", ".DS_Store"}
EXCLUDE_SUFFIX = (".log", ".aarch64")

entries = []  # (ruta_en_disco, nombre_en_zip)
for top in ("data", "images", "modules"):
    for dirpath, dirnames, filenames in os.walk(os.path.join(src, top)):
        dirnames[:] = sorted(d for d in dirnames
                             if d not in (".frogatto4", "conf", "__MACOSX"))
        for name in sorted(filenames):
            if name in EXCLUDE_NAMES or name.endswith(EXCLUDE_SUFFIX):
                continue
            full = os.path.join(dirpath, name)
            if os.path.islink(full):
                continue
            entries.append((full, os.path.relpath(full, src)))
# Licencias: las del juego + las de las deps Android (atribucion).
for name in ("ATTRIBUTION.txt", "LICENSE-anura.txt", "LICENSE-frogatto.txt"):
    full = os.path.join(src, "licenses", name)
    if os.path.isfile(full):
        entries.append((full, os.path.join("licenses", name)))
lic_dir = os.path.join(deps, "licenses")
if os.path.isdir(lic_dir):
    for name in sorted(os.listdir(lic_dir)):
        full = os.path.join(lic_dir, name)
        if os.path.isfile(full):
            entries.append((full, os.path.join("licenses", "deps", name)))

entries.sort(key=lambda e: e[1])
total = 0
with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED,
                     compresslevel=6) as zf:
    for full, arc in entries:
        ext = os.path.splitext(arc)[1].lower()
        info = zipfile.ZipInfo(arc, date_time=FIXED_DATE)
        info.compress_type = (zipfile.ZIP_STORED if ext in STORED_EXT
                              else zipfile.ZIP_DEFLATED)
        info.external_attr = 0o644 << 16
        with open(full, "rb") as f:
            data = f.read()
        total += len(data)
        zf.writestr(info, data)

digest = hashlib.sha256()
with open(out_zip, "rb") as f:
    for chunk in iter(lambda: f.read(1024 * 1024), b""):
        digest.update(chunk)
with open(os.path.join(assets, "data-version.txt"), "w") as f:
    f.write(digest.hexdigest() + "\n" + str(total) + "\n")
print(f"game.zip: {len(entries)} ficheros, {total} bytes sin comprimir, "
      f"{os.path.getsize(out_zip)} en el zip, sha256={digest.hexdigest()}")
EOF
fi

# ------------------------------------------------------------ recursos
echo "aapt2: compilando recursos y enlazando APK base..."
"$BUILD_TOOLS/aapt2" compile --dir res -o "$BUILD/res.zip"
# -0 zip: game.zip ya viene comprimido por dentro; no comprimir dos veces
# (ademas AssetManager lo sirve tal cual).
"$BUILD_TOOLS/aapt2" link \
    -o "$BUILD/unsigned.apk" \
    -I "$ANDROID_JAR" \
    --manifest AndroidManifest.xml \
    -A "$ASSETS" \
    "$BUILD/res.zip" \
    --min-sdk-version 24 \
    --target-sdk-version 34 \
    --version-code "$VERSION_CODE" \
    --version-name "$VERSION_NAME" \
    -0 zip

# ----------------------------------------------------------------- Java
echo "javac: app + SDLActivity (deps/sdl2-java) + touch-controls..."
rm -rf "$BUILD/classes" && mkdir -p "$BUILD/classes"
find src/main/java "$ROOT_DIR/deps/sdl2-java" \
     "$ROOT_DIR/touch-controls/src/main/java" -name '*.java' > "$BUILD/sources.txt"
# Sin -bootclasspath: con android.jar ahi, javac no encuentra
# LambdaMetafactory y las lambdas no compilan. -cp basta; d8 desugarea.
javac -encoding UTF-8 -source 11 -target 11 -cp "$ANDROID_JAR" \
    -d "$BUILD/classes" @"$BUILD/sources.txt"

echo "d8: dex (min-api 24)..."
rm -rf "$BUILD/dex" && mkdir -p "$BUILD/dex"
find "$BUILD/classes" -name '*.class' > "$BUILD/classes.txt"
"$BUILD_TOOLS/d8" --lib "$ANDROID_JAR" --min-api 24 \
    --output "$BUILD/dex" @"$BUILD/classes.txt"

# ------------------------------------------------- dex + .so dentro del APK
echo "empaquetando classes.dex + lib/arm64-v8a/*.so..."
LIBMAIN="$LIBMAIN" DEPS_LIB="$ROOT_DIR/deps/lib" BUILD="$BUILD" python3 - <<'EOF'
import os, zipfile

build = os.environ["BUILD"]
apk = os.path.join(build, "unsigned.apk")
FIXED_DATE = (2026, 1, 1, 0, 0, 0)
items = [
    (os.path.join(build, "dex", "classes.dex"), "classes.dex",
     zipfile.ZIP_DEFLATED),
    (os.path.join(os.environ["DEPS_LIB"], "libSDL2.so"),
     "lib/arm64-v8a/libSDL2.so", zipfile.ZIP_STORED),
    (os.path.join(os.environ["DEPS_LIB"], "libSDL2_image.so"),
     "lib/arm64-v8a/libSDL2_image.so", zipfile.ZIP_STORED),
    (os.environ["LIBMAIN"], "lib/arm64-v8a/libmain.so", zipfile.ZIP_STORED),
]
with zipfile.ZipFile(apk, "a") as zf:
    existing = set(zf.namelist())
    for full, arc, method in items:
        if arc in existing:
            raise SystemExit(f"{arc} ya existe en el APK base")
        info = zipfile.ZipInfo(arc, date_time=FIXED_DATE)
        info.compress_type = method
        info.external_attr = 0o755 << 16
        with open(full, "rb") as f:
            zf.writestr(info, f.read())
        print(f"  {arc} ({os.path.getsize(full)} bytes)")
EOF

# ------------------------------------------------------- zipalign + firma
echo "zipalign + apksigner (debug)..."
"$BUILD_TOOLS/zipalign" -f -p 4 "$BUILD/unsigned.apk" "$BUILD/aligned.apk"

KEYSTORE="$BUILD/debug.keystore"
if [ ! -f "$KEYSTORE" ]; then
    keytool -genkeypair -keystore "$KEYSTORE" -storepass android \
        -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
        -validity 10000 -dname "CN=Android Debug,O=Frogatto Spike,C=ES" \
        >/dev/null 2>&1
    echo "keystore debug creado en $KEYSTORE (se reutiliza en cada build)"
fi

SUFFIX=""
[ "$DUMMY" = 1 ] && SUFFIX="-DUMMY"
OUT_APK="$BUILD/frogatto-$VERSION_NAME$SUFFIX.apk"
"$BUILD_TOOLS/apksigner" sign \
    --ks "$KEYSTORE" --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias androiddebugkey \
    --out "$OUT_APK" "$BUILD/aligned.apk"
"$BUILD_TOOLS/apksigner" verify --verbose "$OUT_APK" | awk "NR<=5"

echo "------------------------------------------------------------------"
"$BUILD_TOOLS/aapt2" dump badging "$OUT_APK" | awk "NR<=8"
ls -lh "$OUT_APK"
sha256sum "$OUT_APK"
if [ "$DUMMY" = 1 ]; then
    echo "AVISO: APK DUMMY (sin motor). Para el de verdad: compilar"
    echo "../native y ejecutar ./build-apk.sh sin --dummy-libmain."
fi
echo "Instalar: adb install -r $OUT_APK"
