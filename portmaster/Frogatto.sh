#!/bin/bash
# Frogatto & Friends v2.1 (module 5.1, Anura engine) for PortMaster
# (aarch64). Desktop OpenGL 2.1 via bundled gl4es. Gamepad is native
# SDL_GameController: d-pad/stick move, A jump/confirm, B tongue/
# cancel, Y attack, X run, Start menu. See README.md.
# Licence: engine zlib; game CC BY 3.0 with CC BY-NC-SA 4.0 parts
# (levels, characters, tiles, sounds, music). Non-commercial sharing
# with attribution only. See frogatto/licenses/.
#
# v1.1 graphics fix (real RG40XX H, Knulli Firefly, H700): v1 died
# with a silent segfault (139) before any output. Cause: the launcher
# put gl4es.aarch64 in LD_LIBRARY_PATH, so gl4es' own loader, looking
# for the real libEGL.so.1, found the bundled EGL *wrapper* first and
# recursed into itself. H700/Knulli has no DRM/KMS (/dev/dri absent);
# the display is /dev/fb0 with the Mali fbdev blob, and PortMaster's
# libgl_knulli.txt already asks LIBGL_FB=2 (framebuffer + FBO), which
# is the right gl4es mode there -- GBM (LIBGL_FB=4) cannot work.
# Fix: gl4es stays out of LD_LIBRARY_PATH (the binary and GLEW/GLU
# find it via $ORIGIN RUNPATH), and LIBGL_EGL/LIBGL_GLES point at the
# firmware's real EGL/GLES libraries by absolute path.
#
# v1.2 (v1.1 still segfaulted silently on the same RG): three defects
# found by reading the v1.1 log against the package.
# 1. LD_LIBRARY_PATH still contained gl4es.aarch64 even though v1.1
#    never put it there: it arrives from the sourced PortMaster
#    scripts (control/mod/libgl). v1.2 logs it at each stage and
#    scrubs the gl4es dir out after sourcing libgl.
# 2. Two copies of gl4es were loaded at once: libGL.so.1 for the
#    binary/GLEW and libOpenGL.so.0 (a copy of the same gl4es, SONAME
#    libGL.so.1) for Ubuntu libGLU. The loader list in the log shows
#    both mapped. libGLU now NEEDs libGL.so.1 and libOpenGL.so.0 is
#    gone, so exactly one gl4es instance exists.
# 3. The engine log was invisible: master-config.cfg said
#    --log-file=log.txt, the same file this launcher tees to, so the
#    engine fopen("w") truncated/clobbered it and its INFO lines were
#    overwritten by tee. It now logs to engine.log, dumped into
#    log.txt after every attempt. Attempts also try SDL with the
#    firmware EGL driver first (gl4es only as SDL_VIDEO_GL_DRIVER),
#    then the gl4es EGL wrapper, with LIBGL_LOG/LIBGL_DEBUG on.


# v1.3 (v1.2 on the same RG: engine starts, loads module, dies at
# "Initializing fullscreen window renderer opengl 640x480";
# segfault 139 with system EGL, assertion "Could not create window"
# with the gl4es EGL wrapper). Anura upstream requests a desktop
# OpenGL 2.1 compatibility context; the Mali fbdev blob only creates
# GLES contexts, so SDL/gl4es were desynchronised and the crash had
# no log line (DisplayDeviceOGL also built std::string from a null
# glGetString). v1.3 patches Anura: FROGATTO_GL_PROFILE=es requests
# a GLES 2.0 context (gl4es translates the desktop GL calls onto
# it), every window/context/GLEW step logs with SDL_GetError, null
# GL strings are guarded, and a bundled gltest.aarch64 probes each
# profile/EGL combination before the game attempt.

# v1.4 (v1.3 on the same RG: attempt 2, ES2 + gl4es EGL wrapper,
# created the window/context on Mali-G31, first clear/swap OK and
# shaders started compiling; died ASSERTION in blur7_fs:
# "S0001 Type mismatch vec2 and int" for step_offset * (index - 7).
# Desktop GLSL allows vec*int, GLSL ES 1.00 does not. v1.4 fixes
# that pattern in all three blur shader generators (blur7, filter,
# createGaussianShader) plus the other int-in-float-arithmetic
# spots found auditing engine and data shaders, and tries the
# wrapper combination first, since system EGL segfaulted in gltest
# and in the game on this firmware.
#
# v1.5/v1.6: shader fixes (alphaizer MRT, background blur array
# initializer; see README). v1.6 on the same RG got much further --
# vibrated, black screen, music tried to start, loaded shaders/
# textures/HUD -- then segfault 139 after gui/hud4.png. But that
# run had the WRONG graphics env: libgl_knulli.txt failed to run
# glxinfo (not installed), fell back to LIBGL_FB=4 (GBM), and a
# /dev/dri/card0 node had appeared (09:24), so the old
# "[ ! -e /dev/dri/card0 ] && knulli" test no longer set
# SDL_VIDEODRIVER=mali. gl4es GBM stayed disabled, renderer was
# "unknown", screen black. Earlier runs with LIBGL_FB=2 +
# SDL_VIDEODRIVER=mali created a real Mali-G31 context. v1.7
# therefore forces the known-good Knulli/H700 env (LIBGL_FB=2,
# SDL_VIDEODRIVER=mali, ES2 + gl4es wrapper first) whenever
# CFW_NAME=knulli, regardless of libgl detection or /dev/dri.
# ROCKNIX/other KMS firmwares keep their CFW libgl mode and
# kmsdrm default, with GBM only as a later attempt.
#
# v1.9 performance pass (v1.7 works on the real RG, v1.8 swapped
# the face buttons; Smok reports it runs a touch slow). The
# diagnostic build was taxing every frame: --log-level=debug made
# the engine fprintf+fflush a line per texture/palette lookup to
# engine.log on the SD card, LIBGL_LOG/DEBUG made gl4es narrate
# itself, and gltest + loader --list + device listings ran before
# every launch. Normal mode is now quiet: --log-level=info (keeps
# the canvas-size line the retry logic greps for, drops the debug
# flood), gl4es logging off, no gltest/loader dump. Full
# diagnostics return automatically on retry attempts 2+ (i.e.
# only when attempt 1 died before the window), or on demand by
# creating the empty file frogatto/conf/debug-on.
# Also: --low-end-system=true (the module's own LOW_END_SYSTEM
# switch: cheaper liquid shader, fewer whitewater segments;
# nothing else in the module reads it), gl4es LIBGL_BATCH=1
# (merge consecutive small draws with identical state -- Anura
# issues many small sprite draws), LIBGL_NOERROR=1 (glGetError
# short-circuit) and LIBGL_RECYCLEFBO=1 (reuse FBOs instead of
# delete/recreate). Vsync stays on: Anura already asks SDL for
# late-swap-tear (-1) with fallback to 1, and its frame pacing
# with vsync targets now+16ms, so a slow frame does not spiral;
# vsync off would tear on the fbdev panel. Opt-in comparisons via
# empty files in frogatto/conf/: show-fps (on-screen FPS counter,
# --fps), no-vsync (--vsync=0 override), textures16 (16bpp
# textures, half the texture bandwidth, possible colour banding),
# no-low-end (full-quality liquid shader again). The virtual
# window stays 800x600: that is the game's designed view area
# (what you see of the level, HUD layout), already scaled down
# to the 640x480 canvas, so shrinking it would crop the view,
# not save fill rate.
#
# v2.0: v1.9 BROKE startup on the real RG (segfault 139 after
# canvas+level load, 39s). The crash is after window/context/
# level, at first frames, which points at the gl4es draw-path
# options (LIBGL_BATCH most suspect, then RECYCLEFBO) or the
# low-end liquid shader variant; --log-level=info cannot crash
# rendering. Conservative bisect: back to v1.8 behaviour, keep
# only quiet logging (info, no gltest/dumps), and make BATCH /
# NOERROR / RECYCLEFBO / low-end opt-in via empty files in
# frogatto/conf/: libgl-batch, libgl-noerror, libgl-recyclefbo,
# low-end. Enable one at a time to find the culprit.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt

[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"

get_controls

GAMEDIR=/$directory/ports/frogatto
CONFDIR="$GAMEDIR/conf"

mkdir -p "$CONFDIR/.frogatto4"
# v1.9: quiet normal mode; full diagnostics only on request
# (conf/debug-on) or on retry attempts after a failed start.
DEBUG_ON=0
[ -f "$CONFDIR/debug-on" ] && DEBUG_ON=1

cd "$GAMEDIR" || exit 1

> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
echo "LD_LIBRARY_PATH at start: $LD_LIBRARY_PATH"

# NOTE: gl4es.aarch64 must NOT be in LD_LIBRARY_PATH (see header).
export LD_LIBRARY_PATH="$GAMEDIR/libs.aarch64:$LD_LIBRARY_PATH"
# glibc compat: bundled Ubuntu-noble libs reference __isoc23_*/fmod at
# GLIBC_2.38; this preload provides them on older CFWs, harmless on new.
export LD_PRELOAD="$GAMEDIR/libs.aarch64/libfrogatto-compat.so${LD_PRELOAD:+:$LD_PRELOAD}"
# v1.8 buttons: v1.7 WORKS on the real RG40XX H/Knulli (first real
# start, 2026-12-19), but B jumped and A was tongue -- the mapping
# PortMaster/CFW exports is positional Xbox style (SDL A = bottom
# button) while the RG face buttons carry Nintendo labels (A right,
# B bottom, X top, Y left), and Anura binds confirm/jump to SDL A,
# cancel/tongue to SDL B, attack to SDL Y, run to SDL X
# (data/controls.cfg). Swap a<->b and x<->y in the mapping, same
# trick as Knytt Classic v1.7, so the labelled A jumps/confirms,
# B tongue/cancels, Y attacks, X runs, as the README says.
# Revert (Xbox-layout pad, or you liked it crossed): create the
# empty file frogatto/conf/no-swap-buttons.
SDL_GAMECONTROLLERCONFIG="${SDL_GAMECONTROLLERCONFIG:-$sdl_controllerconfig}"
if [ -n "$SDL_GAMECONTROLLERCONFIG" ] && [ ! -f "$CONFDIR/no-swap-buttons" ]; then
  SDL_GAMECONTROLLERCONFIG=$(printf '%s\n' "$SDL_GAMECONTROLLERCONFIG" | awk -F, 'BEGIN{OFS=","} {a=b=x=y=""; for(i=1;i<=NF;i++){if($i~/^a:/)a=substr($i,3); else if($i~/^b:/)b=substr($i,3); else if($i~/^x:/)x=substr($i,3); else if($i~/^y:/)y=substr($i,3)} if(a!=""&&b!="")for(i=1;i<=NF;i++){if($i~/^a:/)$i="a:"b; else if($i~/^b:/)$i="b:"a} if(x!=""&&y!="")for(i=1;i<=NF;i++){if($i~/^x:/)$i="x:"y; else if($i~/^y:/)$i="y:"x} print}')
  echo "Botones cara intercambiados A<->B X<->Y (layout Nintendo RG)"
fi
export SDL_GAMECONTROLLERCONFIG
echo "SDL_GAMECONTROLLERCONFIG=$SDL_GAMECONTROLLERCONFIG"
# Saves/preferences stay inside the port: conf/.frogatto4/
export HOME="$CONFDIR"
export LANG="es_ES.UTF-8"
export LC_ALL="es_ES.UTF-8"
export LANGUAGE="es"
export LIBGL_STACKTRACE=1
# gl4es performance options are OPT-IN since v2.0 (v1.9 broke
# startup on the real RG with them on by default). Create empty
# files in frogatto/conf/ to enable one at a time:
# libgl-batch, libgl-noerror, libgl-recyclefbo.
[ -f "$CONFDIR/libgl-batch" ] && export LIBGL_BATCH=1
[ -f "$CONFDIR/libgl-noerror" ] && export LIBGL_NOERROR=1
[ -f "$CONFDIR/libgl-recyclefbo" ] && export LIBGL_RECYCLEFBO=1
if [ "$DEBUG_ON" = "1" ]; then
  export LIBGL_NOBANNER=0
  export LIBGL_LOG=1
  export LIBGL_DEBUG=1
  export LIBGL_LOGSHADERERROR=1
else
  export LIBGL_NOBANNER=1
  export LIBGL_LOG=0
  export LIBGL_DEBUG=0
  export LIBGL_LOGSHADERERROR=0
fi

# gl4es: desktop OpenGL on GLES. Ask PortMaster which ES level and
# framebuffer mode this CFW/device wants (Knulli/H700: LIBGL_FB=2,
# framebuffer+FBO; GBM devices: LIBGL_FB=4), then point SDL at the
# bundled gl4es by absolute path.
if [ -f "${controlfolder}/libgl_${CFW_NAME}.txt" ]; then
  source "${controlfolder}/libgl_${CFW_NAME}.txt"
else
  source "${controlfolder}/libgl_default.txt"
fi
CFW_LIBGL_FB="$LIBGL_FB"
echo "LD_LIBRARY_PATH after libgl_${CFW_NAME}.txt: $LD_LIBRARY_PATH"
# Scrub gl4es.aarch64 out of LD_LIBRARY_PATH, whoever put it there
# (v1.1 log proved the sourced PortMaster scripts do). The binary,
# GLEW and GLU find gl4es via $ORIGIN RUNPATH; SDL gets absolute
# driver paths below. Keeping it in the path risks gl4es/SDL
# resolving libEGL.so.1 to our wrapper instead of the firmware EGL.
LD_LIBRARY_PATH="$(echo "$LD_LIBRARY_PATH" | tr ':' '\n' | grep -v "gl4es" | paste -sd: -)"
export LD_LIBRARY_PATH="$GAMEDIR/libs.aarch64:$LD_LIBRARY_PATH"
echo "LD_LIBRARY_PATH scrubbed: $LD_LIBRARY_PATH"
if [[ "$LIBGL_ES" != "" ]]; then
  export SDL_VIDEO_GL_DRIVER="$GAMEDIR/gl4es.aarch64/libGL.so.1"
  export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.aarch64/libEGL.so.1"
fi
# Knulli/H700: force the known-good env, do not trust libgl
# detection. libgl_knulli.txt probes with glxinfo; when glxinfo is
# missing it fell back to LIBGL_FB=4 (GBM) on the real RG, and a
# stray /dev/dri/card0 node defeated the old fbdev test, leaving
# SDL_VIDEODRIVER empty, gl4es GBM disabled and renderer
# "unknown" (black screen, segfault after loading HUD, v1.6).
# LIBGL_FB=2 (framebuffer+FBO) + SDL_VIDEODRIVER=mali is what
# created a real Mali-G31 context in v1.3-v1.5 runs.
# KMS firmwares (ROCKNIX) keep their CFW libgl mode/kmsdrm default.
if [ "$CFW_NAME" = "knulli" ]; then
  export LIBGL_ES=2
  export LIBGL_FB=2
  CFW_LIBGL_FB=2
  export SDL_VIDEODRIVER=mali
  export SDL_VIDEO_GL_DRIVER="$GAMEDIR/gl4es.aarch64/libGL.so.1"
  export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.aarch64/libEGL.so.1"
  echo "Knulli: forced LIBGL_FB=2 SDL_VIDEODRIVER=mali (libgl detection ignored)"
fi

# Point gl4es at the firmware's REAL EGL/GLES, never at our wrapper.
# Search the usual firmware library dirs (not the port folder).
find_sys_lib() {
  local name="$1" d
  for d in /usr/lib64 /usr/lib /lib64 /lib \
           /usr/lib/aarch64-linux-gnu /usr/local/lib; do
    if [ -e "$d/$name" ]; then echo "$d/$name"; return 0; fi
  done
  return 1
}
SYS_EGL="$(find_sys_lib libEGL.so.1 || find_sys_lib libmali.so || true)"
SYS_GLES="$(find_sys_lib libGLESv2.so.2 || find_sys_lib libGLESv2.so || find_sys_lib libmali.so || true)"
[ -n "$SYS_EGL" ] && export LIBGL_EGL="$SYS_EGL"
[ -n "$SYS_GLES" ] && export LIBGL_GLES="$SYS_GLES"

echo "=== Frogatto & Friends v2.1 (debug-on=$DEBUG_ON) ==="
echo "date: $(date 2>/dev/null)"
echo "uname: $(uname -a 2>/dev/null)"
echo "CFW_NAME=$CFW_NAME directory=$directory DISPLAY_WIDTH=$DISPLAY_WIDTH DISPLAY_HEIGHT=$DISPLAY_HEIGHT"
echo "LIBGL_ES=$LIBGL_ES LIBGL_FB=$LIBGL_FB CFW_LIBGL_FB=$CFW_LIBGL_FB (libgl_${CFW_NAME}.txt, Knulli forced to FB=2)"
echo "SDL_VIDEO_GL_DRIVER=$SDL_VIDEO_GL_DRIVER"
echo "SDL_VIDEO_EGL_DRIVER=$SDL_VIDEO_EGL_DRIVER"
echo "LIBGL_EGL=$LIBGL_EGL LIBGL_GLES=$LIBGL_GLES"
echo "LD_LIBRARY_PATH=$LD_LIBRARY_PATH"
echo "SDL_VIDEODRIVER=$SDL_VIDEODRIVER LIBGL_LOG=$LIBGL_LOG"
if [ "$DEBUG_ON" = "1" ]; then
  echo "--- display devices ---"
  ls -l /dev/fb0 /dev/dri/ 2>&1
  echo "--- system EGL/GLES/Mali libs ---"
  ls -l /usr/lib64/libEGL* /usr/lib64/libGLES* /usr/lib64/libmali* \
        /usr/lib/libEGL* /usr/lib/libGLES* /usr/lib/libmali* \
        /usr/lib/aarch64-linux-gnu/libEGL* \
        /usr/lib/aarch64-linux-gnu/libGLES* 2>/dev/null
  ls -l "$GAMEDIR/gl4es.aarch64/" 2>/dev/null
fi

# Pre-flight: existence, restore +x (zip extraction on exFAT can lose
# it), then require -x.
if [ ! -f "$GAMEDIR/frogatto.aarch64" ]; then
  echo "ERROR: frogatto.aarch64 no existe en $GAMEDIR"
  exit 1
fi
$ESUDO chmod +x "$GAMEDIR/frogatto.aarch64" "$GAMEDIR/gltest.aarch64" "$GAMEDIR"/libs.aarch64/*.so* "$GAMEDIR"/gl4es.aarch64/*.so* 2>/dev/null
if [ ! -x "$GAMEDIR/frogatto.aarch64" ]; then
  echo "ERROR: frogatto.aarch64 no es ejecutable en $GAMEDIR"
  exit 1
fi
for f in "$GAMEDIR/modules/frogatto4/module.cfg" \
         "$GAMEDIR/modules/gui/module.cfg" \
         "$GAMEDIR/data/controls.cfg" \
         "$GAMEDIR/gl4es.aarch64/libGL.so.1" \
         "$GAMEDIR/gl4es.aarch64/libEGL.so.1" \
         "$GAMEDIR/libs.aarch64/libfrogatto-compat.so"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: falta el archivo del port: $f"
    exit 1
  fi
done

if [ "$DEBUG_ON" = "1" ]; then
  echo "--- loader --list ---"
  if [ -x /lib/ld-linux-aarch64.so.1 ]; then
    /lib/ld-linux-aarch64.so.1 --list "$GAMEDIR/frogatto.aarch64" 2>&1 | head -60
  elif command -v ldd >/dev/null 2>&1; then
    ldd "$GAMEDIR/frogatto.aarch64" 2>&1 | head -60
  fi
  echo "--- end loader ---"
fi

# gptokeyb kill-only: Select+Start exits. Gamepad is native (SDL).
$GPTOKEYB "frogatto.aarch64" &

pm_platform_helper "$GAMEDIR/frogatto.aarch64"

STDBUF=""
command -v stdbuf >/dev/null 2>&1 && STDBUF="stdbuf -oL -eL"

run_frogatto() {
  local attempt_log="$GAMEDIR/.attempt.log"
  : > "$attempt_log"
  rm -f "$GAMEDIR/engine.log"
  echo "env: LIBGL_FB=$LIBGL_FB LIBGL_ES=$LIBGL_ES LIBGL_EGL=$LIBGL_EGL LIBGL_GLES=$LIBGL_GLES"
  echo "env: SDL_VIDEODRIVER=$SDL_VIDEODRIVER SDL_VIDEO_GL_DRIVER=$SDL_VIDEO_GL_DRIVER SDL_VIDEO_EGL_DRIVER=$SDL_VIDEO_EGL_DRIVER"
  echo "env: LD_LIBRARY_PATH=$LD_LIBRARY_PATH"
  echo "env: LD_PRELOAD=$LD_PRELOAD FROGATTO_GL_PROFILE=$FROGATTO_GL_PROFILE"
  ulimit -c unlimited 2>/dev/null
  local start_ts end_ts
  start_ts=$(date +%s 2>/dev/null || echo 0)
  # v1.9 engine args. Module arguments are inserted right after
  # --module=, so these later ones override module.cfg defaults
  # (--vsync=1, virtual 800x600 kept). --low-end-system is the
  # module's own quality switch (liquid shader/whitewater).
  local extra_args=""
  [ -f "$CONFDIR/low-end" ] && extra_args="$extra_args --low-end-system=true"
  [ -f "$CONFDIR/show-fps" ] && extra_args="$extra_args --fps"
  [ -f "$CONFDIR/no-vsync" ] && extra_args="$extra_args --vsync=0"
  [ -f "$CONFDIR/textures16" ] && extra_args="$extra_args --textures16"
  local log_level=info
  [ "$DEBUG_ON" = "1" ] && log_level=debug
  echo "engine args: --fullscreen --width=640 --height=480 --log-level=$log_level$extra_args"
  $STDBUF "$GAMEDIR/frogatto.aarch64" --module=frogatto4 --fullscreen \
    --width=640 --height=480 --no-tests --log-level=$log_level $extra_args 2>&1 | tee "$attempt_log"
  local rc=${PIPESTATUS[0]}
  end_ts=$(date +%s 2>/dev/null || echo 0)
  LAST_ELAPSED=$((end_ts - start_ts))
  echo "attempt duration: ${LAST_ELAPSED}s exit=$rc (LIBGL_DEBUG=$LIBGL_DEBUG LIBGL_STACKTRACE=$LIBGL_STACKTRACE)"
  echo "--- last resources loaded (attempt) ---"
  grep -iE "texture|\.png|\.ogg|\.wav|music|shader|loading|loaded|hud|level|ASSERTION|error" "$attempt_log" 2>/dev/null | tail -30
  echo "--- last lines of attempt output ---"
  tail -20 "$attempt_log" 2>/dev/null
  echo "--- engine.log (attempt output) ---"
  cat "$GAMEDIR/engine.log" 2>/dev/null || echo "(no engine.log: died before engine log init)"
  echo "--- end engine.log ---"
  ls -l "$GAMEDIR"/core* core 2>/dev/null
  return $rc
}

died_before_window() {
  [ "$EXIT_CODE" -ne 0 ] || return 1
  # Wrong-stack runs (v1.6: GBM/unknown renderer) got past canvas
  # creation, loaded everything on a black screen and segfaulted;
  # those deserve the next attempt too.
  if grep -qi "unknown renderer" "$GAMEDIR/.attempt.log" "$GAMEDIR/engine.log" 2>/dev/null; then
    return 0
  fi
  ! grep -q "canvas size" "$GAMEDIR/.attempt.log" "$GAMEDIR/engine.log" 2>/dev/null
}

# Mini GL probe: same env as the attempt that follows, logs which
# profile/EGL combination can create a window+context on this CFW.
run_gltest() {
  # v1.9: probe only in debug mode / on retries, not every launch.
  if [ "$DEBUG_ON" = "1" ] && [ -x "$GAMEDIR/gltest.aarch64" ]; then
    echo "--- gltest $FROGATTO_GL_PROFILE ---"
    if command -v timeout >/dev/null 2>&1; then
      timeout 15 "$GAMEDIR/gltest.aarch64" "$FROGATTO_GL_PROFILE" 2>&1
    else
      "$GAMEDIR/gltest.aarch64" "$FROGATTO_GL_PROFILE" 2>&1
    fi
    echo "gltest exit code: $?"
  fi
}

# Attempt 1: GLES 2.0 context via the gl4es EGL wrapper. On the
# real RG40XX H/Knulli this is the combination that created the
# window/context (Mali-G31, first swap OK in gltest and in game);
# system EGL segfaulted before any window there.
echo "=== attempt 1: ES2 profile, gl4es EGL wrapper, LIBGL_FB=$CFW_LIBGL_FB (CFW), SDL_VIDEODRIVER=$SDL_VIDEODRIVER ==="
export FROGATTO_GL_PROFILE=es
export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.aarch64/libEGL.so.1"
export LIBGL_FB="$CFW_LIBGL_FB"
run_gltest
run_frogatto
EXIT_CODE=$?
echo "Frogatto exit code: $EXIT_CODE"

# Retries mean something is wrong: bring back full diagnostics
# (gl4es log, engine debug log, gltest) for the remaining attempts.
enable_debug() {
  DEBUG_ON=1
  export LIBGL_NOBANNER=0 LIBGL_LOG=1 LIBGL_DEBUG=1 LIBGL_LOGSHADERERROR=1
  echo "--- attempt 1 failed: diagnostics ON for retries ---"
}

# Attempt 2: ES2 profile via the firmware EGL directly.
if died_before_window; then
  enable_debug
  echo "=== attempt 2: ES2 profile, system EGL, LIBGL_FB=$CFW_LIBGL_FB (CFW) ==="
  export FROGATTO_GL_PROFILE=es
  unset SDL_VIDEO_EGL_DRIVER
  export LIBGL_FB="$CFW_LIBGL_FB"
  run_gltest
  run_frogatto
  EXIT_CODE=$?
  echo "Frogatto exit code (attempt 2): $EXIT_CODE"
fi

# Attempt 3: upstream desktop compat 2.1 request, classic
# PortMaster gl4es pattern (wrapper EGL), CFW framebuffer mode.
if died_before_window; then
  echo "=== attempt 3: compat 2.1 profile, gl4es EGL wrapper, LIBGL_FB=$CFW_LIBGL_FB (CFW) ==="
  export FROGATTO_GL_PROFILE=compat
  export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.aarch64/libEGL.so.1"
  export LIBGL_FB="$CFW_LIBGL_FB"
  run_gltest
  run_frogatto
  EXIT_CODE=$?
  echo "Frogatto exit code (attempt 3): $EXIT_CODE"
fi

# Attempt 4: ES2, direct framebuffer (LIBGL_FB=1), system EGL.
if died_before_window && [ "$CFW_LIBGL_FB" != "1" ]; then
  echo "=== attempt 4: ES2 profile, system EGL, framebuffer direct LIBGL_FB=1 ==="
  export FROGATTO_GL_PROFILE=es
  unset SDL_VIDEO_EGL_DRIVER
  export LIBGL_FB=1
  export LIBGL_NOEGLERROR=1
  run_gltest
  run_frogatto
  EXIT_CODE=$?
  echo "Frogatto exit code (attempt 4): $EXIT_CODE"
fi

# Attempt 5: GBM/KMS, only where a DRM node actually exists
# (ROCKNIX and other KMS firmwares). Never on fbdev-only devices.
if died_before_window && [ -e /dev/dri/card0 ] && [ "$CFW_LIBGL_FB" != "4" ]; then
  echo "=== attempt 5: ES2 profile, gl4es GBM/KMS, LIBGL_FB=4 (/dev/dri/card0 present) ==="
  export FROGATTO_GL_PROFILE=es
  export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.aarch64/libEGL.so.1"
  export LIBGL_FB=4
  run_gltest
  run_frogatto
  EXIT_CODE=$?
  echo "Frogatto exit code (attempt 5): $EXIT_CODE"
fi
rm -f "$GAMEDIR/.attempt.log"

pm_finish
