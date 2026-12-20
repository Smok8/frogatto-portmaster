/* Compat shim for CFWs with glibc < 2.38 (e.g. older Knulli/ArkOS).
 *
 * Bundled libraries built against Ubuntu noble headers reference
 * __isoc23_* symbols (C23 strtol/sscanf family, GLIBC_2.38) and
 * fmod/fmodf@GLIBC_2.38. On a newer glibc those resolve from libc/libm
 * as usual; on an older one the loader would refuse to start.
 * This LD_PRELOAD library provides the same symbols, with the
 * GLIBC_2.38 version tag, implemented on top of the old GLIBC_2.17
 * entry points. Behaviour difference: "0b" binary prefix with base 0
 * is not recognised, which TORCS does not rely on.
 */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <inttypes.h>

#define OLD(name, ret, args) \
  extern ret __torcs_old_##name args asm(#name); \
  asm(".symver __torcs_old_" #name "," #name "@GLIBC_2.17")

OLD(strtol, long, (const char *, char **, int));
OLD(strtoul, unsigned long, (const char *, char **, int));
OLD(strtoll, long long, (const char *, char **, int));
OLD(strtoull, unsigned long long, (const char *, char **, int));
OLD(vfscanf, int, (FILE *, const char *, va_list));
OLD(vsscanf, int, (const char *, const char *, va_list));
/* fmod/fmodf are implemented below instead of wrapping the old
   symbols: a wrapper named fmod calling fmod@GLIBC_2.17 optimises
   into a branch to itself. */

long __isoc23_strtol(const char *n, char **e, int b)
{ return __torcs_old_strtol(n, e, b); }
asm(".symver __isoc23_strtol,__isoc23_strtol@GLIBC_2.38");

unsigned long __isoc23_strtoul(const char *n, char **e, int b)
{ return __torcs_old_strtoul(n, e, b); }
asm(".symver __isoc23_strtoul,__isoc23_strtoul@GLIBC_2.38");

unsigned long long __isoc23_strtoull(const char *n, char **e, int b)
{ return __torcs_old_strtoull(n, e, b); }
asm(".symver __isoc23_strtoull,__isoc23_strtoull@GLIBC_2.38");

intmax_t __isoc23_strtoimax(const char *n, char **e, int b)
{ return (intmax_t)__torcs_old_strtoll(n, e, b); }
asm(".symver __isoc23_strtoimax,__isoc23_strtoimax@GLIBC_2.38");

uintmax_t __isoc23_strtoumax(const char *n, char **e, int b)
{ return (uintmax_t)__torcs_old_strtoull(n, e, b); }
asm(".symver __isoc23_strtoumax,__isoc23_strtoumax@GLIBC_2.38");

int __isoc23_fscanf(FILE *f, const char *fmt, ...)
{
  va_list ap; va_start(ap, fmt);
  int r = __torcs_old_vfscanf(f, fmt, ap);
  va_end(ap);
  return r;
}
asm(".symver __isoc23_fscanf,__isoc23_fscanf@GLIBC_2.38");

int __isoc23_sscanf(const char *s, const char *fmt, ...)
{
  va_list ap; va_start(ap, fmt);
  int r = __torcs_old_vsscanf(s, fmt, ap);
  va_end(ap);
  return r;
}
asm(".symver __isoc23_sscanf,__isoc23_sscanf@GLIBC_2.38");

double fmod(double x, double y)
{
  if (y == 0.0 || x != x || y != y) return __builtin_nan("");
  double q = x / y;
  if (q != q || q == __builtin_inf() || q == -__builtin_inf())
    return __builtin_nan("");
  return x - __builtin_trunc(q) * y;
}
asm(".symver fmod,fmod@GLIBC_2.38");

float fmodf(float x, float y)
{
  if (y == 0.0f || x != x || y != y) return __builtin_nanf("");
  float q = x / y;
  if (q != q || q == __builtin_inff() || q == -__builtin_inff())
    return __builtin_nanf("");
  return x - __builtin_truncf(q) * y;
}
asm(".symver fmodf,fmodf@GLIBC_2.38");

/* v2.1: older Knulli (RG35XX H Plus of a friend) also lacks
 * GLIBCXX_3.4.32, so libstdc++.so.6/libgcc_s.so.1 are now bundled.
 * Those and the game binary reference a few more post-2.34 glibc
 * symbols the original shim missed; provide them here. */
#include <wchar.h>
#include <unistd.h>
#include <fcntl.h>
#include <string.h>
#include <time.h>

OLD(wcstol, long, (const wchar_t *, wchar_t **, int));
OLD(sqrt, double, (double));

long long __isoc23_strtoll(const char *n, char **e, int b)
{ return __torcs_old_strtoll(n, e, b); }
asm(".symver __isoc23_strtoll,__isoc23_strtoll@GLIBC_2.38");

long __isoc23_wcstol(const wchar_t *n, wchar_t **e, int b)
{ return __torcs_old_wcstol(n, e, b); }
asm(".symver __isoc23_wcstol,__isoc23_wcstol@GLIBC_2.38");

double hypot(double x, double y)
{
  double ax = x < 0 ? -x : x, ay = y < 0 ? -y : y;
  double hi = ax > ay ? ax : ay, lo = ax > ay ? ay : ax;
  if (hi == 0.0) return 0.0;
  if (hi == __builtin_inf()) return hi;
  double r = lo / hi;
  return hi * __torcs_old_sqrt(1.0 + r * r);
}
asm(".symver hypot,hypot@GLIBC_2.35");

static void fill_random(void *buf, size_t len)
{
  unsigned char *p = buf;
  int fd = open("/dev/urandom", O_RDONLY);
  if (fd >= 0) {
    while (len) {
      ssize_t n = read(fd, p, len);
      if (n <= 0) break;
      p += n; len -= (size_t)n;
    }
    close(fd);
    if (!len) return;
  }
  /* last resort: xorshift seeded by time+pid */
  uint64_t s = (uint64_t)time(0) * 6364136223846793005ULL
             ^ (uint64_t)getpid() * 1442695040888963407ULL ^ 0x9e3779b97f4a7c15ULL;
  while (len) {
    s ^= s << 13; s ^= s >> 7; s ^= s << 17;
    size_t chunk = len < 8 ? len : 8;
    memcpy(p, &s, chunk);
    p += chunk; len -= chunk;
  }
}

void arc4random_buf(void *buf, size_t len) { fill_random(buf, len); }
asm(".symver arc4random_buf,arc4random_buf@GLIBC_2.36");

uint32_t arc4random(void)
{
  uint32_t v; fill_random(&v, sizeof v); return v;
}
asm(".symver arc4random,arc4random@GLIBC_2.36");

/* libgcc_s (bundled) wants _dl_find_object@GLIBC_2.35 for the fast
 * unwind path; returning -1 makes it fall back to dl_iterate_phdr. */
int _dl_find_object(void *pc, void *result)
{ (void)pc; (void)result; return -1; }
asm(".symver _dl_find_object,_dl_find_object@GLIBC_2.35");
