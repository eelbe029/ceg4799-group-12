# Fonctions communes, sourcees par les scripts du volet reseau.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$HERE/bench.env"

# Verifie que le banc tourne avant de commencer.
for c in "$HOST_A" "$ROUTER" "$HOST_1"; do
  docker inspect -f '{{.State.Running}}' "$c" 2>/dev/null | grep -q true \
    || { echo "Conteneur $c absent : lancer « cd $HERE/Labsetup && dcbuild && dcup -d »." >&2; exit 1; }
done

# Patte interne du routeur (celle qui porte 192.168.60.11), ex. eth1.
if [ -z "${CAP_IF:-}" ]; then
  CAP_IF=$(docker exec "$ROUTER" ip -o -4 addr show | awk -v ip="$IP_R_INT/" 'index($4, ip)==1 {print $2}')
  CAP_IF=${CAP_IF%%@*}
fi
[ -n "$CAP_IF" ] || { echo "Interface interne du routeur introuvable; fixer CAP_IF dans bench.env." >&2; exit 1; }

mkdir -p "$HERE/captures" "$HERE/traces"
