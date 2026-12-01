--  CEG 4799 / CSI 4539 - Projet Lab 4-5, Phase 1 Partie B
--  Non-SPARK harness (SPARK_Mode => Off) : prints, for a fixed table of
--  test requests, the decision computed by the proven Decision_Function.
--
--  This is the "expected" column of R8's conformity table
--  (notes/R8_conformite.md). The "observed" column is produced separately
--  by replaying the same twelve packets through the real router (R6
--  rules, on the SEED bench) with scripts/r8_conformite.py, because the
--  abstract function proved here has no access to the deployed Netfilter
--  configuration (R8's whole point).
--
--  Build : gprbuild -P ../decision.gpr
--  Run   : ./bin/test_decision

with Ada.Text_IO; use Ada.Text_IO;
with Decision_Function; use Decision_Function;

procedure Test_Decision
  with SPARK_Mode => Off
is

   type Case_Record is record
      Name : String (1 .. 28);
      Req  : Request;
   end record;

   function Pad (S : String) return String is
      Result : String (1 .. 28) := (others => ' ');
   begin
      Result (1 .. S'Length) := S;
      return Result;
   end Pad;

   Cases : constant array (1 .. 12) of Case_Record :=
     (1  => (Pad ("new_http_A_to_B"),
             (Zone_A, Zone_B, TCP, 80, New_State)),
      2  => (Pad ("established_A_to_B"),
             (Zone_A, Zone_B, TCP, 80, Established_State)),
      3  => (Pad ("related_B_to_A_return"),
             (Zone_B, Zone_A, TCP, 80, Related_State)),
      4  => (Pad ("new_http_B_to_A"),
             (Zone_B, Zone_A, TCP, 80, New_State)),
      5  => (Pad ("new_telnet_A_to_B"),
             (Zone_A, Zone_B, TCP, 23, New_State)),
      6  => (Pad ("new_udp_port80_A_to_B"),
             (Zone_A, Zone_B, UDP, 80, New_State)),
      7  => (Pad ("new_icmp_A_to_B"),
             (Zone_A, Zone_B, ICMP, 0, New_State)),
      8  => (Pad ("established_reverse_dir"),
             (Zone_B, Zone_A, TCP, 80, Established_State)),
      9  => (Pad ("invalid_http_A_to_B"),
             (Zone_A, Zone_B, TCP, 80, Invalid_State)),
      10 => (Pad ("new_http_other_to_B"),
             (Zone_Other, Zone_B, TCP, 80, New_State)),
      11 => (Pad ("new_http_wrong_port"),
             (Zone_A, Zone_B, TCP, 8080, New_State)),
      12 => (Pad ("new_other_proto_port80"),
             (Zone_A, Zone_B, Other_Protocol, 80, New_State)));

begin
   Put_Line ("Case                          Decision  Is_Authorized");
   Put_Line ("----                          --------  -------------");
   for C of Cases loop
      declare
         D : constant Decision := Decide (C.Req);
      begin
         Put (C.Name);
         Put ("  ");
         if D = Allow then
            Put ("ALLOW   ");
         else
            Put ("DENY    ");
         end if;
         Put_Line (Boolean'Image (Is_Authorized (C.Req)));
      end;
   end loop;
end Test_Decision;
