# R5 ? Filtering policy

## Scope

The IPv4 firewall is applied to the FORWARD chain on the isolated course router.
Network A: 10.9.0.0/24.
Network B: 192.168.60.0/24.
Example authorized service: HTTP/TCP port 80 from A to B.
Confirm that this service is actually required by the team's R2 scenarios.

## Numbered properties

P1. Deny by default any forwarded packet that is not explicitly authorized, and
    log denied packets.

P2. Permit a new TCP connection to port 80 in Network B only when it originates
    in Network A.

P3. Permit ESTABLISHED or RELATED packets belonging to an already authorized
    connection.

P4. Do not permit a new connection from Network B to Network A.

P5. Do not permit any other forwarded service or traffic between these networks.

## Comparison and choice

A blacklist permits traffic by default and blocks only services already known to
be unsafe. An unknown or forgotten service may therefore remain reachable.
A whitelist denies traffic by default and permits only services explicitly
required by the policy. We choose the whitelist because it follows P1, P2 and P5.

A stateless filter evaluates each packet independently. It needs separate return
rules and can accidentally allow unsolicited return packets. A stateful filter
tracks connections and can allow ESTABLISHED/RELATED return traffic while
blocking new connections that the policy does not authorize. We choose stateful
filtering to implement P3 and P4.
