--  CEG 4799 / CSI 4539 - Projet, phase 2, partie 1 (M2)
--  Analyse d'une requete validee. Champs a positions fixes, sauf le
--  protocole (3 ou 4 lettres) et le port (1 a 5 chiffres) :
--
--    1      8 9 10 11 12          P          L-3 L-2 .. L
--    ouvrir.  A .  B  .  tcp.     80         .   new
--
--  Longueur totale : 20 (« ouvrir.A.B.tcp.0.new ») a 25 (icmp, 5 chiffres).

package body Request_Parser
  with SPARK_Mode => On
is

   procedure Parse (S : String; Result : out Parse_Result) is
      L         : constant Natural := S'Length;   --  S'First = 1, donc S'Last = L
      Src, Dst  : Network_Zone;
      Proto     : Protocol_Kind;
      State     : Conn_State;
      P         : Positive;    --  premier chiffre du port
      Port_Last : Natural;     --  dernier chiffre du port
      V         : Natural := 0;
   begin
      Result := Not_Parsed;

      --  Commandes sans option.
      if S = "etat" then
         Result := (Ok => True, Cmd => Cmd_Etat, Req => Null_Request);
         return;
      elsif S = "journal" then
         Result := (Ok => True, Cmd => Cmd_Journal, Req => Null_Request);
         return;
      elsif S = "reinit" then
         Result := (Ok => True, Cmd => Cmd_Reinit, Req => Null_Request);
         return;
      end if;

      --  « ouvrir » : longueur et prefixe.
      if L not in 20 .. 25 or else S (1 .. 7) /= "ouvrir." then
         return;
      end if;

      --  Zones source et destination, separateurs.
      if S (9) /= '.' or else S (11) /= '.' then
         return;
      end if;
      case S (8) is
         when 'A'    => Src := Zone_A;
         when 'B'    => Src := Zone_B;
         when others => return;
      end case;
      case S (10) is
         when 'A'    => Dst := Zone_A;
         when 'B'    => Dst := Zone_B;
         when others => return;
      end case;

      --  Protocole.
      if S (12 .. 14) = "tcp" and then S (15) = '.' then
         Proto := TCP;
         P := 16;
      elsif S (12 .. 14) = "udp" and then S (15) = '.' then
         Proto := UDP;
         P := 16;
      elsif S (12 .. 15) = "icmp" and then S (16) = '.' then
         Proto := ICMP;
         P := 17;
      else
         return;
      end if;

      --  Etat de connexion : les 4 derniers caracteres.
      if S (L - 3) /= '.' then
         return;
      elsif S (L - 2 .. L) = "new" then
         State := New_State;
      elsif S (L - 2 .. L) = "est" then
         State := Established_State;
      elsif S (L - 2 .. L) = "rel" then
         State := Related_State;
      else
         return;
      end if;

      --  Port : S (P .. L - 4), 1 a 5 chiffres, pas de zero de tete.
      Port_Last := L - 4;
      if Port_Last < P or else Port_Last - P >= 5 then
         return;
      end if;
      if S (P) = '0' and then Port_Last > P then
         return;
      end if;

      for I in P .. Port_Last loop
         if S (I) not in '0' .. '9' then
            return;
         end if;
         V := V * 10 + (Character'Pos (S (I)) - Character'Pos ('0'));
         pragma Loop_Invariant (V < Pow10 (I - P + 1));
      end loop;

      if V > Port_Number'Last then
         return;
      end if;

      Result :=
        (Ok  => True,
         Cmd => Cmd_Ouvrir,
         Req => (Src => Src, Dst => Dst, Proto => Proto,
                 Dst_Port => V, State => State));
   end Parse;

end Request_Parser;
