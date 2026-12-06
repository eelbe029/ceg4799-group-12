/* CEG 4799 / CSI 4539 - Projet, phase 2 (M7)
 * Frontiere C du moniteur : fonctions exportees par Ada (Convention => C)
 * depuis le paquet mince Monitor_C_API. Le harnais n'utilise QUE ces
 * fonctions : il reste hors SPARK, derriere l'interface du composant.
 * Voir ../../INTERFACE.md pour la semantique.
 */
#ifndef MON_API_H
#define MON_API_H

#include <stdint.h>

/* Decisions */
#define MON_ALLOW 0
#define MON_DENY  1

/* Roles (hors bande, jamais lus dans la requete) */
#define MON_ROLE_OPERATEUR 0
#define MON_ROLE_AUDITEUR  1
#define MON_ROLE_ADMIN     2

/* Causes */
#define MON_R_OK              0
#define MON_R_INVALID_INPUT   1
#define MON_R_NOT_WHITELISTED 2
#define MON_R_ROLE_FORBIDDEN  3
#define MON_R_POLICY_DENY     4
#define MON_R_RATE_LIMIT      5
#define MON_R_AUDIT_FULL      6

/* Limites partagees avec le coeur */
#define MON_MAX_REQUEST 256u   /* M1 : longueur bornee */
#define MON_MAX_RAW     1024u  /* plus grande entree brute acceptee par l'interface */
#define MON_AUDIT_CAP   256u   /* M3 : capacite de la file */

/* Une entree du journal d'audit, telle que vue cote C. */
typedef struct {
    uint32_t seq;       /* numero d'ordre global, 1 = premiere decision depuis init */
    uint32_t client;
    int32_t  role;
    int32_t  decision;  /* MON_ALLOW / MON_DENY */
    int32_t  reason;    /* MON_R_* */
    uint64_t now_ms;    /* horodatage fourni par l'appelant */
} mon_audit_entry;

void     mon_init(void);
void     mon_reset(void);
int      mon_is_safe(void);

/* data : octets bruts du client (non termines par NUL, peuvent contenir NUL),
 * len <= MON_MAX_RAW (au-dela, l'interface refuse INVALID_INPUT sans copier).
 * Retour : MON_ALLOW ou MON_DENY; *reason recoit la cause. */
int      mon_submit(uint32_t client, int32_t role,
                    const char *data, uint32_t len,
                    uint64_t now_ms, int32_t *reason);

uint32_t mon_audit_count(void);       /* entrees conservees (<= MON_AUDIT_CAP) */
uint32_t mon_audit_lost(void);        /* entrees perdues ou ecrasees, signalees */
uint32_t mon_audit_total(void);       /* decisions consignees ou tentees depuis init */
int      mon_audit_overflowed(void);  /* 1 des qu'un debordement a eu lieu */
int      mon_audit_get(uint32_t index, mon_audit_entry *out); /* 0 = plus ancienne; retour 1 si ok */

/* Elaboration Ada (fournies par le binder gnatbind). */
extern void adainit(void);
extern void adafinal(void);

#endif
