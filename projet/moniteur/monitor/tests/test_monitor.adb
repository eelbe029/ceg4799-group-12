--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1
--  Essais du moniteur (hors SPARK) : etat sur et reinitialisation
--  (scenario 1), une requete valide par role (scenario 2), echantillon
--  d'entrees dangereuses (scenario 3), saturation de la file d'audit
--  (scenario 5, M3) et deux instances independantes (M6).
--  Chaque verification affiche [OK] ou [ECHEC]; code de sortie 1 si un echec.

with Ada.Text_IO;       use Ada.Text_IO;
with Ada.Command_Line;
with Decision_Function; use Decision_Function;
with Monitor_Types;     use Monitor_Types;
with Monitor;           use Monitor;

procedure Test_Monitor
  with SPARK_Mode => Off
is
   Failures : Natural := 0;
   Clock    : Time_Ms := 1_000;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if Cond then
         Put_Line ("[OK]     " & What);
      else
         Put_Line ("[ECHEC]  " & What);
         Failures := Failures + 1;
      end if;
   end Check;

   procedure Show_State (M : Monitor_State; Tag : String) is
   begin
      Put_Line ("         " & Tag & " : safe=" & Boolean'Image (Is_Safe (M))
                & " count=" & Natural'Image (Audit_Count (M))
                & " lost=" & Natural'Image (Audit_Lost (M))
                & " total=" & Natural'Image (Audit_Total (M))
                & " overflow=" & Boolean'Image (Audit_Overflowed (M)));
   end Show_State;

   --  Affichage sur : octets non imprimables ecrits \xHH (trace en texte).
   function Visible (S : String) return String is
      Hex : constant String := "0123456789ABCDEF";
   begin
      if S'Length = 0 then
         return "";
      end if;
      declare
         C    : constant Character := S (S'First);
         Rest : constant String := Visible (S (S'First + 1 .. S'Last));
      begin
         if C in ' ' .. '~' then
            return C & Rest;
         else
            return "\x" & Hex (Character'Pos (C) / 16 + 1)
                        & Hex (Character'Pos (C) mod 16 + 1) & Rest;
         end if;
      end;
   end Visible;

   --  Soumet Text et verifie decision, cause et entree d'audit.
   procedure Expect
     (M        : in out Monitor_State;
      Client   : Client_Id;
      Role     : Role_Kind;
      Text     : String;
      Want     : Decision;
      Want_Why : Reason_Kind)
   is
      Raw    : constant String (1 .. Text'Length) := Text;
      Result : Decision;
      Reason : Reason_Kind;
      Before : constant Natural := Audit_Total (M);
   begin
      Clock := Clock + 150;
      Submit (M, Client, Role, Raw, Clock, Result, Reason);
      Check (Result = Want and then Reason = Want_Why,
             Role_Kind'Image (Role) & " """ & Visible (Text) & """ -> "
             & Decision'Image (Result) & " " & Reason_Kind'Image (Reason));
      Check (Audit_Total (M) = Before + 1
             and then Last_Entry (M).Result = Result
             and then Last_Entry (M).Reason = Reason
             and then Last_Entry (M).Client = Client,
             "  consignee : seq" & Natural'Image (Last_Entry (M).Seq));
   end Expect;

   A, B : Monitor_State;   --  deux instances (M6)

begin
   Put_Line ("== Scenario 1 : initialisation et etat sur");
   Check (not Is_Safe (A), "avant Initialize : etat non sur (pas d'initialisation implicite)");
   Initialize (A);
   Show_State (A, "apres Initialize");
   Check (Is_Safe (A) and then Audit_Count (A) = 0 and then Audit_Total (A) = 0,
          "Initialize : etat sur, journal vide");
   Expect (A, 1, Operateur, "ouvrir.A.B.tcp.80.new", Allow, Ok);
   Reset (A);
   Show_State (A, "apres Reset");
   Check (Is_Safe (A) and then Audit_Count (A) = 0, "Reset : retour a l'etat sur, journal vide");

   New_Line;
   Put_Line ("== Scenario 2 : une requete autorisee par role");
   Expect (A, 10, Operateur, "ouvrir.A.B.tcp.80.new", Allow, Ok);
   Expect (A, 10, Operateur, "ouvrir.B.A.tcp.80.est", Allow, Ok);
   Expect (A, 11, Auditeur,  "journal",               Allow, Ok);
   Expect (A, 12, Admin,     "ouvrir.A.B.tcp.80.rel", Allow, Ok);
   Expect (A, 12, Admin,     "reinit",                Allow, Ok);
   Check (Audit_Total (A) = 5, "reinit par requete n'efface pas le journal (total = 5)");

   New_Line;
   Put_Line ("== Scenario 3 : echantillon d'entrees dangereuses");
   Expect (A, 20, Operateur, "/dev/null; /usr/bin/touch /tmp/X", Deny, Invalid_Input);
   Expect (A, 20, Operateur, "",                                 Deny, Invalid_Input);
   Expect (A, 20, Operateur, (1 .. 257 => 'a'),                  Deny, Invalid_Input);
   Expect (A, 20, Operateur, (1 .. 256 => 'a'),                  Deny, Not_Whitelisted);
   Expect (A, 20, Operateur, "ouvrir.A.B.tcp.80.new" & ASCII.NUL, Deny, Invalid_Input);
   Expect (A, 20, Operateur, "OUVRIR.A.B.tcp.80.new",            Deny, Not_Whitelisted);
   Expect (A, 20, Operateur, "ouvrir.A.B.tcp.080.new",           Deny, Not_Whitelisted);
   Expect (A, 20, Operateur, "ouvrir.A.B.tcp.65536.new",         Deny, Not_Whitelisted);
   Expect (A, 20, Operateur, "ouvrir.A.B.tcp.80.new.admin",      Deny, Not_Whitelisted);
   Expect (A, 21, Auditeur,  "ouvrir.A.B.tcp.80.new",            Deny, Role_Forbidden);
   Expect (A, 20, Operateur, "reinit",                           Deny, Role_Forbidden);
   Expect (A, 20, Operateur, "ouvrir.B.A.tcp.80.new",            Deny, Policy_Deny);
   Expect (A, 20, Operateur, "ouvrir.A.B.tcp.23.new",            Deny, Policy_Deny);
   Expect (A, 20, Operateur, "ouvrir.B.B.tcp.80.new",            Deny, Policy_Deny);
   Expect (A, 20, Operateur, "ouvrir.A.B.icmp.0.new",            Deny, Policy_Deny);

   New_Line;
   Put_Line ("== Scenario 5 (M3) : saturation de la file d'audit");
   Reset (A);
   declare
      Result : Decision;
      Reason : Reason_Kind;
      Seq_Ok : Boolean := True;
   begin
      for I in 1 .. 300 loop
         Clock := Clock + 30;
         Submit (A, Client_Id (I mod 30), Operateur, "ouvrir.A.B.tcp.80.new",
                 Clock, Result, Reason);
      end loop;
      Show_State (A, "apres 300 decisions");
      Check (Audit_Total (A) = 300, "total = 300");
      Check (Audit_Count (A) = 256, "conservees = 256 (capacite)");
      Check (Audit_Count (A) + Audit_Lost (A) = Audit_Total (A),
             "aucune perte silencieuse : conservees + perdues = total");
      Check (Audit_Overflowed (A), "debordement signale");
      for I in 0 .. Audit_Count (A) - 1 loop
         Seq_Ok := Seq_Ok and then Audit_Get (A, I).Seq = Audit_Lost (A) + I + 1;
      end loop;
      Check (Seq_Ok and then Audit_Get (A, 0).Seq = 45 and then Last_Entry (A).Seq = 300,
             "ordre preserve : entrees 45 .. 300, sans trou");
   end;

   New_Line;
   Put_Line ("== M6 : deux instances independantes");
   Initialize (B);
   Expect (B, 1, Operateur, "ouvrir.A.B.tcp.80.new", Allow, Ok);
   Check (Audit_Total (B) = 1 and then Audit_Total (A) = 300,
          "le journal de B n'affecte pas celui de A");
   declare
      Result  : Decision;
      Reason  : Reason_Kind;
      N_Limited : Natural := 0;
      A_Total : constant Natural := Audit_Total (A);
   begin
      --  Limiteur : le client 7 epuise son debit sur B (11 requetes, meme fenetre).
      Clock := Clock + 2_000;
      for I in 1 .. 11 loop
         Submit (B, 7, Operateur, "ouvrir.A.B.tcp.80.new", Clock, Result, Reason);
         if Reason = Rate_Limit then
            N_Limited := N_Limited + 1;
         end if;
      end loop;
      Check (N_Limited = 1 and then Result = Deny and then Reason = Rate_Limit,
             "B : client 7, 11e requete de la fenetre -> RATE_LIMIT");
      Check (Audit_Total (A) = A_Total,
             "A : journal inchange par les 11 requetes soumises a B");
      Submit (A, 7, Operateur, "ouvrir.A.B.tcp.80.new", Clock, Result, Reason);
      Check (Result = Allow and then Reason = Ok,
             "A : meme client 7, meme instant -> ALLOW (compteur de debit propre a A)");
      --  Reset de A ne touche pas B.
      Reset (A);
      Check (Audit_Total (A) = 0 and then Audit_Total (B) = 12,
             "Reset (A) : A vide, B garde ses 12 entrees");
      Submit (B, 7, Operateur, "ouvrir.A.B.tcp.80.new", Clock, Result, Reason);
      Check (Reason = Rate_Limit,
             "B : client 7 toujours limite apres Reset (A)");
   end;

   New_Line;
   if Failures = 0 then
      Put_Line ("RESULTAT : tous les essais passent");
   else
      Put_Line ("RESULTAT :" & Natural'Image (Failures) & " echec(s)");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Monitor;
