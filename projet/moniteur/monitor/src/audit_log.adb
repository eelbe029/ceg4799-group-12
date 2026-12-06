--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M3)
--  Corps de la file circulaire d'audit. Voir audit_log.ads pour la
--  structure, l'algorithme et le comportement au debordement.

package body Audit_Log
  with SPARK_Mode => On
is

   procedure Clear (L : out Log_Type) is
   begin
      L := (Data => (others => Null_Entry),
            Head => 0, Cnt => 0, Lst => 0, Tot => 0);
   end Clear;

   procedure Append (L : in out Log_Type; E : Audit_Entry) is
      New_E    : Audit_Entry := E;
      Old_Head : constant Slot_Index := L.Head with Ghost;
   begin
      --  Not Is_Saturated : Tot < Counter'Last, donc Tot + 1 ne deborde pas.
      New_E.Seq := L.Tot + 1;

      if L.Cnt < Capacity then
         --  Place libre : on ecrit a la position logique Cnt. Les positions
         --  logiques 0 .. Cnt - 1 sont distinctes de Phys (Head, Cnt), donc
         --  les entrees conservees sont intactes.
         L.Data (Phys (L.Head, L.Cnt)) := New_E;
         L.Cnt := L.Cnt + 1;

      else
         --  File pleine : on ecrase la plus ancienne (Data (Head)), on avance
         --  Head et on COMPTE la perte (Lst) : aucun debordement silencieux.
         L.Data (L.Head) := New_E;
         L.Head := (if L.Head = Capacity - 1 then 0 else L.Head + 1);
         L.Lst  := L.Lst + 1;

         --  Aide a la preuve : decaler Head d'une case decale les positions
         --  logiques d'un cran.
         pragma Assert
           (for all I in 0 .. Capacity - 2 =>
              Phys (L.Head, I) = Phys (Old_Head, I + 1));
         pragma Assert (Phys (L.Head, Capacity - 1) = Old_Head);
      end if;

      L.Tot := L.Tot + 1;
   end Append;

end Audit_Log;
