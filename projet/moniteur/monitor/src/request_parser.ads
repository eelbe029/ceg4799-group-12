--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M2)
--
--  Liste blanche des commandes et des options. N'est appele que sur un
--  texte deja accepte par le validateur (M1). Grammaire (INTERFACE.md) :
--
--    etat | journal | reinit
--    ouvrir.<A|B>.<A|B>.<tcp|udp|icmp>.<port>.<new|est|rel>
--
--  <port> : 1 a 5 chiffres, sans zero de tete, valeur 0 .. 65535.
--  Tout autre texte -> Ok = False (commande ou option hors liste blanche).
--  Les options sont converties en types enumeres : une valeur hors liste
--  blanche ne peut pas etre representee dans le resultat.

with Decision_Function; use Decision_Function;
with Monitor_Types;     use Monitor_Types;
with Input_Validator;

package Request_Parser
  with SPARK_Mode => On
is
   type Parse_Result is record
      Ok  : Boolean;
      Cmd : Command_Kind;
      Req : Request;
   end record;

   Not_Parsed : constant Parse_Result :=
     (Ok => False, Cmd => Cmd_Aucune, Req => Null_Request);

   --  10 ** K pour K = 0 .. 5 (borne de la valeur du port pendant la lecture).
   function Pow10 (K : Natural) return Positive is
     (case K is
        when 0      => 1,
        when 1      => 10,
        when 2      => 100,
        when 3      => 1_000,
        when 4      => 10_000,
        when others => 100_000)
   with Global => null;

   procedure Parse (S : String; Result : out Parse_Result)
   with
     Global => null,
     Pre    => S'First = 1 and then S'Length <= Input_Validator.Max_Length,
     Post   =>
       (if Result.Ok then
          (case Result.Cmd is
             when Cmd_Etat    => S = "etat",
             when Cmd_Journal => S = "journal",
             when Cmd_Reinit  => S = "reinit",
             when Cmd_Ouvrir  =>
               S'Length in 20 .. 25
               and then S (1 .. 7) = "ouvrir."
               and then Result.Req.Src in Zone_A | Zone_B
               and then Result.Req.Dst in Zone_A | Zone_B
               and then Result.Req.Proto in TCP | UDP | ICMP
               and then Result.Req.State in New_State | Established_State
                                           | Related_State,
             when Cmd_Aucune  => False)
        else Result.Cmd = Cmd_Aucune);

end Request_Parser;
