--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M1, M2, M3)
--
--  Moniteur de politique : recoit une requete d'un client non fiable, la
--  valide (M1, validateur du labo 3), l'analyse contre la liste blanche et
--  la table des roles (M2), la soumet a la fonction de decision prouvee de
--  R7 (commande « ouvrir ») et consigne CHAQUE decision, autorisation comme
--  refus, dans la file d'audit (M3).
--
--  Etat masque derriere un type prive limite, initialisation explicite
--  (Initialize) : plusieurs instances independantes peuvent coexister (M6).
--
--  Proprietes du contrat de Submit :
--    M1  une requete invalide n'est jamais autorisee;
--    M2  une requete autorisee est dans la liste blanche, permise pour le
--        role, et autorisee par la politique R7 si c'est une ouverture;
--    M3  chaque decision est consignee avec son client, son role, sa
--        decision, sa cause et son horodatage;
--    M4  une requete depassant la limite est refusee avec Rate_Limit.

with Decision_Function; use Decision_Function;
with Monitor_Types;     use Monitor_Types;
with Audit_Log;
with Input_Validator;

package Monitor
  with SPARK_Mode => On
is
   pragma Unevaluated_Use_Of_Old (Allow);

   Max_Raw : constant := Input_Validator.Max_Raw_Length;

   type Monitor_State is limited private;

   function Is_Safe (M : Monitor_State) return Boolean;

   function Audit_Count      (M : Monitor_State) return Audit_Log.Count_Type;
   function Audit_Lost       (M : Monitor_State) return Audit_Log.Counter;
   function Audit_Total      (M : Monitor_State) return Audit_Log.Counter;
   function Audit_Overflowed (M : Monitor_State) return Boolean;
   function Audit_Saturated  (M : Monitor_State) return Boolean;

   --  Vrai si le client a deja atteint 10 requetes dans sa fenetre actuelle.
   function Rate_Exceeded
     (M      : Monitor_State;
      Client : Client_Id;
      Now_Ms : Time_Ms) return Boolean
   with Global => null;

   function Audit_Get
     (M : Monitor_State; I : Audit_Log.Slot_Index) return Audit_Entry
   with Pre => I < Audit_Count (M);

   function Last_Entry (M : Monitor_State) return Audit_Entry
   with Pre => Audit_Count (M) > 0;

   procedure Initialize (M : out Monitor_State)
   with
     Global => null,
     Post   => Is_Safe (M) and then Audit_Count (M) = 0
               and then Audit_Total (M) = 0 and then Audit_Lost (M) = 0
               and then not Audit_Overflowed (M);

   procedure Reset (M : out Monitor_State)
   with
     Global => null,
     Post   => Is_Safe (M) and then Audit_Count (M) = 0
               and then Audit_Total (M) = 0 and then Audit_Lost (M) = 0
               and then not Audit_Overflowed (M);

   procedure Submit
     (M      : in out Monitor_State;
      Client : Client_Id;
      Role   : Role_Kind;
      Raw    : String;
      Now_Ms : Time_Ms;
      Result : out Decision;
      Reason : out Reason_Kind)
   with
     Global => null,
     Pre    => Is_Safe (M) and then Raw'First = 1
               and then Raw'Length <= Max_Raw,
     Post   =>
       Is_Safe (M)
       and then (Result = Allow) = (Reason = Ok)

       --  M1 : une requete invalide n'est jamais autorisee.
       and then (if not Input_Validator.Is_Valid (Raw) then Result = Deny)

       --  M2 : liste blanche, role et politique.
       and then (if Result = Allow then
                   Audit_Count (M) > 0
                   and then Last_Entry (M).Cmd /= Cmd_Aucune
                   and then Permitted (Role, Last_Entry (M).Cmd)
                   and then (if Last_Entry (M).Cmd = Cmd_Ouvrir then
                               Is_Authorized (Last_Entry (M).Req)))

       --  M4 : Rate_Limit est retourne exactement quand la limite est atteinte.
       and then (if not Audit_Saturated (M)'Old then
                   ((Reason = Rate_Limit) =
                      Rate_Exceeded (M, Client, Now_Ms)'Old))

       --  M3 : tracabilite d'audit; si le journal est sature, refus explicite.
       and then (if Audit_Saturated (M)'Old then
                   Result = Deny and then Reason = Audit_Full
                   and then Audit_Total (M) = Audit_Total (M)'Old
                 else
                   Audit_Total (M) = Audit_Total (M)'Old + 1
                   and then Audit_Count (M) > 0
                   and then Last_Entry (M).Seq = Audit_Total (M)
                   and then Last_Entry (M).Client = Client
                   and then Last_Entry (M).Role = Role
                   and then Last_Entry (M).Result = Result
                   and then Last_Entry (M).Reason = Reason
                   and then Last_Entry (M).Now_Ms = Now_Ms);

private

   subtype Rate_Count is Natural range 0 .. 10;

   type Rate_State is record
      Active       : Boolean := False;
      Window_Start : Time_Ms := 0;
      Requests     : Rate_Count := 0;
   end record;

   type Rate_Table is array (Client_Id) of Rate_State;

   type Monitor_State is limited record
      Initialized : Boolean := False;
      Rates       : Rate_Table :=
        (others => (Active => False, Window_Start => 0, Requests => 0));
      Log         : Audit_Log.Log_Type;
   end record;

   function Rate_Exceeded
     (M      : Monitor_State;
      Client : Client_Id;
      Now_Ms : Time_Ms) return Boolean is
     (M.Rates (Client).Active
      and then M.Rates (Client).Requests = Rate_Count'Last
      and then not
        (Now_Ms >= M.Rates (Client).Window_Start
         and then Now_Ms - M.Rates (Client).Window_Start >= 1_000));

   function Is_Safe (M : Monitor_State) return Boolean is
     (M.Initialized and then Audit_Log.Valid (M.Log));

   function Audit_Count (M : Monitor_State) return Audit_Log.Count_Type is
     (Audit_Log.Count (M.Log));

   function Audit_Lost (M : Monitor_State) return Audit_Log.Counter is
     (Audit_Log.Lost (M.Log));

   function Audit_Total (M : Monitor_State) return Audit_Log.Counter is
     (Audit_Log.Total (M.Log));

   function Audit_Overflowed (M : Monitor_State) return Boolean is
     (Audit_Log.Overflowed (M.Log));

   function Audit_Saturated (M : Monitor_State) return Boolean is
     (Audit_Log.Is_Saturated (M.Log));

   function Audit_Get
     (M : Monitor_State; I : Audit_Log.Slot_Index) return Audit_Entry is
     (Audit_Log.Get (M.Log, I));

   function Last_Entry (M : Monitor_State) return Audit_Entry is
     (Audit_Log.Last (M.Log));

end Monitor;