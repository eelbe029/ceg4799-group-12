-- CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M1, M2, M3)
-- Chaine : limite de debit (M4) -> validation (M1) -> liste blanche
-- (M2) -> roles (M2) -> Decide (R7) -> journal d'audit (M3).

with Request_Parser;

package body Monitor
  with SPARK_Mode => On
is
   use type Input_Validator.Status_Type;

   procedure Initialize (M : out Monitor_State) is
   begin
      M.Initialized := True;
      Audit_Log.Clear (M.Log);
      M.Rates :=
        (others => (Active => False, Window_Start => 0, Requests => 0));
   end Initialize;

   procedure Reset (M : out Monitor_State) is
   begin
      M.Initialized := True;
      Audit_Log.Clear (M.Log);
      M.Rates :=
        (others => (Active => False, Window_Start => 0, Requests => 0));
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
      Buf          : Input_Validator.Buffer_String;
      Len          : Input_Validator.Length_Type;
      Status       : Input_Validator.Status_Type;
      Parsed       : Request_Parser.Parse_Result :=
        Request_Parser.Not_Parsed;
      Rate_Limited : Boolean := False;
   begin
      -- M3 : si le compteur du journal est sature, refuser explicitement.
      if Audit_Log.Is_Saturated (M.Log) then
         Result := Deny;
         Reason := Audit_Full;
         return;
      end if;

      -- M4 : dix requetes par client dans chaque fenetre de 1000 ms.
      declare
         Slot : Rate_State renames M.Rates (Client);
      begin
         if not Slot.Active then
            Slot.Active := True;
            Slot.Window_Start := Now_Ms;
            Slot.Requests := 1;
         elsif Now_Ms >= Slot.Window_Start
           and then Now_Ms - Slot.Window_Start >= 1_000
         then
            Slot.Window_Start := Now_Ms;
            Slot.Requests := 1;
         elsif Slot.Requests < Rate_Count'Last then
            Slot.Requests := Slot.Requests + 1;
         else
            Rate_Limited := True;
         end if;
      end;

      if Rate_Limited then
         Result := Deny;
         Reason := Rate_Limit;
      else
         -- M1 : valider l'entree brute avant toute decision.
         Input_Validator.Validate (Raw, Buf, Len, Status);

         if Status /= Input_Validator.Accepted then
            Result := Deny;
            Reason := Invalid_Input;
         else
            -- M2 : liste blanche des commandes et des options.
            Request_Parser.Parse (Buf (1 .. Len), Parsed);

            if not Parsed.Ok then
               Result := Deny;
               Reason := Not_Whitelisted;

            -- M2 : controle d'acces par role.
            elsif not Permitted (Role, Parsed.Cmd) then
               Result := Deny;
               Reason := Role_Forbidden;

            -- R7 : fonction de decision prouvee.
            elsif Parsed.Cmd = Cmd_Ouvrir then
               Result := Decide (Parsed.Req);
               Reason := (if Result = Allow then Ok else Policy_Deny);

            -- Etat, journal et reinit : aucun n'efface le journal.
            else
               Result := Allow;
               Reason := Ok;
            end if;
         end if;
      end if;

      -- M3 : consigner chaque decision, y compris RATE_LIMIT.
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
