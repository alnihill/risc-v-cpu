#include "common.h"

#define MCAUSE_ECALL_M   11u

#define SYS_PUTNUM        1u
#define SYS_PUTSTR        4u
#define SYS_GETNUM        5u
#define SYS_EXIT         10u
#define SYS_PUTCHAR      11u
#define SYS_CLOSEFILE    57u
#define SYS_READFILE     63u
#define SYS_WRITEFILE    64u
#define SYS_OPENFILE   1024u

extern void shell_main(void) __attribute__((noreturn));
static void exit_to_shell(void);

static inline uint32_t csr_read_mcause(void)
{
    uint32_t v;
    __asm__ volatile("csrr %0, mcause" : "=r"(v));
    return v;
}

static inline uint32_t csr_read_mepc(void)
{
    uint32_t v;
    __asm__ volatile("csrr %0, mepc" : "=r"(v));
    return v;
}

static inline void csr_write_mepc(uint32_t v)
{
    __asm__ volatile("csrw mepc, %0" :: "r"(v));
}

static uint8_t handle_open[16]; // File handle -1 is reserved for the loader.
static uint32_t handle_sizes[16];
static uint32_t handle_modes[16];

__attribute__((noinline, section(".text")))
uint32_t open_file(const char *path, uint32_t mode)
{
    if (mode != 0 && mode != 1 && mode != 9) {
        return (uint32_t)-1;
    }

    uint32_t handle = 0;
    while (handle < 16 && handle_open[handle]) {
        handle++;
    }
    if (handle >= 16) {
        return (uint32_t)-1;
    }

    unsigned int i = 0;
    while (*path && i < 255) {
        *(volatile char*)(FILEMAP_PATH + i) = *path;
        i++;
        path++;
    }
    *(volatile char*)(FILEMAP_PATH + i) = '\0';

    // Write the file handle/slot we want
    *(volatile unsigned int*)(FILEMAP_HANDLE) = handle;
    
    // Remember our open mode
    handle_modes[handle] = mode;

    // Tell the file mapper componenent to do its job
    switch (mode) {
        case 0: // read-only
            *(volatile unsigned int*)(FILEMAP_COMMAND) = 1;
            break;
        case 1: // write-only
            *(volatile unsigned int*)(FILEMAP_COMMAND) = 2;
            break;
        case 9: // append
            *(volatile unsigned int*)(FILEMAP_COMMAND) = 3;
            break;
    }    

    // We get our size:
    handle_sizes[handle] = *(volatile unsigned int*)(FILEMAP_SIZE);

    uint32_t err = *(volatile unsigned int*)(FILEMAP_ERROR);

    // Now go back to the loader's handle so that loaded programs can properly run
    *(volatile unsigned int*)(FILEMAP_HANDLE) = -1;

    if (err == 1) {
        handle_open[handle] = 1;
        return handle;
    } else {
        return (uint32_t)-1;
    }
}

__attribute__((noinline, section(".text")))
uint32_t read_file(uint32_t handle, uint8_t *buffer, uint32_t len)
{
    if (handle >= 16 || !handle_open[handle] || handle_modes[handle] != 0) {
        return 0;
    }

    uint32_t to_read = len;
    if (to_read > handle_sizes[handle]) {
        to_read = handle_sizes[handle];
    }

    // Bounce chunks through kernel stack since buffer may live in 0x04000000+ (handle -1).
    uint8_t tmp[64];
    uint32_t offset = 0;
    while (offset < to_read) {
        uint32_t chunk = to_read - offset;
        if (chunk > sizeof(tmp)) {
            chunk = sizeof(tmp);
        }

        *(volatile unsigned int*)(FILEMAP_HANDLE) = handle;
        for (uint32_t i = 0; i < chunk; i++) {
            tmp[i] = ((volatile uint8_t*)FILEMAP_BUFFER)[offset + i];
        }

        *(volatile unsigned int*)(FILEMAP_HANDLE) = -1;
        __asm__ volatile("" ::: "memory");
        for (uint32_t i = 0; i < chunk; i++) {
            buffer[offset + i] = tmp[i];
        }

        offset += chunk;
    }
    buffer[to_read] = '\0';

    return to_read;
}

__attribute__((noinline, section(".text")))
static uint32_t write_file(uint32_t handle, const uint8_t *buffer, uint32_t len)
{
    if (handle >= 16 || !handle_open[handle]) {
        return 0;
    }

    uint32_t base;
    if (handle_modes[handle] == 1) { // write-only
        base = 0;
    } else if (handle_modes[handle] == 9) { // append
        base = handle_sizes[handle];
    } else {
        return 0;
    }

    uint32_t new_size = base + len;

    // Change the len!
    *(volatile unsigned int*)(FILEMAP_HANDLE) = handle;
    *(volatile unsigned int*)(FILEMAP_SIZE) = new_size;

    // Now that we have our space set aside, write to it!
    // Bounce chunks through kernel stack since buffer may live in 0x04000000+ (handle -1).
    uint8_t tmp[64];
    uint32_t offset = 0;
    while (offset < len) {
        *(volatile unsigned int*)(FILEMAP_HANDLE) = -1;
        __asm__ volatile("" ::: "memory");

        uint32_t chunk = len - offset;
        if (chunk > sizeof(tmp)) {
            chunk = sizeof(tmp);
        }

        for (uint32_t i = 0; i < chunk; i++) {
            tmp[i] = buffer[offset + i];
        }
        __asm__ volatile("" ::: "memory");

        *(volatile unsigned int*)(FILEMAP_HANDLE) = handle;
        for (uint32_t i = 0; i < chunk; i++) {
            ((volatile uint8_t*)FILEMAP_BUFFER)[base + offset + i] = tmp[i];
        }

        offset += chunk;
    }

    // Do our write!
    *(volatile unsigned int*)(FILEMAP_COMMAND) = 4;

    uint32_t err = *(volatile unsigned int*)(FILEMAP_ERROR);

    // Reset our handle to the loader reserved one:
    *(volatile unsigned int*)(FILEMAP_HANDLE) = -1;

    if (err == 1) {
        handle_sizes[handle] = new_size;
        return len;
    }
    return 0;
}

__attribute__((noinline, section(".text")))
void close_file(uint32_t handle)
{
    if (handle < 16) {
        handle_open[handle] = 0;
    }
}

__attribute__((section(".text.firmware.predebug"), used))
static uint32_t trap_dispatch(uint32_t arg0, uint32_t arg1, uint32_t arg2, uint32_t arg3, uint32_t arg4, uint32_t arg5, uint32_t arg6, uint32_t syscall_num)
{
    uint32_t cause = csr_read_mcause();
    if (cause != MCAUSE_ECALL_M) {
        print_str("\nTrap: mcause=");
        print_uint32(cause);
        print_str(" mepc=");
        print_uint32(csr_read_mepc());
        print_str("\n");
        for (;;) { }
    }

    uint32_t result = arg0;

    switch (syscall_num) {
    case SYS_PUTCHAR:
        print_char((uint8_t)arg0);
        break;
    case SYS_PUTSTR:
        print_str((const char *)arg0);
        break;
    case SYS_EXIT:
        print_char('\n'); // Doesn't hurt to add a newline so programs that don't terminate with one don't punish the system.
        csr_write_mepc((uint32_t)&exit_to_shell);
        return result;
    case SYS_GETNUM:
        result = read_number();
        break;
    case SYS_PUTNUM:
        print_int32((int32_t)arg0);
        break;
    case SYS_OPENFILE:
        result = open_file((char*)arg0, (uint32_t)arg1);
        break;
    case SYS_READFILE:
        result = read_file(arg0, (uint8_t*)arg1, arg2);
        break;
    case SYS_WRITEFILE:
        result = write_file(arg0, (uint8_t*)arg1, arg2);
        break;
    case SYS_CLOSEFILE:
        close_file(arg0);
        break;
    default:
        break;
    }

    csr_write_mepc(csr_read_mepc() + 4);
    return result;
}

__attribute__((naked, section(".text.firmware.predebug"), used))
static void exit_to_shell(void)
{
    __asm__ volatile(
        "la   sp, _stack_top\n"
        "tail shell_main\n"
    );
}

__attribute__((naked, aligned(4), section(".text.firmware.predebug"), used))
void trap_handler(void)
{
    __asm__ volatile(
        "sw   sp, %lo(_trap_sp)(zero)\n"
        "la   sp, _kernel_stack_top\n"
        "addi sp, sp, -60\n"
        "sw   ra, 0(sp)\n"
        "sw   a1, 4(sp)\n"
        "sw   a2, 8(sp)\n"
        "sw   a3, 12(sp)\n"
        "sw   a4, 16(sp)\n"
        "sw   a5, 20(sp)\n"
        "sw   a6, 24(sp)\n"
        "sw   a7, 28(sp)\n"
        "sw   t0, 32(sp)\n"
        "sw   t1, 36(sp)\n"
        "sw   t2, 40(sp)\n"
        "sw   t3, 44(sp)\n"
        "sw   t4, 48(sp)\n"
        "sw   t5, 52(sp)\n"
        "sw   t6, 56(sp)\n"
        "call trap_dispatch\n"
        "lw   ra, 0(sp)\n"
        "lw   a1, 4(sp)\n"
        "lw   a2, 8(sp)\n"
        "lw   a3, 12(sp)\n"
        "lw   a4, 16(sp)\n"
        "lw   a5, 20(sp)\n"
        "lw   a6, 24(sp)\n"
        "lw   a7, 28(sp)\n"
        "lw   t0, 32(sp)\n"
        "lw   t1, 36(sp)\n"
        "lw   t2, 40(sp)\n"
        "lw   t3, 44(sp)\n"
        "lw   t4, 48(sp)\n"
        "lw   t5, 52(sp)\n"
        "lw   t6, 56(sp)\n"
        "lw   sp, %lo(_trap_sp)(zero)\n"
        "mret\n"
    );
}

__attribute__((naked, section(".text.firmware.entry"), used))
void _firmware_start(void)
{
    __asm__ volatile(
        "la   sp, _stack_top\n"
        "la   t0, trap_handler\n"
        "csrw mtvec, t0\n"
        "tail shell_main\n"
    );
}

__asm__(
    ".pushsection .debug_rom, \"ax\", @progbits\n"
    ".global debug_entry\n"
    "debug_entry:\n"
    "park_loop:\n"
    "    j park_loop\n"
    ".global debug_resume\n"
    "debug_resume:\n"
    "    dret\n"
    ".popsection\n"
);
