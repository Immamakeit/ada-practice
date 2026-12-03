with Ada.Calendar;
with Ada.Strings.Unbounded;
with ADO.Sessions;
with AWA.Services.Contexts;
with GNATCOLL.JSON;
with Radar.Observations.Store;
with Servlet.Streams;

package body Radar.Replay.Servlets is
   use type Ada.Calendar.Time;
   use type AWA.Services.Contexts.Service_Context_Access;

   Epoch : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);

   procedure Do_Get (Server   : in Replay_Data_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class) is
      pragma Unreferenced (Server);
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
   begin
      if Context = null then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;

      begin
         declare
            Icao24 : constant String := Request.Get_Parameter ("icao24");
            From_Time : constant Ada.Calendar.Time := Epoch + Duration
              (Long_Float'Value (Request.Get_Parameter ("from")));
            Until_Time : constant Ada.Calendar.Time := Epoch + Duration
              (Long_Float'Value (Request.Get_Parameter ("until")));
         begin
            if From_Time > Until_Time then
               Response.Set_Status (Servlet.Responses.SC_BAD_REQUEST);
               return;
            end if;

            declare
               DB : ADO.Sessions.Master_Session :=
                 AWA.Services.Contexts.Get_Master_Session (Context);
               Items : constant Radar.Observations.Store.Observation_Vectors.Vector :=
                 Radar.Observations.Store.Search
                   (DB, Icao24, From_Time, Until_Time);
               Results : GNATCOLL.JSON.JSON_Array;
            begin
               for Item of Items loop
                  declare
                     Row : constant GNATCOLL.JSON.JSON_Value
                       := GNATCOLL.JSON.Create_Object;
                  begin
                     GNATCOLL.JSON.Set_Field
                       (Row, "icao24", Ada.Strings.Unbounded.To_String (Item.Icao24));
                     GNATCOLL.JSON.Set_Field
                       (Row, "callsign", Ada.Strings.Unbounded.To_String (Item.Callsign));
                     GNATCOLL.JSON.Set_Field_Long_Float
                       (Row, "observedAt",
                        Long_Float (Item.Observed_At.Value - Epoch));
                     GNATCOLL.JSON.Set_Field_Long_Float
                       (Row, "collectedAt", Long_Float (Item.Collected_At - Epoch));
                     GNATCOLL.JSON.Set_Field
                       (Row, "onGround", Item.On_Ground);
                     GNATCOLL.JSON.Set_Field
                       (Row, "spi", Item.Spi);
                     if Item.Longitude.Has_Value then
                        GNATCOLL.JSON.Set_Field_Long_Float
                          (Row, "longitude", Item.Longitude.Value);
                        GNATCOLL.JSON.Set_Field_Long_Float
                          (Row, "latitude", Item.Latitude.Value);
                     else
                        GNATCOLL.JSON.Set_Field
                          (Row, "longitude", GNATCOLL.JSON.Create);
                        GNATCOLL.JSON.Set_Field
                          (Row, "latitude", GNATCOLL.JSON.Create);
                     end if;
                     if Item.Baro_Altitude.Has_Value then
                        GNATCOLL.JSON.Set_Field_Long_Float
                          (Row, "altitude", Item.Baro_Altitude.Value);
                     else
                        GNATCOLL.JSON.Set_Field
                          (Row, "altitude", GNATCOLL.JSON.Create);
                     end if;
                     if Item.Velocity.Has_Value then
                        GNATCOLL.JSON.Set_Field_Long_Float
                          (Row, "velocity", Item.Velocity.Value);
                     else
                        GNATCOLL.JSON.Set_Field
                          (Row, "velocity", GNATCOLL.JSON.Create);
                     end if;
                     if Item.True_Track.Has_Value then
                        GNATCOLL.JSON.Set_Field_Long_Float
                          (Row, "track", Item.True_Track.Value);
                     else
                        GNATCOLL.JSON.Set_Field
                          (Row, "track", GNATCOLL.JSON.Create);
                     end if;
                     GNATCOLL.JSON.Append (Results, Row);
                  end;
               end loop;

               Response.Set_Content_Type ("application/json; charset=utf-8");
               Response.Set_Status (Servlet.Responses.SC_OK);
               declare
                  Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
                  Payload : constant String :=
                    GNATCOLL.JSON.Write (GNATCOLL.JSON.Create (Results));
               begin
                  Output.Write (Payload);
               end;
            end;
         end;
      exception
         when Constraint_Error =>
            Response.Set_Status (Servlet.Responses.SC_BAD_REQUEST);
         when others =>
            Response.Set_Status (Servlet.Responses.SC_INTERNAL_SERVER_ERROR);
      end;
   end Do_Get;
end Radar.Replay.Servlets;
