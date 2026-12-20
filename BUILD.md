# BUILD
Ver detalle completo en `portmaster/COMO-SE-HIZO.md` y `android/COMO-SE-HIZO.md`.
- PortMaster: cross aarch64, Anura + gl4es sobre GLES2, launcher Frogatto.sh, toolchain-aarch64.cmake, shim glibc-compat.c, validate-shaders.py.
- Android: NDK arm64-v8a, SDL2+GLES3, shim GLEW→GLES, CMakeLists.txt + android_bootstrap, build-apk.sh, APK manual firmado debug, datos en assets/game.zip con extracción primer arranque.
