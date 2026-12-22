/*
 * bg3le-dlfix: evita que bg3le se cuelgue al arrancar cuando el juego se lanza
 * con obs-gamecapture.
 *
 * El problema. bg3le busca las funciones reales con dlsym(RTLD_NEXT, ...) y
 * dlvsym(RTLD_NEXT, ...): «la siguiente después de mí». glibc decide quién es
 * «mí» por la dirección de quien llama. La librería de captura de OBS
 * (libobs_glcapture.so) reemplaza dlsym y dlvsym y llama a las reales desde
 * dentro de sí misma, así que glibc contesta «la siguiente después de OBS».
 * bg3le se precarga justo después de OBS y exporta su propio
 * dlsym@@GLIBC_2.2.5: al preguntar por el siguiente dlsym recibe el suyo, y
 * salta a sí mismo sin fin.
 *
 * El arreglo. Esta librería se precarga antes que la de OBS y define dlsym y
 * dlvsym. Una búsqueda con RTLD_NEXT que viene de libbg3le.so se pasa
 * directamente a glibc con un salto (no con una llamada), para que glibc vea
 * a bg3le como quien llama. Todo lo demás se pasa, también con un salto, al
 * siguiente dlsym o dlvsym de la cadena (el overlay de Steam, OBS o glibc),
 * sin cambiar nada.
 *
 * Las funciones reales de glibc se localizan leyendo la tabla de símbolos de
 * libc.so.6 (o libdl.so.2 en glibc anteriores a 2.34), sin pasar por ningún
 * dlsym reemplazado.
 *
 * Solo x86-64, que es lo único para lo que existe el juego.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <elf.h>
#include <link.h>
#include <stddef.h>
#include <stdint.h>
#include <unistd.h>

typedef void *(*dlsym_fn)(void *, const char *);
typedef void *(*dlvsym_fn)(void *, const char *, const char *);

static void *libc_dlsym;    /* dlsym real de glibc */
static void *libc_dlvsym;   /* dlvsym real de glibc */
static void *next_dlsym;    /* siguiente dlsym de la cadena después de esta librería */
static void *next_dlvsym;   /* siguiente dlvsym de la cadena después de esta librería */
static uintptr_t bg3le_lo;  /* rango de libbg3le.so en memoria; 0 si no está cargada */
static uintptr_t bg3le_hi;
static int ready;

static int str_eq(const char *a, const char *b)
{
    while (*a != '\0' && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

static int ends_with(const char *s, const char *suffix)
{
    size_t ls = 0, lx = 0;
    while (s[ls] != '\0') ls++;
    while (suffix[lx] != '\0') lx++;
    return ls >= lx && str_eq(s + ls - lx, suffix);
}

static int contains(const char *s, const char *needle)
{
    for (; *s != '\0'; s++) {
        size_t i = 0;
        while (needle[i] != '\0' && s[i] == needle[i]) i++;
        if (needle[i] == '\0') return 1;
    }
    return 0;
}

/* glibc deja las direcciones de .dynamic ya sumadas a la base, o no, según la
 * versión: una dirección menor que la base es todavía relativa. */
static const void *dyn_ptr(const struct dl_phdr_info *info, ElfW(Addr) value)
{
    return (const void *)(value < info->dlpi_addr ? value + info->dlpi_addr : value);
}

/* Número de símbolos de .dynsym a partir de DT_GNU_HASH. */
static uint32_t gnu_hash_symbol_count(const uint32_t *hash)
{
    uint32_t nbuckets = hash[0];
    uint32_t symoffset = hash[1];
    uint32_t bloom_size = hash[2];
    const uint32_t *buckets = hash + 4 + bloom_size * (sizeof(ElfW(Addr)) / sizeof(uint32_t));
    const uint32_t *chain = buckets + nbuckets;
    uint32_t last = 0;
    for (uint32_t i = 0; i < nbuckets; i++) {
        if (buckets[i] > last) last = buckets[i];
    }
    if (last < symoffset) return symoffset;
    while ((chain[last - symoffset] & 1u) == 0) last++;
    return last + 1;
}

/* Busca dlsym y dlvsym definidos en un mismo objeto (libc.so.6 o libdl.so.2). */
static void find_libc_functions(const struct dl_phdr_info *info)
{
    const ElfW(Dyn) *dyn = NULL;
    for (int i = 0; i < info->dlpi_phnum; i++) {
        if (info->dlpi_phdr[i].p_type == PT_DYNAMIC) {
            dyn = (const ElfW(Dyn) *)(info->dlpi_addr + info->dlpi_phdr[i].p_vaddr);
        }
    }
    if (dyn == NULL) return;

    const ElfW(Sym) *symtab = NULL;
    const char *strtab = NULL;
    const uint32_t *gnu_hash = NULL;
    const uint32_t *sysv_hash = NULL;
    for (; dyn->d_tag != DT_NULL; dyn++) {
        switch (dyn->d_tag) {
        case DT_SYMTAB:   symtab = dyn_ptr(info, dyn->d_un.d_ptr); break;
        case DT_STRTAB:   strtab = dyn_ptr(info, dyn->d_un.d_ptr); break;
        case DT_GNU_HASH: gnu_hash = dyn_ptr(info, dyn->d_un.d_ptr); break;
        case DT_HASH:     sysv_hash = dyn_ptr(info, dyn->d_un.d_ptr); break;
        default: break;
        }
    }
    if (symtab == NULL || strtab == NULL) return;

    uint32_t count = 0;
    if (sysv_hash != NULL) count = sysv_hash[1];
    else if (gnu_hash != NULL) count = gnu_hash_symbol_count(gnu_hash);

    void *found_dlsym = NULL;
    void *found_dlvsym = NULL;
    for (uint32_t i = 0; i < count; i++) {
        const ElfW(Sym) *sym = &symtab[i];
        if (sym->st_shndx == SHN_UNDEF || sym->st_value == 0) continue;
        if (ELF64_ST_TYPE(sym->st_info) != STT_FUNC) continue;
        const char *name = strtab + sym->st_name;
        if (str_eq(name, "dlsym")) found_dlsym = (void *)(info->dlpi_addr + sym->st_value);
        else if (str_eq(name, "dlvsym")) found_dlvsym = (void *)(info->dlpi_addr + sym->st_value);
    }
    if (found_dlsym != NULL && found_dlvsym != NULL) {
        libc_dlsym = found_dlsym;
        libc_dlvsym = found_dlvsym;
    }
}

static int on_object(struct dl_phdr_info *info, size_t size, void *data)
{
    (void)size;
    (void)data;
    const char *name = info->dlpi_name;
    if (name == NULL || name[0] == '\0') return 0;

    if (ends_with(name, "/libbg3le.so")) {
        uintptr_t lo = UINTPTR_MAX, hi = 0;
        for (int i = 0; i < info->dlpi_phnum; i++) {
            const ElfW(Phdr) *ph = &info->dlpi_phdr[i];
            if (ph->p_type != PT_LOAD) continue;
            uintptr_t start = info->dlpi_addr + ph->p_vaddr;
            if (start < lo) lo = start;
            if (start + ph->p_memsz > hi) hi = start + ph->p_memsz;
        }
        if (lo < hi) {
            bg3le_lo = lo;
            bg3le_hi = hi;
        }
    } else if (libc_dlsym == NULL && (contains(name, "/libc.so.") || contains(name, "/libdl.so."))) {
        find_libc_functions(info);
    }
    return 0;
}

static void *not_found2(void *handle, const char *name)
{
    (void)handle;
    (void)name;
    return NULL;
}

static void *not_found3(void *handle, const char *name, const char *version)
{
    (void)handle;
    (void)name;
    (void)version;
    return NULL;
}

/* Sin candados: si dos hilos llegan a la vez calculan y escriben lo mismo. */
static void init(void)
{
    dl_iterate_phdr(on_object, NULL);

    void *after_dlsym = NULL;
    void *after_dlvsym = NULL;
    if (libc_dlsym != NULL) {
        /* Con el dlsym real y llamando desde aquí, RTLD_NEXT es «después de esta librería». */
        after_dlsym = ((dlsym_fn)libc_dlsym)(RTLD_NEXT, "dlsym");
        after_dlvsym = ((dlsym_fn)libc_dlsym)(RTLD_NEXT, "dlvsym");
    }
    if (libc_dlsym == NULL) {
        /* No debería pasar. Sin las funciones reales no hay a dónde saltar:
         * las búsquedas devolverán NULL, y al menos queda dicho por qué. */
        static const char msg[] = "bg3le-dlfix: no encuentro dlsym en glibc; quita esta libreria de LD_PRELOAD\n";
        if (write(2, msg, sizeof(msg) - 1) < 0) {
            /* nada que hacer */
        }
    }
    next_dlsym = after_dlsym != NULL ? after_dlsym : (libc_dlsym != NULL ? libc_dlsym : (void *)not_found2);
    next_dlvsym = after_dlvsym != NULL ? after_dlvsym : (libc_dlvsym != NULL ? libc_dlvsym : (void *)not_found3);
    __atomic_store_n(&ready, 1, __ATOMIC_RELEASE);
}

static int from_bg3le(void *handle, uintptr_t caller)
{
    return handle == RTLD_NEXT && caller >= bg3le_lo && caller < bg3le_hi;
}

/* A dónde debe saltar cada entrada. `caller` es la dirección de retorno de quien llamó. */
__attribute__((used, visibility("hidden")))
void *bg3le_dlfix_route_dlsym(void *handle, uintptr_t caller)
{
    if (!__atomic_load_n(&ready, __ATOMIC_ACQUIRE)) init();
    if (libc_dlsym != NULL && from_bg3le(handle, caller)) return libc_dlsym;
    return next_dlsym;
}

__attribute__((used, visibility("hidden")))
void *bg3le_dlfix_route_dlvsym(void *handle, uintptr_t caller)
{
    if (!__atomic_load_n(&ready, __ATOMIC_ACQUIRE)) init();
    if (libc_dlvsym != NULL && from_bg3le(handle, caller)) return libc_dlvsym;
    return next_dlvsym;
}

/*
 * dlsym(handle, name) y dlvsym(handle, name, version): se guardan los
 * argumentos, se pregunta a dónde ir y se salta allí con la pila intacta, así
 * que el destino ve a quien llamó de verdad y RTLD_NEXT conserva su sentido.
 * Al entrar, rsp vale 16n+8; con tres push queda alineado a 16 para el call.
 */
__asm__(
    ".pushsection .text\n"
    ".globl dlsym\n"
    ".type dlsym, @function\n"
    ".p2align 4\n"
    "dlsym:\n"
    "    endbr64\n"
    "    push %rdi\n"
    "    push %rsi\n"
    "    push %rdx\n"
    "    mov 24(%rsp), %rsi\n"
    "    call bg3le_dlfix_route_dlsym\n"
    "    pop %rdx\n"
    "    pop %rsi\n"
    "    pop %rdi\n"
    "    jmp *%rax\n"
    ".size dlsym, . - dlsym\n"
    "\n"
    ".globl dlvsym\n"
    ".type dlvsym, @function\n"
    ".p2align 4\n"
    "dlvsym:\n"
    "    endbr64\n"
    "    push %rdi\n"
    "    push %rsi\n"
    "    push %rdx\n"
    "    mov 24(%rsp), %rsi\n"
    "    call bg3le_dlfix_route_dlvsym\n"
    "    pop %rdx\n"
    "    pop %rsi\n"
    "    pop %rdi\n"
    "    jmp *%rax\n"
    ".size dlvsym, . - dlvsym\n"
    ".popsection\n"
);
