#!/bin/sh
# R6 ? Netfilter rules implementing R5.
# Run only inside the isolated course router container.
set -eu

# Reset the project's FORWARD rules before reloading this policy.
iptables -F FORWARD

# P1: refuse forwarded traffic by default.
iptables -P FORWARD DROP

# P3: allow return traffic for an already authorized connection.
iptables -A FORWARD \
  -m conntrack --ctstate ESTABLISHED,RELATED \
  -m comment --comment "R5-P3 established-related return" \
  -j ACCEPT

# P2: example ? allow new HTTP connections from Network A to Network B.
iptables -A FORWARD \
  -s 10.9.0.0/24 -d 192.168.60.0/24 \
  -p tcp --dport 80 \
  -m conntrack --ctstate NEW \
  -m comment --comment "R5-P2 HTTP A to B" \
  -j ACCEPT

# P1: log packets not accepted by the rules above.
iptables -A FORWARD \
  -m comment --comment "R5-P1 log denied traffic" \
  -j LOG --log-prefix "FW-DROP " --log-level 4

# P1, P4, P5: deny everything else.
iptables -A FORWARD \
  -m comment --comment "R5-P1-P4-P5 default deny" \
  -j DROP
