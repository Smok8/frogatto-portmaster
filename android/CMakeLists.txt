# libmain.so de Frogatto/Anura para Android (SDL2 + GLES nativo).
#
# Uso típico desde Gradle (externalNativeBuild) o a mano:
#   cmake -S native -B build-android \
#     -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 \
#     -DCMAKE_BUILD_TYPE=Release
#   cmake --build build-android -j
#
# Dependencias cross-compiladas en ../deps/prefix (include/ + lib/):
# SDL2, SDL2_image, Boost (filesystem/regex/system), Cairo, pixman,
# FreeType, libpng, ogg/vorbis/vorbisfile. Si ../deps/prefix no existe
# pero sí ../deps/include, se usa ../deps como prefijo.
# ImGui y GLM vendorizados en anura-src/buildsystem/.../build/src
# (los que ya usa el build de Linux/PortMaster); se pueden apuntar a
# otro sitio con -DIMGUI_DIR=... -DGLM_DIR=...
cmake_minimum_required(VERSION 3.19)
project(frogatto_android LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# --- Opciones -----------------------------------------------------------
set(ANURA_GLES_VERSION "3" CACHE STRING "Version de OpenGL ES: 3 (defecto) o 2")
set_property(CACHE ANURA_GLES_VERSION PROPERTY STRINGS 2 3)
option(FROGATTO_NO_IPC "Sin Boost.Interprocess (bionic no tiene shm_open/sem_open)" ON)

set(ANURA_SRC_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../anura-src" CACHE PATH
    "Arbol de Anura parcheado para Android")
set(DEPS_PREFIX "${CMAKE_CURRENT_SOURCE_DIR}/../deps/prefix" CACHE PATH
    "Prefijo con las dependencias cross-compiladas")
if(NOT EXISTS "${DEPS_PREFIX}/include" AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../deps/include")
    set(DEPS_PREFIX "${CMAKE_CURRENT_SOURCE_DIR}/../deps")
    message(STATUS "DEPS_PREFIX: usando ${DEPS_PREFIX} (no hay deps/prefix)")
endif()
set(IMGUI_DIR "${ANURA_SRC_DIR}/buildsystem/linux-dynamic/build/src/imgui" CACHE PATH "ImGui vendorizado")
set(GLM_DIR "${ANURA_SRC_DIR}/buildsystem/linux-dynamic/build/src/glm" CACHE PATH "GLM vendorizado")

if(NOT EXISTS "${ANURA_SRC_DIR}/src/main.cpp")
    message(FATAL_ERROR "No se encuentra Anura en ${ANURA_SRC_DIR} (falta src/main.cpp)")
endif()
if(NOT EXISTS "${IMGUI_DIR}/imgui.cpp")
    message(FATAL_ERROR "No se encuentra ImGui en ${IMGUI_DIR} (pasa -DIMGUI_DIR=...)")
endif()
if(NOT EXISTS "${GLM_DIR}/glm/glm.hpp")
    message(FATAL_ERROR "No se encuentra GLM en ${GLM_DIR} (pasa -DGLM_DIR=...)")
endif()
if(NOT EXISTS "${DEPS_PREFIX}/include")
    message(WARNING "Sin dependencias en ${DEPS_PREFIX}: el enlace fallara hasta que deps/ este listo")
endif()

# --- Fuentes ------------------------------------------------------------
file(GLOB ANURA_SOURCES
    "${ANURA_SRC_DIR}/src/*.cpp"
    "${ANURA_SRC_DIR}/src/hex/*.cpp"
    "${ANURA_SRC_DIR}/src/imgui_additions/*.cpp"
    "${ANURA_SRC_DIR}/src/kre/*.cpp"
    "${ANURA_SRC_DIR}/src/svg/*.cpp"
    "${ANURA_SRC_DIR}/src/tiled/*.cpp"
    "${ANURA_SRC_DIR}/src/treetree/*.cpp"
    "${ANURA_SRC_DIR}/src/xhtml/*.cpp"
)
# Excluidos en Android:
# - filesystem-android.cpp: resto del port antiguo con AAssetManager,
#   no compila (foreach.hpp inexistente) y duplicaria filesystem.cpp.
#   Los datos se extraen a un arbol real y se leen por rutas.
# - kre/FontSDL.cpp: unico usuario de SDL2_ttf; el motor usa el
#   provider "freetype". Fuera la dependencia entera.
list(REMOVE_ITEM ANURA_SOURCES
    "${ANURA_SRC_DIR}/src/filesystem-android.cpp"
    "${ANURA_SRC_DIR}/src/kre/FontSDL.cpp"
)

add_library(main SHARED
    ${ANURA_SOURCES}
    "${IMGUI_DIR}/imgui.cpp"
    "${IMGUI_DIR}/imgui_draw.cpp"
    "${IMGUI_DIR}/imgui_tables.cpp"
    "${IMGUI_DIR}/imgui_widgets.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/compat/gles_shim.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/android_bootstrap.cpp"
)

target_include_directories(main PRIVATE
    # El shim GL/glew.h tiene que ganar a cualquier GLEW del prefijo.
    "${CMAKE_CURRENT_SOURCE_DIR}/compat"
    "${CMAKE_CURRENT_SOURCE_DIR}"
    "${ANURA_SRC_DIR}/src"
    "${ANURA_SRC_DIR}/src/hex"
    "${ANURA_SRC_DIR}/src/imgui_additions"
    "${ANURA_SRC_DIR}/src/kre"
    "${ANURA_SRC_DIR}/src/svg"
    "${ANURA_SRC_DIR}/src/tiled"
    "${ANURA_SRC_DIR}/src/treetree"
    "${ANURA_SRC_DIR}/src/xhtml"
    "${IMGUI_DIR}"
    "${GLM_DIR}"
    "${DEPS_PREFIX}/include"
    "${DEPS_PREFIX}/include/freetype2"
)

target_compile_definitions(main PRIVATE
    # TOUCH_SCREEN=true en FFL, sin profiler por SIGPROF.
    MOBILE_BUILD=1
    ANURA_GLES_VERSION=${ANURA_GLES_VERSION}
    IMGUI_USER_CONFIG="${ANURA_SRC_DIR}/src/imgui_additions/imconfig_anura.h"
    IMGUI_DEFINE_MATH_OPERATORS
    GLM_ENABLE_EXPERIMENTAL
)
if(FROGATTO_NO_IPC)
    target_compile_definitions(main PRIVATE ANURA_NO_IPC=1)
endif()

target_compile_options(main PRIVATE
    -Wall
    -Wno-unused-parameter
    -Wno-unused-variable
    -Wno-sign-compare
    -Wno-unknown-warning-option
    # Motor viejo con mucho type-punning: sin strict aliasing.
    -fno-strict-aliasing
)
if(CMAKE_BUILD_TYPE MATCHES Release)
    target_compile_options(main PRIVATE -O3)
    target_compile_definitions(main PRIVATE NDEBUG)
endif()
# Sin LTO al principio: el Release de Anura mete LTO con flags
# fragiles; en PortMaster ya se evito.

# Alineacion de pagina 16 KB (Android 15+).
target_link_options(main PRIVATE -Wl,-z,max-page-size=16384)

# --- Dependencias -------------------------------------------------------
# Busca cada lib en el prefijo; si aun no esta (deps en curso), deja
# el nombre -lXXX y avisa, para que el configure no muera.
function(find_dep out_var name)
    # NO_CMAKE_FIND_ROOT_PATH: el toolchain Android restringe la
    # busqueda al sysroot y si no, no ve el prefijo de deps.
    find_library(${out_var} NAMES ${name}
        PATHS "${DEPS_PREFIX}/lib" NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH)
    if(NOT ${out_var})
        message(WARNING "Dependencia no encontrada en ${DEPS_PREFIX}/lib: ${name} (se enlazara como -l${name})")
        set(${out_var} ${name} PARENT_SCOPE)
    endif()
endfunction()

find_dep(SDL2_LIB SDL2)
find_dep(SDL2_IMAGE_LIB SDL2_image)
find_dep(BOOST_FILESYSTEM_LIB boost_filesystem)
find_dep(BOOST_REGEX_LIB boost_regex)
find_dep(BOOST_SYSTEM_LIB boost_system)
find_dep(BOOST_THREAD_LIB boost_thread)
find_dep(BOOST_DATE_TIME_LIB boost_date_time)
find_dep(BOOST_ATOMIC_LIB boost_atomic)
find_dep(Z_LIB z)
find_dep(CAIRO_LIB cairo)
find_dep(PIXMAN_LIB pixman-1)
find_dep(FREETYPE_LIB freetype)
find_dep(PNG_LIB png16)
if(PNG_LIB STREQUAL "png16")
    find_dep(PNG_LIB png)
endif()
find_dep(VORBISFILE_LIB vorbisfile)
find_dep(VORBIS_LIB vorbis)
find_dep(OGG_LIB ogg)
find_dep(JPEG_LIB jpeg)

if(ANURA_GLES_VERSION GREATER_EQUAL 3)
    set(GLES_LIB GLESv3)
else()
    set(GLES_LIB GLESv2)
endif()

# Estaticas dentro de libmain.so (grupo por dependencias circulares
# cairo/pixman/freetype/png). SDL2/SDL2_image pueden ser .so del
# proyecto SDL: en ese caso getLibraries() = {SDL2, SDL2_image, main}.
# OJO orden: las estaticas ANTES que SDL2_image. SDL2_image exporta
# los png/z/jpeg que lleva dentro (495 simbolos) y, si va primero, el
# enlazador da por resueltos los png_*/deflate/inflate de Cairo y del
# motor contra ella y no mete libpng/libz en libmain.so: funcionaria
# (misma version, NEEDED la carga antes) pero libmain quedaria
# atada a ese detalle de la build de SDL2_image.
# -Bsymbolic-functions: las llamadas internas se atan a las copias
# propias (png/z/cairo...) y no a las de SDL2_image por interposicion.
# --exclude-libs,ALL: no exportar los simbolos de las estaticas
# (21k dynsyms -> solo SDL_main, frogatto_set_game_dir y el motor).
target_link_options(main PRIVATE
    -Wl,-Bsymbolic-functions
    -Wl,--exclude-libs,ALL)
target_link_libraries(main PRIVATE
    -Wl,--start-group
    ${BOOST_FILESYSTEM_LIB}
    ${BOOST_REGEX_LIB}
    ${BOOST_SYSTEM_LIB}
    ${BOOST_THREAD_LIB}
    ${BOOST_DATE_TIME_LIB}
    ${BOOST_ATOMIC_LIB}
    ${CAIRO_LIB}
    ${PIXMAN_LIB}
    ${FREETYPE_LIB}
    ${PNG_LIB}
    ${JPEG_LIB}
    ${VORBISFILE_LIB}
    ${VORBIS_LIB}
    ${OGG_LIB}
    ${Z_LIB}
    -Wl,--end-group
    ${SDL2_IMAGE_LIB}
    ${SDL2_LIB}
    ${GLES_LIB}
    EGL
    log
    android
    dl
    m
)

message(STATUS "Frogatto Android: GLES${ANURA_GLES_VERSION}, NO_IPC=${FROGATTO_NO_IPC}, deps=${DEPS_PREFIX}")
list(LENGTH ANURA_SOURCES ANURA_SOURCE_COUNT)
message(STATUS "Fuentes Anura: ${ANURA_SOURCE_COUNT} .cpp")
