#ifndef M6_REFERENCE_H
#define M6_REFERENCE_H

#include <stdint.h>

#define M6_MAX_CLIENTS 65536u
#define M6_AUDIT_CAPACITY 256u

#define M6_ALLOW 0
#define M6_DENY 1

#define M6_ROLE_OPERATOR 0
#define M6_ROLE_AUDITOR 1
#define M6_ROLE_ADMIN 2

#define M6_REASON_OK 0
#define M6_REASON_INVALID_INPUT 1
#define M6_REASON_NOT_WHITELISTED 2
#define M6_REASON_ROLE_FORBIDDEN 3
#define M6_REASON_POLICY_DENY 4
#define M6_REASON_RATE_LIMIT 5
#define M6_REASON_AUDIT_FULL 6

typedef struct {
    uint32_t seq;
    uint32_t client;
    int32_t role;
    int32_t decision;
    int32_t reason;
    uint64_t now_ms;
} M6_Audit_Entry;

typedef struct {
    int initialized;

    uint8_t rate_active[M6_MAX_CLIENTS];
    uint8_t rate_requests[M6_MAX_CLIENTS];
    uint64_t rate_window_start[M6_MAX_CLIENTS];

    M6_Audit_Entry audit[M6_AUDIT_CAPACITY];
    uint32_t audit_head;
    uint32_t audit_count;
    uint32_t audit_lost;
    uint32_t audit_total;
} M6_State;

void m6_init(M6_State *m);
void m6_reset(M6_State *m);

int32_t m6_submit(
    M6_State *m,
    uint32_t client,
    int32_t role,
    const char *data,
    uint32_t len,
    uint64_t now_ms,
    int32_t *reason
);

uint32_t m6_audit_count(const M6_State *m);
uint32_t m6_audit_lost(const M6_State *m);
uint32_t m6_audit_total(const M6_State *m);

#endif