/* Linked into the Linux release extension (see glibc_compat.h). The static libstdc++ inside the extension
 * references __isoc23_strtoul (GLIBC_2.38); defining it here, forwarding to the classic strtoul, keeps the
 * .so loadable on glibc 2.35/2.36 (Ubuntu 22.04, Debian 12). */
#include <stdlib.h>
__asm__(".symver strtoul,strtoul@GLIBC_2.2.5");
__attribute__((visibility("hidden")))
unsigned long __isoc23_strtoul(const char *s, char **e, int base) { return strtoul(s, e, base); }
