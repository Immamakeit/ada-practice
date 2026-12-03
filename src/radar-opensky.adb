with Ada.Calendar;
with Ada.Strings.Unbounded;
with GNATCOLL.JSON;

package body Radar.OpenSky is
   use type Ada.Calendar.Time;
   use type GNATCOLL.JSON.JSON_Value_Type;

   Epoch : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);

   function Field (Row : GNATCOLL.JSON.JSON_Array; Index : Positive)
                   return GNATCOLL.JSON.JSON_Value is
   begin
      if Index > GNATCOLL.JSON.Length (Row) then
         return GNATCOLL.JSON.JSON_Null;
      end if;
      return GNATCOLL.JSON.Get (Row, Index);
   end Field;

   function Text (Value : GNATCOLL.JSON.JSON_Value) return String is
   begin
      if Value.Kind = GNATCOLL.JSON.JSON_String_Type then
         return GNATCOLL.JSON.Get (Value);
      end if;
      return "";
   end Text;

   function Number (Value : GNATCOLL.JSON.JSON_Value) return Long_Float is
   begin
      case Value.Kind is
         when GNATCOLL.JSON.JSON_Int_Type =>
            declare
               N : constant Long_Long_Integer := GNATCOLL.JSON.Get (Value);
            begin
               return Long_Float (N);
            end;
         when GNATCOLL.JSON.JSON_Float_Type =>
            return GNATCOLL.JSON.Get_Long_Float (Value);
         when others =>
            return 0.0;
      end case;
   end Number;

   function Is_Number (Value : GNATCOLL.JSON.JSON_Value) return Boolean is
     (Value.Kind = GNATCOLL.JSON.JSON_Int_Type
      or else Value.Kind = GNATCOLL.JSON.JSON_Float_Type);

   function Optional_Real (Value : GNATCOLL.JSON.JSON_Value)
                           return Radar.Observations.Optional_Real is
   begin
      if Is_Number (Value) then
         return (Has_Value => True, Value => Number (Value));
      end if;
      return (Has_Value => False, Value => 0.0);
   end Optional_Real;

   function Optional_Integer (Value : GNATCOLL.JSON.JSON_Value)
                              return Radar.Observations.Optional_Integer is
   begin
      if Value.Kind = GNATCOLL.JSON.JSON_Int_Type then
         return
           (Has_Value => True, Value => GNATCOLL.JSON.Get (Value));
      end if;
      return (Has_Value => False, Value => 0);
   end Optional_Integer;

   function Unix_Time (Value : GNATCOLL.JSON.JSON_Value)
                       return Radar.Observations.Optional_Time is
   begin
      if Is_Number (Value) then
         return
           (Has_Value => True,
            Value     => Epoch + Duration (Number (Value)));
      end if;
      return
        (Has_Value => False,
         Value     => Ada.Calendar.Time_Of (1970, 1, 1));
   end Unix_Time;

   function Parse_State_Vectors
     (JSON         : String;
      Collected_At : Ada.Calendar.Time)
      return Observation_Vectors.Vector is
      Root   : constant GNATCOLL.JSON.JSON_Value := GNATCOLL.JSON.Read (JSON);
      Result : Observation_Vectors.Vector;
   begin
      if Root.Kind /= GNATCOLL.JSON.JSON_Object_Type then
         raise Invalid_Response with "OpenSky 응답이 JSON 객체가 아닙니다.";
      end if;
      if not GNATCOLL.JSON.Has_Field (Root, "states") then
         return Result;
      end if;

      declare
         Raw_States : constant GNATCOLL.JSON.JSON_Value
           := GNATCOLL.JSON.Get (Root, "states");
      begin
         if Raw_States.Kind = GNATCOLL.JSON.JSON_Null_Type then
            return Result;
         elsif Raw_States.Kind /= GNATCOLL.JSON.JSON_Array_Type then
            raise Invalid_Response with "OpenSky states 값이 배열이 아닙니다.";
         end if;

         declare
            States : constant GNATCOLL.JSON.JSON_Array
              := GNATCOLL.JSON.Get (Raw_States);
         begin
         for State of States loop
            if State.Kind = GNATCOLL.JSON.JSON_Array_Type then
               declare
                  Row : constant GNATCOLL.JSON.JSON_Array
                    := GNATCOLL.JSON.Get (State);
               begin
                  if GNATCOLL.JSON.Length (Row) >= 17 then
                     declare
                        Last_Contact : constant GNATCOLL.JSON.JSON_Value
                          := Field (Row, 5);
                        Ground : constant GNATCOLL.JSON.JSON_Value
                          := Field (Row, 9);
                        Spi_Value : constant GNATCOLL.JSON.JSON_Value
                          := Field (Row, 16);
                        Item : Radar.Observations.Observation :=
                          (Icao24          => Ada.Strings.Unbounded.To_Unbounded_String
                              (Text (Field (Row, 1))),
                           Callsign        => Ada.Strings.Unbounded.To_Unbounded_String
                              (Text (Field (Row, 2))),
                           Origin_Country  => Ada.Strings.Unbounded.To_Unbounded_String
                              (Text (Field (Row, 3))),
                           Observed_At     => Unix_Time (Field (Row, 4)),
                           Last_Contact_At => Epoch + Duration (Number (Last_Contact)),
                           Longitude       => Optional_Real (Field (Row, 6)),
                           Latitude        => Optional_Real (Field (Row, 7)),
                           Baro_Altitude   => Optional_Real (Field (Row, 8)),
                           On_Ground       =>
                             (if Ground.Kind = GNATCOLL.JSON.JSON_Boolean_Type
                              then GNATCOLL.JSON.Get (Ground) else False),
                           Velocity        => Optional_Real (Field (Row, 10)),
                           True_Track      => Optional_Real (Field (Row, 11)),
                           Vertical_Rate   => Optional_Real (Field (Row, 12)),
                           Geo_Altitude    => Optional_Real (Field (Row, 14)),
                           Squawk          => Ada.Strings.Unbounded.To_Unbounded_String
                              (Text (Field (Row, 15))),
                           Spi             =>
                             (if Spi_Value.Kind = GNATCOLL.JSON.JSON_Boolean_Type
                              then GNATCOLL.JSON.Get (Spi_Value) else False),
                           Position_Source => Optional_Integer (Field (Row, 17)),
                           Category        => Optional_Integer (Field (Row, 18)),
                           Collected_At    => Collected_At);
                     begin
                        if Is_Number (Last_Contact)
                          and then Radar.Observations.Is_Valid_Observation (Item)
                        then
                           Result.Append (Item);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end loop;
         end;
      end;
      return Result;
   end Parse_State_Vectors;
end Radar.OpenSky;
