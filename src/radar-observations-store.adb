with Ada.Calendar;
with ADO.Statements;
with ADO.Parameters;
with Ada.Strings.Unbounded;

package body Radar.Observations.Store is
   use type Ada.Calendar.Time;

   function Is_Hex_Digit (Value : Character) return Boolean is
     (Value in '0' .. '9' or else Value in 'a' .. 'f' or else Value in 'A' .. 'F');

   procedure Add_Optional (Query : in out ADO.Statements.Update_Statement;
                           Value : in Radar.Observations.Optional_Real) is
   begin
      if Value.Has_Value then
         ADO.Parameters.Bind_Param
           (ADO.Parameters.Abstract_List (Query), Query.Length + 1, Value.Value);
      else
         Query.Add_Null_Param;
      end if;
   end Add_Optional;

   procedure Add_Optional (Query : in out ADO.Statements.Update_Statement;
                           Value : in Radar.Observations.Optional_Integer) is
   begin
      if Value.Has_Value then
         Query.Add_Param (Value.Value);
      else
         Query.Add_Null_Param;
      end if;
   end Add_Optional;

   procedure Add_Optional (Query : in out ADO.Statements.Update_Statement;
                           Value : in Radar.Observations.Optional_Time) is
   begin
      if Value.Has_Value then
         Query.Add_Param (Value.Value);
      else
         Query.Add_Null_Param;
      end if;
   end Add_Optional;

   procedure Save (DB   : in out ADO.Sessions.Master_Session;
                   Item : in Radar.Observations.Observation) is
      Query   : ADO.Statements.Update_Statement;
      Changed : Integer;
   begin
      if not Radar.Observations.Is_Valid_Observation (Item) then
         raise Invalid_Observation with "항적 관측값 형식이 올바르지 않습니다.";
      end if;

      Query := DB.Create_Statement
        ("INSERT INTO radar_track_observation"
         & " (icao24, callsign, origin_country, observed_at, last_contact_at,"
         & " longitude, latitude, baro_altitude, on_ground, velocity, true_track,"
         & " vertical_rate, geo_altitude, squawk, spi, position_source, category,"
         & " collected_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
         & " ON CONFLICT (icao24, last_contact_at) DO NOTHING");
      Query.Add_Param (Item.Icao24);
      Query.Add_Param (Item.Callsign);
      Query.Add_Param (Item.Origin_Country);
      Add_Optional (Query, Item.Observed_At);
      Query.Add_Param (Item.Last_Contact_At);
      Add_Optional (Query, Item.Longitude);
      Add_Optional (Query, Item.Latitude);
      Add_Optional (Query, Item.Baro_Altitude);
      Query.Add_Param (Item.On_Ground);
      Add_Optional (Query, Item.Velocity);
      Add_Optional (Query, Item.True_Track);
      Add_Optional (Query, Item.Vertical_Rate);
      Add_Optional (Query, Item.Geo_Altitude);
      Query.Add_Param (Item.Squawk);
      Query.Add_Param (Item.Spi);
      Add_Optional (Query, Item.Position_Source);
      Add_Optional (Query, Item.Category);
      Query.Add_Param (Item.Collected_At);
      Query.Execute (Changed);
   end Save;

   function Search (DB         : in out ADO.Sessions.Master_Session;
                    Icao24     : String;
                    From_Time  : Ada.Calendar.Time;
                    Until_Time : Ada.Calendar.Time)
                    return Observation_Vectors.Vector is
      Result : Observation_Vectors.Vector;
      Query  : ADO.Statements.Query_Statement
        := DB.Create_Statement
          ("SELECT icao24, callsign, origin_country, observed_at,"
           & " last_contact_at, longitude, latitude, baro_altitude, on_ground,"
           & " velocity, true_track, vertical_rate, geo_altitude, squawk, spi,"
           & " position_source, category, collected_at"
           & " FROM radar_track_observation"
           & " WHERE icao24 = ? AND observed_at IS NOT NULL"
           & " AND observed_at >= ? AND observed_at <= ?"
           & " ORDER BY observed_at, collected_at");
   begin
      if Icao24'Length /= 6
        or else not (for all C of Icao24 => Is_Hex_Digit (C))
        or else From_Time > Until_Time
      then
         return Result;
      end if;

      Query.Add_Param (Icao24);
      Query.Add_Param (From_Time);
      Query.Add_Param (Until_Time);
      Query.Execute;
      while Query.Has_Elements loop
         declare
            Item : Radar.Observations.Observation;
         begin
            Item.Icao24 := Ada.Strings.Unbounded.To_Unbounded_String
              (Query.Get_String (0));
            Item.Callsign := Ada.Strings.Unbounded.To_Unbounded_String
              (Query.Get_String (1));
            Item.Origin_Country := Ada.Strings.Unbounded.To_Unbounded_String
              (Query.Get_String (2));
            Item.Observed_At := (Has_Value => True, Value => Query.Get_Time (3));
            Item.Last_Contact_At := Query.Get_Time (4);
            if not Query.Is_Null (5) then
               Item.Longitude := (Has_Value => True, Value => Query.Get_Long_Float (5));
            end if;
            if not Query.Is_Null (6) then
               Item.Latitude := (Has_Value => True, Value => Query.Get_Long_Float (6));
            end if;
            if not Query.Is_Null (7) then
               Item.Baro_Altitude := (Has_Value => True, Value => Query.Get_Long_Float (7));
            end if;
            Item.On_Ground := Query.Get_Boolean (8);
            if not Query.Is_Null (9) then
               Item.Velocity := (Has_Value => True, Value => Query.Get_Long_Float (9));
            end if;
            if not Query.Is_Null (10) then
               Item.True_Track := (Has_Value => True, Value => Query.Get_Long_Float (10));
            end if;
            if not Query.Is_Null (11) then
               Item.Vertical_Rate :=
                 (Has_Value => True, Value => Query.Get_Long_Float (11));
            end if;
            if not Query.Is_Null (12) then
               Item.Geo_Altitude :=
                 (Has_Value => True, Value => Query.Get_Long_Float (12));
            end if;
            Item.Squawk := Ada.Strings.Unbounded.To_Unbounded_String
              (Query.Get_String (13));
            Item.Spi := Query.Get_Boolean (14);
            if not Query.Is_Null (15) then
               Item.Position_Source :=
                 (Has_Value => True, Value => Query.Get_Integer (15));
            end if;
            if not Query.Is_Null (16) then
               Item.Category :=
                 (Has_Value => True, Value => Query.Get_Integer (16));
            end if;
            Item.Collected_At := Query.Get_Time (17);
            Result.Append (Item);
         end;
         Query.Next;
      end loop;
      return Result;
   end Search;

   function Latest_In_Area
     (DB             : in out ADO.Sessions.Master_Session;
      Min_Latitude   : Long_Float;
      Max_Latitude   : Long_Float;
      Min_Longitude  : Long_Float;
      Max_Longitude  : Long_Float)
      return Observation_Vectors.Vector is
      Result : Observation_Vectors.Vector;
   begin
      if Min_Latitude < -90.0 or else Max_Latitude > 90.0
        or else Min_Longitude < -180.0 or else Max_Longitude > 180.0
        or else Min_Latitude > Max_Latitude
        or else Min_Longitude > Max_Longitude
      then
         raise Invalid_Region with "항적 조회 범위가 WGS84 좌표 범위를 벗어났습니다.";
      end if;

      declare
         Query : ADO.Statements.Query_Statement
           := DB.Create_Statement
             ("SELECT DISTINCT ON (icao24) icao24, callsign, observed_at,"
              & " last_contact_at, longitude, latitude, baro_altitude, on_ground,"
              & " velocity, true_track, collected_at"
              & " FROM radar_track_observation"
              & " WHERE latitude BETWEEN ? AND ?"
              & " AND longitude BETWEEN ? AND ? AND observed_at IS NOT NULL"
              & " ORDER BY icao24, observed_at DESC, collected_at DESC");
      begin
         ADO.Parameters.Bind_Param
           (ADO.Parameters.Abstract_List (Query), Query.Length + 1, Min_Latitude);
         ADO.Parameters.Bind_Param
           (ADO.Parameters.Abstract_List (Query), Query.Length + 1, Max_Latitude);
         ADO.Parameters.Bind_Param
           (ADO.Parameters.Abstract_List (Query), Query.Length + 1, Min_Longitude);
         ADO.Parameters.Bind_Param
           (ADO.Parameters.Abstract_List (Query), Query.Length + 1, Max_Longitude);
         Query.Execute;
         while Query.Has_Elements loop
            declare
               Item : Radar.Observations.Observation;
            begin
               Item.Icao24 := Ada.Strings.Unbounded.To_Unbounded_String
                 (Query.Get_String (0));
               Item.Callsign := Ada.Strings.Unbounded.To_Unbounded_String
                 (Query.Get_String (1));
               Item.Observed_At :=
                 (Has_Value => True, Value => Query.Get_Time (2));
               Item.Last_Contact_At := Query.Get_Time (3);
               Item.Longitude :=
                 (Has_Value => True, Value => Query.Get_Long_Float (4));
               Item.Latitude :=
                 (Has_Value => True, Value => Query.Get_Long_Float (5));
               if not Query.Is_Null (6) then
                  Item.Baro_Altitude :=
                    (Has_Value => True, Value => Query.Get_Long_Float (6));
               end if;
               Item.On_Ground := Query.Get_Boolean (7);
               if not Query.Is_Null (8) then
                  Item.Velocity :=
                    (Has_Value => True, Value => Query.Get_Long_Float (8));
               end if;
               if not Query.Is_Null (9) then
                  Item.True_Track :=
                    (Has_Value => True, Value => Query.Get_Long_Float (9));
               end if;
               Item.Collected_At := Query.Get_Time (10);
               Result.Append (Item);
            end;
            Query.Next;
         end loop;
      end;
      return Result;
   end Latest_In_Area;
end Radar.Observations.Store;
