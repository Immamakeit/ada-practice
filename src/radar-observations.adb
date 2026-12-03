with Ada.Strings.Unbounded;

package body Radar.Observations is
   function Is_Hex_Digit (Value : Character) return Boolean is
     (Value in '0' .. '9' or else Value in 'a' .. 'f' or else Value in 'A' .. 'F');

   function Is_Valid_Observation (Item : Observation) return Boolean is
      Icao : constant String := Ada.Strings.Unbounded.To_String (Item.Icao24);
      Call : constant String := Ada.Strings.Unbounded.To_String (Item.Callsign);
   begin
      if Icao'Length /= 6
        or else not (for all Digit of Icao => Is_Hex_Digit (Digit))
        or else Call'Length > 8
      then
         return False;
      end if;

      if Item.Longitude.Has_Value /= Item.Latitude.Has_Value then
         return False;
      end if;
      if Item.Longitude.Has_Value
        and then (Item.Longitude.Value < -180.0 or else Item.Longitude.Value > 180.0
                  or else Item.Latitude.Value < -90.0 or else Item.Latitude.Value > 90.0)
      then
         return False;
      end if;
      if Item.Velocity.Has_Value and then Item.Velocity.Value < 0.0 then
         return False;
      end if;
      if Item.True_Track.Has_Value
        and then (Item.True_Track.Value < 0.0 or else Item.True_Track.Value >= 360.0)
      then
         return False;
      end if;
      return True;
   end Is_Valid_Observation;
end Radar.Observations;
