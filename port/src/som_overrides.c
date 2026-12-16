/* Shadow of Memories - hand-written replacements for recompiled functions.
 *
 * regen.sh passes this file to the recompiler (--exclude-manual), so the
 * generated body of each function defined here is skipped.
 * A function is entered with its guest return address on top of the guest
 * stack and pops it (plus any stdcall arguments) before returning. */
#define RECOMP_GENERATED_CODE
#include "recomp/gen/recomp_funcs.h"
#include <stdio.h>
#include <string.h>
#include <math.h>
#include <emmintrin.h>

__declspec(dllimport) void __stdcall Sleep(unsigned long ms);
__declspec(dllimport) int __stdcall QueryUnbiasedInterruptTime(unsigned long long *t);
void nv2a_pb_set_semaphore_target(uint32_t guest_va);   /* nv2a_backend.h */

/* Direct3D 8, XDK 4627 (not LTCG) */
#define D3D_DEVICE_PTR   0x003E3460u
#define DEV_FENCE_NEWEST 0x30u          /* next fence D3D will issue */
#define NV_USER_PUT      0xFD800040u    /* the GPU's push buffer pointers */
#define NV_USER_GET      0xFD800044u
#define DEV_SEMAPHORE    0x34u          /* pointer to the GPU's progress word */

/* D3D's BlockOnTime: stdcall (fence, flags), ret 8.
 *
 * The pushbuffer executor is the GPU here: tell it where the word lives that
 * BACK_END_WRITE_SEMAPHORE_RELEASE writes, then wait for it to reach the
 * fence. A release counts as lost when the executor has been idle (GET at PUT)
 * for 250 ms without writing it, or has stood still for 5 s: returning early
 * while it is only slow would let D3D overwrite commands it has not read. */
void sub_003DA020(void)
{
    static uint32_t s_sem_va;
    uint32_t fence = MEM32(esp + 4);
    uint32_t dev = MEM32(D3D_DEVICE_PTR);
    uint32_t sem_va = MEM32(dev + DEV_SEMAPHORE);
    uint32_t newest = MEM32(dev + DEV_FENCE_NEWEST);

    if (sem_va != s_sem_va) {
        s_sem_va = sem_va;
        nv2a_pb_set_semaphore_target(sem_va);
        fprintf(stderr, "[D3D] GPU semaphore at 0x%08X\n", sem_va);
    }
    if (newest - fence < newest - MEM32(sem_va)) {
        unsigned long long now, moved, start;
        uint32_t sem, get, put, last_sem = MEM32(sem_va), last_get = MEM32(NV_USER_GET);

        if (fence == newest) {          /* its release is not submitted yet */
            PUSH32(esp, 0);
            PUSH32(esp, 0x003DA04Fu);
            sub_003D9F70();             /* SetFence(0) + KickOff, ret 4 */
        }
        QueryUnbiasedInterruptTime(&start);     /* 100 ns; stops in sleep */
        moved = start;
        for (;;) {
            get = MEM32(NV_USER_GET);
            put = MEM32(NV_USER_PUT);
            sem = MEM32(sem_va);        /* written before GET moves */
            newest = MEM32(dev + DEV_FENCE_NEWEST);
            if (newest - fence >= newest - sem)
                break;
            QueryUnbiasedInterruptTime(&now);
            if (sem != last_sem || get != last_get) {
                last_sem = sem; last_get = get;
                moved = now;
            }
            if (now - moved > (get == put ? 2500000ull : 50000000ull)) {
                static int s_warned;
                if (s_warned < 20) {
                    s_warned++;
                    fprintf(stderr, "[D3D] fence wait gave up: fence=%08X newest=%08X gpu=%08X"
                            " get=%08X put=%08X\n", fence, newest, sem, get, put);
                }
                break;
            }
            Sleep(0);
        }
    }
    esp += 12;                          /* return address + 2 arguments */
}

/* fmod and its register form _CIfmod.
 *
 * The CRT classifies the operands and jumps through a table of small handlers
 * that share one stack frame (0x00514574). The one for fmod(0, y), 0x00395D00,
 * is only reachable through that table and was not lifted; the call failed and
 * left two values on the FPU stack. The C library's fmod gives the same
 * results. */
/* st1 = x, st0 = y */
void sub_00394052(void)
{
    double y = g_fp_stack[g_fp_top & 7];
    double x = g_fp_stack[(g_fp_top + 1) & 7];
    g_fp_top = (g_fp_top + 1) & 7;
    g_fp_stack[g_fp_top] = fmod(x, y);
    esp += 4;
}

/* double fmod(double x, double y) */
void sub_00394048(void)
{
    double x, y;
    memcpy(&x, (const void *)XBOX_PTR(esp + 4), 8);
    memcpy(&y, (const void *)XBOX_PTR(esp + 12), 8);
    g_fp_top = (g_fp_top + 7) & 7;
    g_fp_stack[g_fp_top] = fmod(x, y);
    esp += 4;
}

/* D3D's KickOff: ecx = device.
 *
 * The original first asks the memory controller to flush its write-combine
 * buffer (PFB 0x100410 bit 16) and spins until that is done. The thread that
 * answers is the one running the push buffer, so on this host the title waited
 * for the batch before this one to be drawn and the two never overlapped.
 * A fence does the flush's job here. Everything else is as in the original. */
void sub_003D9E80(void)
{
    uint32_t dev = ecx, flags = MEM32(dev + 8), put, usr;

    put = (flags & 4) ? MEM32(dev + 0x35C) : MEM32(dev);
    MEM32(dev + 0x2C) = put;
    if (flags & 0x2000) {               /* no GPU to kick: shadow registers */
        usr = 0x003E3458u - 0x40u;
        MEM32(dev + 0x23BC) = usr;
        MEM32(usr + 0x40) = MEM32(dev) & 0x0FFFFFFFu;
        MEM32(usr + 0x44) = MEM32(dev) & 0x0FFFFFFFu;
        MEM32(MEM32(dev + DEV_SEMAPHORE)) = MEM32(dev + DEV_FENCE_NEWEST) - 2;
        MEM32(dev + 0x257C) = MEM32(dev + 0x2C10);
        MEM32(dev + 0x2BD8) = MEM32(dev + 0x40);
        edx = MEM32(dev + 0x40);
        eax = dev;
    } else {
        _mm_mfence();
        edx = put & 0x0FFFFFFFu;
        MEM32(MEM32(dev + 0x23BC) + 0x40) = edx;
        eax = MEM32(0x003E3464u);
        if (eax) {                      /* a debugger wants each kick finished */
            do {
                PUSH32(esp, 0x003D9EF5u);
                sub_003D68F0();
            } while (eax);
            MEM32(dev + 8) |= 0x2000;
        }
    }
    ecx = dev;
    esp += 4;
}
