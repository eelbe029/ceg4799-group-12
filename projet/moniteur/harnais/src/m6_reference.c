#include "m6_reference.h"

#include <limits.h>
#include <string.h>

enum {
    CMD_NONE = 0,
    CMD_OPEN,
    CMD_STATUS,
    CMD_JOURNAL,
    CMD_RESET
};

enum {
    STATE_NEW = 0,
    STATE_ESTABLISHED,
    STATE_RELATED
};

typedef struct {
    int command;
    int src_a;
    int dst_b;
    int tcp;
    unsigned port;
    int state;
} Parsed_Request;

static int is_allowed_char(unsigned char c)
{
    return (c >= 'a' && c <= 'z')
        || (c >= 'A' && c <= 'Z')
        || (c >= '0' && c <= '9')
        || c == '_'
        || c == '-'
        || c == '.';
}

static int same_text(const char *a, const char *b)
{
    return strcmp(a, b) == 0;
}

static int parse_request(const char *data, uint32_t len,
                         Parsed_Request *parsed)
{
    char buffer[257];
    char *fields[6];
    unsigned field_count = 1;
    unsigned i;

    memset(parsed, 0, sizeof(*parsed));

    if (data == NULL || len == 0 || len > 256)
        return M6_REASON_INVALID_INPUT;

    for (i = 0; i < len; ++i) {
        if (!is_allowed_char((unsigned char)data[i]))
            return M6_REASON_INVALID_INPUT;
    }

    memcpy(buffer, data, len);
    buffer[len] = '\0';
    fields[0] = buffer;

    for (i = 0; i < len; ++i) {
        if (buffer[i] == '.') {
            if (field_count >= 6)
                return M6_REASON_NOT_WHITELISTED;

            buffer[i] = '\0';
            fields[field_count++] = &buffer[i + 1];
        }
    }

    for (i = 0; i < field_count; ++i) {
        if (fields[i][0] == '\0')
            return M6_REASON_NOT_WHITELISTED;
    }

    if (field_count == 1) {
        if (same_text(fields[0], "etat")) {
            parsed->command = CMD_STATUS;
            return M6_REASON_OK;
        }
        if (same_text(fields[0], "journal")) {
            parsed->command = CMD_JOURNAL;
            return M6_REASON_OK;
        }
        if (same_text(fields[0], "reinit")) {
            parsed->command = CMD_RESET;
            return M6_REASON_OK;
        }
        return M6_REASON_NOT_WHITELISTED;
    }

    if (field_count != 6 || !same_text(fields[0], "ouvrir"))
        return M6_REASON_NOT_WHITELISTED;

    if (same_text(fields[1], "A"))
        parsed->src_a = 1;
    else if (!same_text(fields[1], "B"))
        return M6_REASON_NOT_WHITELISTED;

    if (same_text(fields[2], "B"))
        parsed->dst_b = 1;
    else if (!same_text(fields[2], "A"))
        return M6_REASON_NOT_WHITELISTED;

    if (same_text(fields[3], "tcp"))
        parsed->tcp = 1;
    else if (!same_text(fields[3], "udp")
             && !same_text(fields[3], "icmp"))
        return M6_REASON_NOT_WHITELISTED;

    {
        size_t digits = strlen(fields[4]);
        unsigned value = 0;

        if (digits == 0 || digits > 5)
            return M6_REASON_NOT_WHITELISTED;
        if (digits > 1 && fields[4][0] == '0')
            return M6_REASON_NOT_WHITELISTED;

        for (i = 0; i < digits; ++i) {
            unsigned char c = (unsigned char)fields[4][i];
            if (c < '0' || c > '9')
                return M6_REASON_NOT_WHITELISTED;
            value = value * 10u + (unsigned)(c - '0');
        }

        if (value > 65535u)
            return M6_REASON_NOT_WHITELISTED;

        parsed->port = value;
    }

    if (same_text(fields[5], "new"))
        parsed->state = STATE_NEW;
    else if (same_text(fields[5], "est"))
        parsed->state = STATE_ESTABLISHED;
    else if (same_text(fields[5], "rel"))
        parsed->state = STATE_RELATED;
    else
        return M6_REASON_NOT_WHITELISTED;

    parsed->command = CMD_OPEN;
    return M6_REASON_OK;
}

static int permitted(int32_t role, int command)
{
    if (role == M6_ROLE_OPERATOR)
        return command == CMD_OPEN || command == CMD_STATUS;

    if (role == M6_ROLE_AUDITOR)
        return command == CMD_STATUS || command == CMD_JOURNAL;

    if (role == M6_ROLE_ADMIN)
        return command != CMD_NONE;

    return 0;
}

static void append_audit(M6_State *m, uint32_t client, int32_t role,
                         int32_t decision, int32_t reason, uint64_t now_ms)
{
    uint32_t index;
    M6_Audit_Entry entry;

    ++m->audit_total;

    entry.seq = m->audit_total;
    entry.client = client;
    entry.role = role;
    entry.decision = decision;
    entry.reason = reason;
    entry.now_ms = now_ms;

    if (m->audit_count < M6_AUDIT_CAPACITY) {
        index = (m->audit_head + m->audit_count) % M6_AUDIT_CAPACITY;
        m->audit[index] = entry;
        ++m->audit_count;
    } else {
        m->audit[m->audit_head] = entry;
        m->audit_head = (m->audit_head + 1) % M6_AUDIT_CAPACITY;
        ++m->audit_lost;
    }
}

void m6_init(M6_State *m)
{
    if (m == NULL)
        return;

    memset(m, 0, sizeof(*m));
    m->initialized = 1;
}

void m6_reset(M6_State *m)
{
    m6_init(m);
}

int32_t m6_submit(M6_State *m, uint32_t client, int32_t role,
                  const char *data, uint32_t len, uint64_t now_ms,
                  int32_t *reason)
{
    int32_t decision = M6_DENY;
    int32_t result_reason = M6_REASON_INVALID_INPUT;
    int rate_limited = 0;
    Parsed_Request parsed;
    uint8_t *active;
    uint8_t *requests;
    uint64_t *window_start;

    if (reason != NULL)
        *reason = M6_REASON_INVALID_INPUT;

    if (m == NULL || reason == NULL || !m->initialized
        || client >= M6_MAX_CLIENTS)
        return M6_DENY;

    if (m->audit_total >= (uint32_t)INT_MAX) {
        *reason = M6_REASON_AUDIT_FULL;
        return M6_DENY;
    }

    active = &m->rate_active[client];
    requests = &m->rate_requests[client];
    window_start = &m->rate_window_start[client];

    if (!*active) {
        *active = 1;
        *window_start = now_ms;
        *requests = 1;
    } else if (now_ms >= *window_start
               && now_ms - *window_start >= 1000u) {
        *window_start = now_ms;
        *requests = 1;
    } else if (*requests < 10u) {
        ++(*requests);
    } else {
        rate_limited = 1;
    }

    if (rate_limited) {
        result_reason = M6_REASON_RATE_LIMIT;
    } else {
        result_reason = parse_request(data, len, &parsed);

        if (result_reason == M6_REASON_OK) {
            if (!permitted(role, parsed.command)) {
                result_reason = M6_REASON_ROLE_FORBIDDEN;
            } else if (parsed.command == CMD_OPEN) {
                if (parsed.state != STATE_NEW
                    || (parsed.src_a && parsed.dst_b && parsed.tcp
                        && parsed.port == 80u)) {
                    decision = M6_ALLOW;
                    result_reason = M6_REASON_OK;
                } else {
                    result_reason = M6_REASON_POLICY_DENY;
                }
            } else {
                decision = M6_ALLOW;
                result_reason = M6_REASON_OK;
            }
        }
    }

    append_audit(m, client, role, decision, result_reason, now_ms);
    *reason = result_reason;
    return decision;
}

uint32_t m6_audit_count(const M6_State *m)
{
    return m == NULL ? 0u : m->audit_count;
}

uint32_t m6_audit_lost(const M6_State *m)
{
    return m == NULL ? 0u : m->audit_lost;
}

uint32_t m6_audit_total(const M6_State *m)
{
    return m == NULL ? 0u : m->audit_total;
}