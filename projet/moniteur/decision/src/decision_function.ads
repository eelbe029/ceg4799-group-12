--  CEG 4799 / CSI 4539 - Projet Lab 4-5, Phase 1 Partie B (R7)
--
--  SPARK specification of the filtering policy's decision function.
--  The policy itself is the numbered property list of R5
--  (notes/politique_R5.md) : a whitelist, default-deny policy applied to
--  the FORWARD chain of the isolated course router, translated into
--  stateful Netfilter rules at R6 (scripts/charger_parefeu.sh).
--
--  This function is the *abstract* policy : it decides the same thing the
--  router's rule chain decides, expressed over a Request record instead of
--  a raw packet. It is reused unchanged by the policy monitor at phase 2
--  (section 2.4 of the project statement) : the monitor replaces "packet
--  observed on the wire" with "request received from a client", but calls
--  the same Decide function.
--
--  Properties proved by GNATprove (R7) :
--    1. Absence of runtime error (flow + prove, --level=2, no pragma
--       Suppress, no dynamic allocation).
--    2. Refusal of every request outside the policy, expressed as the
--       postcondition of Decide : (Decide (R) = Allow) = Is_Authorized (R).
--       Is_Authorized is itself the whitelist, written as a boolean
--       function so the postcondition is an equivalence, not merely an
--       implication : Decide can never ACCEPT more than the policy
--       authorizes, and can never REFUSE something the policy authorizes.

package Decision_Function
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------
   --  Request model
   ---------------------------------------------------------------------

   --  The two course networks (R5 scope), plus Zone_Other for any address
   --  outside them (the policy never authorizes traffic to or from an
   --  address that is in neither network).
   type Network_Zone is (Zone_A, Zone_B, Zone_Other);

   --  Protocols distinguished by the policy. Only P2 (HTTP) names one;
   --  everything else is collapsed into Other_Protocol so that the
   --  decision function stays total over every packet the router can see.
   type Protocol_Kind is (TCP, UDP, ICMP, Other_Protocol);

   --  Connection state as reported by conntrack on the router (the same
   --  states named in R6 : --ctstate NEW / ESTABLISHED,RELATED). Invalid
   --  is the fourth conntrack state (malformed or out-of-window segments) ;
   --  the rules never grant it a special case, so it must fall through to
   --  default-deny like any other unmatched state.
   type Conn_State is (New_State, Established_State, Related_State,
                        Invalid_State);

   --  Destination port of the request (0 .. 65535, the full TCP/UDP range).
   subtype Port_Number is Natural range 0 .. 65535;

   --  A single forwarded request, as seen by the router.
   type Request is record
      Src      : Network_Zone;
      Dst      : Network_Zone;
      Proto    : Protocol_Kind;
      Dst_Port : Port_Number;
      State    : Conn_State;
   end record;

   type Decision is (Allow, Deny);

   ---------------------------------------------------------------------
   --  Policy, as an executable specification (R5 properties, by number)
   ---------------------------------------------------------------------

   --  P2 : a new HTTP connection into Network B is authorized only when
   --  it originates in Network A.
   function Is_New_Http_A_To_B (R : Request) return Boolean is
     (R.State = New_State
      and then R.Src = Zone_A
      and then R.Dst = Zone_B
      and then R.Proto = TCP
      and then R.Dst_Port = 80)
   with Global => null;

   --  P3 : established or related traffic of an already-authorized
   --  connection is let through in both directions.
   function Is_Established_Or_Related (R : Request) return Boolean is
     (R.State = Established_State or else R.State = Related_State)
   with Global => null;

   --  The complete whitelist (P1 default-deny is "anything else") :
   --  P2 or P3. P4 (no new connection from B to A) and P5 (no other
   --  forwarded service) hold because neither disjunct authorizes them :
   --  a new request from B, or a new request to any port/protocol other
   --  than TCP/80, satisfies neither Is_New_Http_A_To_B nor
   --  Is_Established_Or_Related, and is therefore outside the policy.
   function Is_Authorized (R : Request) return Boolean is
     (Is_New_Http_A_To_B (R) or else Is_Established_Or_Related (R))
   with Global => null;

   ---------------------------------------------------------------------
   --  Decision subprogram
   ---------------------------------------------------------------------

   --  Decides a single request. The two branches are tested in the same
   --  order as the router's rule chain (R6) : established/related first
   --  (P3), then the new-HTTP-A-to-B exception (P2), default deny last
   --  (P1, P4, P5) - so R8's rule-order comparison has a like-for-like
   --  abstract function to compare the deployed rules against.
   --
   --  Global  : reads and writes no global state (the only input is R,
   --            the only output is the function's result).
   --  Post    : Allow exactly when the policy authorizes the request.
   --            This single equivalence proves both directions at once :
   --            nothing outside the policy is ever allowed, and nothing
   --            the policy authorizes is ever refused.
   function Decide (R : Request) return Decision
   with
     Global => null,
     Post   => (Decide'Result = Allow) = Is_Authorized (R);

end Decision_Function;
