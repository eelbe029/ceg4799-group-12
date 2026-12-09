#include "m6_reference.h"
#include "mon_api.h"

#include <stdio.h>
#include <string.h>

static M6_State c_monitor;

static int failures = 0;

static void compare_request(uint32_t client, int32_t role,
                           const char *request, uint64_t now_ms)
{
    int32_t c_reason = -1;
    int32_t ada_reason = -1;

    int32_t c_result =
        m6_submit(&c_monitor, client, role, request,
                  (uint32_t)strlen(request), now_ms, &c_reason);

    int32_t ada_result =
        mon_submit(client, role, request,
                   (uint32_t)strlen(request), now_ms, &ada_reason);

    if (c_result == ada_result && c_reason == ada_reason) {
        printf("[PASS] client=%u request=%s decision=%d reason=%d\n",
               client, request, c_result, c_reason);
    } else {
        printf("[FAIL] client=%u request=%s C=(%d,%d) Ada=(%d,%d)\n",
               client, request, c_result, c_reason,
               ada_result, ada_reason);
        ++failures;
    }
}

static void compare_audit(void)
{
    uint32_t i;

    if (m6_audit_count(&c_monitor) != mon_audit_count()
        || m6_audit_lost(&c_monitor) != mon_audit_lost()
        || m6_audit_total(&c_monitor) != mon_audit_total()) {
        puts("[FAIL] les compteurs d'audit C et Ada different");
        ++failures;
        return;
    }

    for (i = 0; i < mon_audit_count(); ++i) {
        mon_audit_entry ada_entry;
        uint32_t c_index =
            (c_monitor.audit_head + i) % M6_AUDIT_CAPACITY;
        M6_Audit_Entry c_entry = c_monitor.audit[c_index];

        if (!mon_audit_get(i, &ada_entry)
            || c_entry.seq != ada_entry.seq
            || c_entry.client != ada_entry.client
            || c_entry.role != ada_entry.role
            || c_entry.decision != ada_entry.decision
            || c_entry.reason != ada_entry.reason
            || c_entry.now_ms != ada_entry.now_ms) {
            printf("[FAIL] entree d'audit %u differente\n", i);
            ++failures;
            return;
        }
    }

    puts("[PASS] compteurs et entrees d'audit C/Ada identiques");
}

int main(void)
{
    uint32_t i;

    adainit();
    mon_init();
    m6_init(&c_monitor);

    puts("== Comparaison M6 : modele C et moniteur Ada ==");

    compare_request(1, M6_ROLE_OPERATOR,
                    "ouvrir.A.B.tcp.80.new", 10);
    compare_request(2, M6_ROLE_OPERATOR,
                    "ouvrir.B.A.tcp.80.new", 20);
    compare_request(3, M6_ROLE_OPERATOR,
                    "ouvrir.B.A.icmp.0.est", 30);
    compare_request(4, M6_ROLE_OPERATOR,
                    "ouvrir.A.B.tcp.80.new;", 40);
    compare_request(5, M6_ROLE_OPERATOR,
                    "ouvrir.A.B.tcp.080.new", 50);
    compare_request(6, M6_ROLE_AUDITOR,
                    "ouvrir.A.B.tcp.80.new", 60);
    compare_request(7, M6_ROLE_AUDITOR,
                    "journal", 70);
    compare_request(8, M6_ROLE_ADMIN,
                    "reinit", 80);

    puts("== Limiteur : 15 requetes du meme client ==");
    for (i = 0; i < 15; ++i) {
        compare_request(42, M6_ROLE_OPERATOR,
                        "ouvrir.A.B.tcp.80.new", 100 + i * 10);
    }

    compare_audit();

    if (failures == 0)
        puts("RESULTAT : toutes les comparaisons passent");
    else
        printf("RESULTAT : %d comparaison(s) en echec\n", failures);

    adafinal();
    return failures == 0 ? 0 : 1;
}