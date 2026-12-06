/* CEG 4799 / CSI 4539 - Projet, phase 2 (M7)
 * Harnais d'injection en C : pilote le moniteur Ada uniquement par son
 * interface C (mon_api.h). Hors SPARK.
 *
 * Protocole texte sur l'entree standard, une commande par ligne, une reponse
 * par ligne (le pilote Python run_harness.py s'en sert; on peut aussi le
 * taper a la main pour la demo) :
 *
 *   INIT                         -> OK safe=<0|1> count=<n> lost=<n> total=<n> overflow=<0|1>
 *   RESET                        -> idem
 *   STATE                        -> STATE safe=... count=... lost=... total=... overflow=...
 *   SUBMIT <client> <role> <now_ms> <hex|->
 *                                -> RESULT <ALLOW|DENY> <CAUSE> count=.. lost=.. total=.. last=<seq>/<ALLOW|DENY>/<CAUSE>
 *   AUDIT                        -> AUDIT count=.. lost=.. total=.. overflow=..
 *                                   ENTRY <i> seq=.. client=.. role=.. <ALLOW|DENY> <CAUSE> t=..   (une ligne par entree)
 *                                   END
 *   QUIT
 *
 * <hex> : octets de la requete en hexadecimal (permet NUL, octets > 127,
 * retours de ligne); « - » = requete vide.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "mon_api.h"

#define LINE_MAX_LEN (2 * MON_MAX_RAW + 128)

static const char *dec_name(int d) { return d == MON_ALLOW ? "ALLOW" : "DENY"; }

static const char *reason_name(int r)
{
    switch (r) {
    case MON_R_OK:              return "OK";
    case MON_R_INVALID_INPUT:   return "INVALID_INPUT";
    case MON_R_NOT_WHITELISTED: return "NOT_WHITELISTED";
    case MON_R_ROLE_FORBIDDEN:  return "ROLE_FORBIDDEN";
    case MON_R_POLICY_DENY:     return "POLICY_DENY";
    case MON_R_RATE_LIMIT:      return "RATE_LIMIT";
    case MON_R_AUDIT_FULL:      return "AUDIT_FULL";
    default:                    return "UNKNOWN";
    }
}

static void print_state(const char *tag)
{
    printf("%s safe=%d count=%u lost=%u total=%u overflow=%d\n", tag,
           mon_is_safe(), (unsigned)mon_audit_count(), (unsigned)mon_audit_lost(),
           (unsigned)mon_audit_total(), mon_audit_overflowed());
}

static int hexval(int c)
{
    if (c >= '0' && c <= '9') return c - '0';
    c = tolower(c);
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

/* Decode hex -> out; retourne la longueur, ou -1 si hex invalide/trop long. */
static long decode_hex(const char *hex, char *out, size_t cap)
{
    size_t n = strlen(hex), i;
    if (strcmp(hex, "-") == 0) return 0;
    if (n % 2 != 0 || n / 2 > cap) return -1;
    for (i = 0; i < n / 2; i++) {
        int hi = hexval((unsigned char)hex[2 * i]), lo = hexval((unsigned char)hex[2 * i + 1]);
        if (hi < 0 || lo < 0) return -1;
        out[i] = (char)(hi * 16 + lo);
    }
    return (long)(n / 2);
}

static void do_submit(char *args)
{
    unsigned long client;
    long role;
    char hex[LINE_MAX_LEN];   /* la ligne fait < LINE_MAX_LEN : le jeton tient */
    static char data[MON_MAX_RAW];
    unsigned long long now_ms;
    int32_t reason = -1;
    long len;
    int dec;
    mon_audit_entry last;
    uint32_t cnt;

    if (sscanf(args, "%lu %ld %llu %s", &client, &role, &now_ms, hex) != 4) {
        printf("ERROR syntaxe SUBMIT\n");
        return;
    }
    len = decode_hex(hex, data, sizeof data);
    if (len < 0) {
        printf("ERROR hex invalide ou > %u octets\n", MON_MAX_RAW);
        return;
    }
    dec = mon_submit((uint32_t)client, (int32_t)role, data, (uint32_t)len,
                     (uint64_t)now_ms, &reason);
    cnt = mon_audit_count();
    printf("RESULT %s %s count=%u lost=%u total=%u", dec_name(dec), reason_name(reason),
           (unsigned)cnt, (unsigned)mon_audit_lost(), (unsigned)mon_audit_total());
    if (cnt > 0 && mon_audit_get(cnt - 1, &last))
        printf(" last=%u/%s/%s", (unsigned)last.seq, dec_name(last.decision),
               reason_name(last.reason));
    else
        printf(" last=none");
    printf("\n");
}

static void do_audit(void)
{
    uint32_t i, n = mon_audit_count();
    mon_audit_entry e;
    print_state("AUDIT");
    for (i = 0; i < n; i++) {
        if (!mon_audit_get(i, &e)) {
            printf("ERROR entree %u illisible\n", (unsigned)i);
            continue;
        }
        printf("ENTRY %u seq=%u client=%u role=%d %s %s t=%llu\n", (unsigned)i,
               (unsigned)e.seq, (unsigned)e.client, (int)e.role, dec_name(e.decision),
               reason_name(e.reason), (unsigned long long)e.now_ms);
    }
    printf("END\n");
}

int main(void)
{
    char line[LINE_MAX_LEN];

    adainit();
    while (fgets(line, sizeof line, stdin) != NULL) {
        size_t n = strlen(line);
        while (n > 0 && (line[n - 1] == '\n' || line[n - 1] == '\r')) line[--n] = '\0';
        if (n == 0 || line[0] == '#') continue;

        if (strcmp(line, "INIT") == 0)       { mon_init();  print_state("OK"); }
        else if (strcmp(line, "RESET") == 0) { mon_reset(); print_state("OK"); }
        else if (strcmp(line, "STATE") == 0) { print_state("STATE"); }
        else if (strncmp(line, "SUBMIT ", 7) == 0) { do_submit(line + 7); }
        else if (strcmp(line, "AUDIT") == 0) { do_audit(); }
        else if (strcmp(line, "QUIT") == 0)  { break; }
        else printf("ERROR commande inconnue\n");
        fflush(stdout);
    }
    adafinal();
    return 0;
}
