--  CEG 4799 / CSI 4539 - Projet, phase 2 (M7)
--
--  Frontiere C du moniteur : paquet mince, HORS SPARK, qui exporte vers le
--  harnais C les operations du paquet SPARK Monitor (coeur de C).
--  Il ne contient aucune logique de decision : il convertit les types C en
--  types Ada et appelle Monitor. Voir ../../INTERFACE.md et mon_api.h.

with Interfaces;   use Interfaces;
with Interfaces.C; use Interfaces.C;

package Monitor_C_API
  with SPARK_Mode => Off
is
   --  Plus grande entree brute transmise au coeur (cf. MON_MAX_RAW).
   Max_Raw : constant := 1024;

   type Raw_Buffer is array (1 .. Max_Raw) of Interfaces.C.char
     with Convention => C;
   type Raw_Ptr is access constant Raw_Buffer
     with Convention => C;

   --  Meme disposition que mon_audit_entry (mon_api.h).
   type C_Audit_Entry is record
      Seq      : Unsigned_32;
      Client   : Unsigned_32;
      Role     : Integer_32;
      Decision : Integer_32;
      Reason   : Integer_32;
      Now_Ms   : Unsigned_64;
   end record
     with Convention => C;

   procedure C_Init
     with Export, Convention => C, External_Name => "mon_init";

   procedure C_Reset
     with Export, Convention => C, External_Name => "mon_reset";

   function C_Is_Safe return int
     with Export, Convention => C, External_Name => "mon_is_safe";

   --  RM B.3(68) : un parametre « out » scalaire est passe en pointeur (int32_t *).
   function C_Submit
     (Client : Unsigned_32;
      Role   : Integer_32;
      Data   : Raw_Ptr;
      Len    : Unsigned_32;
      Now_Ms : Unsigned_64;
      Reason : out Integer_32) return int
     with Export, Convention => C, External_Name => "mon_submit";

   function C_Audit_Count return Unsigned_32
     with Export, Convention => C, External_Name => "mon_audit_count";

   function C_Audit_Lost return Unsigned_32
     with Export, Convention => C, External_Name => "mon_audit_lost";

   function C_Audit_Total return Unsigned_32
     with Export, Convention => C, External_Name => "mon_audit_total";

   function C_Audit_Overflowed return int
     with Export, Convention => C, External_Name => "mon_audit_overflowed";

   --  RM B.3(69) : un enregistrement « out » est passe en pointeur.
   function C_Audit_Get
     (Index : Unsigned_32;
      Item  : out C_Audit_Entry) return int
     with Export, Convention => C, External_Name => "mon_audit_get";

end Monitor_C_API;
