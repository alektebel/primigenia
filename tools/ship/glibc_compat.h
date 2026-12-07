/* Force-included (-include) when building the Linux release core and glue on a rolling distro.
 * A build on glibc 2.43 (Arch) binds sqrtf, log10f, atan2f to GLIBC_2.43 and strtoul/strtoull to the
 * C23 __isoc23_ names (2.38). (__isoc23_strtoul comes from the static libstdc++ too: tools/ship/glibc_shim.c defines it.) These symbols do not exist on Ubuntu 22.04 (2.35) or Debian 12 (2.36),
 * so the extension would fail to load there. Pin the references to the x86_64 baseline versions.
 * sqrtf is exact; log10f and atan2f resolve to the classic wrappers every older glibc has (see the determinism note in docs/briefs/ship-first-build-result.md). */
#if defined(__linux__) && defined(__x86_64__)
__asm__(".symver sqrtf,sqrtf@GLIBC_2.2.5");
__asm__(".symver log10f,log10f@GLIBC_2.2.5");
__asm__(".symver atan2f,atan2f@GLIBC_2.2.5");
__asm__(".symver __isoc23_strtoull,strtoull@GLIBC_2.2.5");
#endif
