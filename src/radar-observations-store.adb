with ADO.Statements;
with ADO.Parameters;
with Ada.Strings.Unbounded;

package body Radar.Observations.Store is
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
end Radar.Observations.Store;
