#pragma once

#include <string>
#include <vector>

/* Arranque Android de Anura, llamado desde main() antes de tocar
 * ningún fichero (el motor lee todo relativo al cwd).
 *
 * Hace, en orden:
 *  1. SDL_HINT_ANDROID_TRAP_BACK_BUTTON=1 para que el botón atrás
 *     llegue como SDLK_AC_BACK (input.cpp lo traduce a Escape =
 *     menú/pausa) en vez de cerrar la Activity.
 *  2. chdir al directorio del juego. Orden de búsqueda:
 *       a. frogatto_set_game_dir() si Java lo llamó vía JNI,
 *       b. variable de entorno FROGATTO_GAME_DIR,
 *       c. <externalFilesDir>/game si contiene modules/,
 *       d. <externalFilesDir> si contiene modules/,
 *       e. <filesDir>/game, f. <filesDir>.
 *     externalFilesDir = SDL_AndroidGetExternalStoragePath(),
 *     filesDir = SDL_AndroidGetInternalStoragePath().
 *  3. Idioma: FROGATTO_LANG si está; si no, LANG=es_ES.UTF-8 solo si
 *     ni LANG ni LC_ALL vienen puestos (Java puede poner el locale
 *     real del sistema y eso gana).
 *  4. Argumentos por defecto (delante de los de Java, para que Java
 *     gane): --no-compiled --textures32 --autopause --fullscreen
 *     --no-tests, cada uno solo si no viene ya él o su contrario.
 *  5. FROGATTO_ARGS (separados por espacios, comillas simples/dobles
 *     respetadas) se añade al final: gana sobre todo lo demás, útil
 *     para depurar sin recompilar el APK.
 *
 * argv es el vector de argumentos sin argv[0]; se modifica in situ.
 */
void anura_android_bootstrap(std::vector<std::string>& argv);

/* Para la parte Java: fijar el directorio del juego antes de que
 * SDLActivity arranque el hilo nativo. Se puede llamar desde un
 * método native propio con un wrapper JNI de una línea, p. ej.:
 *   extern "C" JNIEXPORT void JNICALL
 *   Java_<paquete>_GameActivity_nativeSetGameDir(JNIEnv* env, jobject, jstring dir) {
 *       const char* s = env->GetStringUTFChars(dir, nullptr);
 *       frogatto_set_game_dir(s);
 *       env->ReleaseStringUTFChars(dir, s);
 *   }
 * Sin esto, el orden de búsqueda por SDL_AndroidGet*StoragePath()
 * ya cubre el layout <externalFilesDir>/game del análisis. */
extern "C" void frogatto_set_game_dir(const char* path);
