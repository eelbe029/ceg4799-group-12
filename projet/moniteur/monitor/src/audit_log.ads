--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M3, composante L5-A)
--
--  File circulaire d'audit de capacite fixe (256 entrees), sans allocation.
--
--  Structure : tableau Data (0 .. 255), indice Head de la plus ancienne
--  entree, nombre d'entrees conservees Cnt, compteurs Tot (decisions
--  consignees depuis Clear) et Lst (entrees ecrasees).
--  Algorithme : Append ecrit a la position logique Cnt (physique
--  Phys (Head, Cnt)); si la file est pleine, il ecrase la plus ancienne
--  (Data (Head)), avance Head et incremente Lst.
--  Debordement : jamais silencieux. Toute entree perdue est comptee dans
--  Lost et Overflowed passe a vrai; l'invariant Valid garantit a tout
--  moment Total = Count + Lost (preuve GNATprove).
--  Ordre : l'entree logique I a le numero Seq = Lost + I + 1 (invariant
--  Valid), donc les entrees conservees sont toujours les plus recentes,
--  dans l'ordre d'arrivee, sans trou.

with Monitor_Types; use Monitor_Types;

package Audit_Log
  with SPARK_Mode => On
is
   --  Les 'Old des postconditions sont sous "and then"/"if" : on demande
   --  leur evaluation inconditionnelle a l'entree (RM 6.1.1(27/3)); les
   --  prefixes sont des fonctions totales (sans precondition).
   pragma Unevaluated_Use_Of_Old (Allow);

   Capacity : constant := 256;

   subtype Count_Type is Natural range 0 .. Capacity;
   subtype Slot_Index is Natural range 0 .. Capacity - 1;
   subtype Counter    is Natural;

   type Log_Type is private;

   --  Etat observable de la file.
   function Count        (L : Log_Type) return Count_Type;
   function Lost         (L : Log_Type) return Counter;
   function Total        (L : Log_Type) return Counter;
   function Overflowed   (L : Log_Type) return Boolean;
   function Is_Saturated (L : Log_Type) return Boolean;

   --  Invariant de la file : Total = Count + Lost, et les entrees
   --  conservees sont numerotees Lost + 1 .. Total dans l'ordre logique.
   function Valid (L : Log_Type) return Boolean;

   --  I-eme entree conservee, 0 = la plus ancienne.
   function Get (L : Log_Type; I : Slot_Index) return Audit_Entry
   with Pre => I < Count (L);

   --  Derniere entree consignee.
   function Last (L : Log_Type) return Audit_Entry
   with Pre => Count (L) > 0;

   procedure Clear (L : out Log_Type)
   with
     Global => null,
     Post   => Valid (L) and then Count (L) = 0 and then Lost (L) = 0
               and then Total (L) = 0 and then not Overflowed (L)
               and then not Is_Saturated (L);

   --  Consigne E (son champ Seq est remplace par le numero attribue).
   procedure Append (L : in out Log_Type; E : Audit_Entry)
   with
     Global => null,
     Pre    => Valid (L) and then not Is_Saturated (L),
     Post   => Valid (L)
               and then Total (L) = Total (L)'Old + 1
               and then Count (L) = Natural'Min (Count (L)'Old + 1, Capacity)
               and then Lost (L) =
                          (if Count (L)'Old = Capacity then Lost (L)'Old + 1
                           else Lost (L)'Old)
               and then Overflowed (L) = (Lost (L) > 0)
               and then Count (L) > 0
               and then Last (L).Seq = Total (L)
               and then Same_Payload (Last (L), E);

private

   type Entry_Array is array (Slot_Index) of Audit_Entry;

   type Log_Type is record
      Data : Entry_Array := (others => Null_Entry);
      Head : Slot_Index  := 0;   --  position physique de la plus ancienne entree
      Cnt  : Count_Type  := 0;   --  entrees conservees
      Lst  : Counter     := 0;   --  entrees ecrasees (debordement signale)
      Tot  : Counter     := 0;   --  decisions consignees depuis Clear
   end record;

   --  Position physique de l'entree logique I (addition modulo Capacity,
   --  ecrite sans « mod » : arithmetique lineaire, plus simple a prouver).
   function Phys (H : Slot_Index; I : Slot_Index) return Slot_Index is
     (if H + I < Capacity then H + I else H + I - Capacity)
   with Global => null;

   function Count        (L : Log_Type) return Count_Type is (L.Cnt);
   function Lost         (L : Log_Type) return Counter    is (L.Lst);
   function Total        (L : Log_Type) return Counter    is (L.Tot);
   function Overflowed   (L : Log_Type) return Boolean    is (L.Lst > 0);
   function Is_Saturated (L : Log_Type) return Boolean    is (L.Tot = Counter'Last);

   function Valid (L : Log_Type) return Boolean is
     (L.Lst <= Counter'Last - L.Cnt
      and then L.Tot = L.Cnt + L.Lst
      and then (for all I in 0 .. L.Cnt - 1 =>
                  L.Data (Phys (L.Head, I)).Seq = L.Lst + I + 1));

   function Get (L : Log_Type; I : Slot_Index) return Audit_Entry is
     (L.Data (Phys (L.Head, I)));

   function Last (L : Log_Type) return Audit_Entry is
     (L.Data (Phys (L.Head, L.Cnt - 1)));

end Audit_Log;
