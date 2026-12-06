--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M1-M3)
--
--  Types partages par le moniteur, la file d'audit et l'analyseur de
--  requetes. Aucune logique ici, sauf la table RBAC (M2), ecrite comme
--  fonction d'expression pour que GNATprove la voie en entier.

with Decision_Function; use Decision_Function;

package Monitor_Types
  with SPARK_Mode => On
is
   --  Identifiant de client (fourni hors bande par l'appelant).
   subtype Client_Id is Natural range 0 .. 65_535;

   --  Temps en millisecondes, fourni par l'appelant (pas d'horloge dans le
   --  coeur SPARK : pas d'effet de bord a modeliser, essais rejouables).
   type Time_Ms is range 0 .. 2 ** 62;

   --  Roles (M2). Le role vient de la session, jamais du texte de la requete.
   type Role_Kind is (Operateur, Auditeur, Admin);

   --  Commandes de la liste blanche (M2). Cmd_Aucune = requete non analysee
   --  (invalide ou hors liste blanche) : jamais permise.
   type Command_Kind is (Cmd_Aucune, Cmd_Ouvrir, Cmd_Etat, Cmd_Journal, Cmd_Reinit);

   --  Cause de chaque decision, consignee dans le journal.
   type Reason_Kind is
     (Ok,               --  autorisee
      Invalid_Input,    --  M1 : refusee par le validateur, avant toute decision
      Not_Whitelisted,  --  M2 : commande ou option hors liste blanche
      Role_Forbidden,   --  M2 : commande non permise pour ce role
      Policy_Deny,      --  R7 : Decide refuse la requete reseau
      Rate_Limit,       --  M4 (partie 2) : debit depasse
      Audit_Full);      --  M3 : journal sature (compteur au maximum)

   --  Table RBAC (M2, INTERFACE.md section 3).
   function Permitted (R : Role_Kind; C : Command_Kind) return Boolean is
     (case C is
        when Cmd_Aucune  => False,
        when Cmd_Ouvrir  => R in Operateur | Admin,
        when Cmd_Etat    => True,
        when Cmd_Journal => R in Auditeur | Admin,
        when Cmd_Reinit  => R = Admin)
   with Global => null;

   --  Requete neutre, utilisee quand la commande n'est pas « ouvrir ».
   Null_Request : constant Request :=
     (Src => Zone_Other, Dst => Zone_Other, Proto => Other_Protocol,
      Dst_Port => 0, State => Invalid_State);

   --  Une entree du journal d'audit (M3).
   type Audit_Entry is record
      Seq    : Natural;        --  numero d'ordre, attribue par Audit_Log.Append
      Client : Client_Id;
      Role   : Role_Kind;
      Cmd    : Command_Kind;
      Req    : Request;        --  requete reseau analysee (si Cmd = Cmd_Ouvrir)
      Result : Decision;
      Reason : Reason_Kind;
      Now_Ms : Time_Ms;
   end record;

   Null_Entry : constant Audit_Entry :=
     (Seq => 0, Client => 0, Role => Operateur, Cmd => Cmd_Aucune,
      Req => Null_Request, Result => Deny, Reason => Invalid_Input, Now_Ms => 0);

   --  Egalite de tous les champs sauf Seq (Seq est attribue par la file).
   function Same_Payload (A, B : Audit_Entry) return Boolean is
     (A.Client = B.Client and then A.Role = B.Role and then A.Cmd = B.Cmd
      and then A.Req = B.Req and then A.Result = B.Result
      and then A.Reason = B.Reason and then A.Now_Ms = B.Now_Ms)
   with Global => null;

end Monitor_Types;
