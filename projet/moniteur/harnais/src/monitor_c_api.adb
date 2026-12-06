--  CEG 4799 / CSI 4539 - Projet, phase 2 (M7)
--  Corps du paquet mince d'export vers C. Aucune logique de decision :
--  conversions de types et appels au paquet SPARK Monitor.

with Decision_Function; use Decision_Function;
with Monitor_Types;     use Monitor_Types;
with Monitor;

package body Monitor_C_API
  with SPARK_Mode => Off
is
   --  Une seule instance exportee au harnais (M6 : les deux instances
   --  simultanees sont essayees dans monitor/tests/test_monitor.adb).
   M : Monitor.Monitor_State;

   function To_Role (R : Integer_32) return Role_Kind is
     (case R is
        when 0      => Operateur,
        when 1      => Auditeur,
        when 2      => Admin,
        when others => Operateur);
   --  Un role inconnu est ramene au role le moins privilegie qui puisse
   --  emettre une requete : jamais d'elevation par une valeur hors bornes.

   function Reason_Code (R : Reason_Kind) return Integer_32 is
     (Integer_32 (Reason_Kind'Pos (R)));
   --  Ok = 0 .. Audit_Full = 6, meme ordre que MON_R_* dans mon_api.h.

   function Decision_Code (D : Decision) return int is
     (if D = Allow then 0 else 1);

   ---------------------------------------------------------------------

   procedure C_Init is
   begin
      Monitor.Initialize (M);
   end C_Init;

   procedure C_Reset is
   begin
      Monitor.Reset (M);
   end C_Reset;

   function C_Is_Safe return int is
     (if Monitor.Is_Safe (M) then 1 else 0);

   function C_Submit
     (Client : Unsigned_32;
      Role   : Integer_32;
      Data   : Raw_Ptr;
      Len    : Unsigned_32;
      Now_Ms : Unsigned_64;
      Reason : out Integer_32) return int
   is
      --  Au-dela de Max_Raw, on ne transmet que Max_Raw octets : la requete
      --  reste plus longue que 256, donc le validateur la refuse et la
      --  decision est consignee comme toute autre.
      N   : constant Natural :=
        (if Data = null then 0
         elsif Len > Unsigned_32 (Max_Raw) then Max_Raw
         else Natural (Len));
      Raw : String (1 .. N);
      Dec : Decision;
      Why : Reason_Kind;
   begin
      --  Moniteur non initialise : refus sans appel (la precondition de
      --  Submit exige l'etat sur). Le harnais envoie toujours INIT d'abord.
      if not Monitor.Is_Safe (M) then
         Reason := Reason_Code (Invalid_Input);
         return 1;
      end if;
      for I in 1 .. N loop
         Raw (I) := To_Ada (Data (I));
      end loop;
      Monitor.Submit
        (M      => M,
         Client => Client_Id (Client mod 65_536),
         Role   => To_Role (Role),
         Raw    => Raw,
         Now_Ms => Time_Ms (Now_Ms mod 2 ** 62),
         Result => Dec,
         Reason => Why);
      Reason := Reason_Code (Why);
      return Decision_Code (Dec);
   end C_Submit;

   function C_Audit_Count return Unsigned_32 is
     (Unsigned_32 (Monitor.Audit_Count (M)));

   function C_Audit_Lost return Unsigned_32 is
     (Unsigned_32 (Monitor.Audit_Lost (M)));

   function C_Audit_Total return Unsigned_32 is
     (Unsigned_32 (Monitor.Audit_Total (M)));

   function C_Audit_Overflowed return int is
     (if Monitor.Audit_Overflowed (M) then 1 else 0);

   function C_Audit_Get
     (Index : Unsigned_32;
      Item  : out C_Audit_Entry) return int
   is
   begin
      if Index >= C_Audit_Count then
         Item := (Seq | Client => 0, Role | Decision | Reason => 0, Now_Ms => 0);
         return 0;
      end if;
      declare
         E : constant Audit_Entry := Monitor.Audit_Get (M, Natural (Index));
      begin
         Item :=
           (Seq      => Unsigned_32 (E.Seq),
            Client   => Unsigned_32 (E.Client),
            Role     => Integer_32 (Role_Kind'Pos (E.Role)),
            Decision => Integer_32 (Decision_Code (E.Result)),
            Reason   => Reason_Code (E.Reason),
            Now_Ms   => Unsigned_64 (E.Now_Ms));
      end;
      return 1;
   end C_Audit_Get;

end Monitor_C_API;
