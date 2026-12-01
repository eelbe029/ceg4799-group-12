--  CEG 4799 / CSI 4539 - Projet Lab 4-5, Phase 1 Partie B (R7)
--
--  Body is a direct transcription of the rule chain in R6
--  (scripts/charger_parefeu.sh) : same order, same three outcomes.

package body Decision_Function
  with SPARK_Mode => On
is

   function Decide (R : Request) return Decision is
   begin
      --  R6, rule 2 : -m conntrack --ctstate ESTABLISHED,RELATED -> ACCEPT
      --  (R5-P3 established-related return)
      if Is_Established_Or_Related (R) then
         return Allow;
      end if;

      --  R6, rule 3 : -s A -d B -p tcp --dport 80 --ctstate NEW -> ACCEPT
      --  (R5-P2 HTTP A to B)
      if Is_New_Http_A_To_B (R) then
         return Allow;
      end if;

      --  R6, rules 4-5 : log, then default DROP
      --  (R5-P1 default deny ; P4 no new connection B -> A ; P5 no other
      --  forwarded service, both implied because neither branch above
      --  matched)
      return Deny;
   end Decide;

end Decision_Function;
