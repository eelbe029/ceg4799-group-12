--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M1, M2, M3)
--  Chaine de traitement : (M4, partie 2) -> validateur (M1) -> liste
--  blanche (M2) -> roles (M2) -> Decide (R7) -> file d'audit (M3).

with Request_Parser;

package body Monitor
  with SPARK_Mode => On
is
   use type Input_Validator.Status_Type;

   procedure Initialize (M : out Monitor_State) is
   begin
      M.Initialized := True;
      Audit_Log.Clear (M.Log);
   end Initialize;

   procedure Reset (M : in out Monitor_State) is
   begin
      M.Initialized := True;
      Audit_Log.Clear (M.Log);
   end Reset;

   procedure Submit
     (M      : in out Monitor_State;
      Client : Client_Id;
      Role   : Role_Kind;
      Raw    : String;
      Now_Ms : Time_Ms;
      Result : out Decision;
      Reason : out Reason_Kind)
   is
      Buf    : Input_Validator.Buffer_String;
      Len    : Input_Validator.Length_Type;
      Status : Input_Validator.Status_Type;
      Parsed : Request_Parser.Parse_Result := Request_Parser.Not_Parsed;
   begin
      --  M3 : journal sature (2**31 - 1 decisions) -> refus explicite, sans
      --  traiter la requete : aucune decision ne peut echapper au journal.
      if Audit_Log.Is_Saturated (M.Log) then
         Result := Deny;
         Reason := Audit_Full;
         return;
      end if;

      --  M4 (partie 2) : la limite de debit s'insere ICI, avant la
      --  validation; un depassement donne Result := Deny,
      --  Reason := Rate_Limit, puis la consignation ci-dessous.

      --  M1 : validation de l'entree brute, avant toute decision.
      Input_Validator.Validate (Raw, Buf, Len, Status);

      if Status /= Input_Validator.Accepted then
         Result := Deny;
         Reason := Invalid_Input;

      else
         --  M2 : liste blanche des commandes et des options.
         Request_Parser.Parse (Buf (1 .. Len), Parsed);

         if not Parsed.Ok then
            Result := Deny;
            Reason := Not_Whitelisted;

         --  M2 : controle d'acces par role.
         elsif not Permitted (Role, Parsed.Cmd) then
            Result := Deny;
            Reason := Role_Forbidden;

         --  R7 : la fonction de decision prouvee, reprise telle quelle.
         elsif Parsed.Cmd = Cmd_Ouvrir then
            Result := Decide (Parsed.Req);
            Reason := (if Result = Allow then Ok else Policy_Deny);

         --  etat, journal, reinit : lecture ou effet hors journal, autorises
         --  pour un role permis. « reinit » n'efface JAMAIS le journal.
         else
            Result := Allow;
            Reason := Ok;
         end if;
      end if;

      --  M3 : chaque decision, autorisation comme refus, est consignee.
      Audit_Log.Append
        (M.Log,
         (Seq    => 0,
          Client => Client,
          Role   => Role,
          Cmd    => Parsed.Cmd,
          Req    => Parsed.Req,
          Result => Result,
          Reason => Reason,
          Now_Ms => Now_Ms));
   end Submit;

end Monitor;
