with ADO;
with ADO.Statements;
with ADO.Sessions;
with AWA.Services.Contexts;
with EL.Objects;
with Security.Random;
with Servlet.Streams;
with Servlet.Sessions;
with Ada.Strings.Unbounded;

package body Radar.Settings.Servlets is
   use type AWA.Services.Contexts.Service_Context_Access;
   use type ADO.Identifier;

   CSRF_ATTRIBUTE : constant String := "radar.preferences.csrf";

   function Escape_HTML (Value : String) return String is
      Result : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for Ch of Value loop
         case Ch is
            when '&' => Ada.Strings.Unbounded.Append (Result, "&amp;");
            when '<' => Ada.Strings.Unbounded.Append (Result, "&lt;");
            when '>' => Ada.Strings.Unbounded.Append (Result, "&gt;");
            when '"' => Ada.Strings.Unbounded.Append (Result, "&quot;");
            when Character'Val (39) =>
               Ada.Strings.Unbounded.Append (Result, "&#39;");
            when others => Ada.Strings.Unbounded.Append (Result, Ch);
         end case;
      end loop;
      return Ada.Strings.Unbounded.To_String (Result);
   end Escape_HTML;

   function New_CSRF_Token return String is
      Generator : Security.Random.Generator;
   begin
      return Generator.Generate (Bits => 256);
   end New_CSRF_Token;

   procedure Show_Page (Request  : in out Servlet.Requests.Request'Class;
                        Response : in out Servlet.Responses.Response'Class;
                        Notice   : in String := "") is
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
      User_Id : constant ADO.Identifier
        := AWA.Services.Contexts.Get_User_Identifier (Context.all);
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => True);
      Token   : constant String := New_CSRF_Token;
      Latitude  : constant String := "36.5";
      Longitude : constant String := "127.5";
      Zoom      : constant String := "6";
      Filter    : constant String := "all";
      Panels    : constant String := "map,details,filters";
      Query     : ADO.Statements.Query_Statement
        := AWA.Services.Contexts.Get_Session (Context).Create_Statement
          ("SELECT settings->>'center_lat', settings->>'center_lon',"
           & " settings->>'zoom', settings->>'filter', settings->>'panels'"
           & " FROM radar_user_settings WHERE user_id = ?");
   begin
      Query.Add_Param (User_Id);
      Query.Execute;
      if Query.Has_Elements then
         declare
            Lat : constant String := Query.Get_String (0);
            Lon : constant String := Query.Get_String (1);
            Z   : constant String := Query.Get_String (2);
            Fil : constant String := Query.Get_String (3);
            Pan : constant String := Query.Get_String (4);
         begin
            Response.Set_Content_Type ("text/html; charset=UTF-8");
            Session.Set_Attribute
              (CSRF_ATTRIBUTE, EL.Objects.To_Object (Token));
            declare
               Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
            begin
               Output.Write
                 ("<!doctype html><html lang='ko'><meta charset='utf-8'>"
                  & "<title>화면 설정</title><body><main><h1>개인 화면 설정</h1>");
               if Notice'Length > 0 then
                  Output.Write ("<p role='status'>" & Escape_HTML (Notice) & "</p>");
               end if;
               Output.Write
                 ("<form method='post'><input type='hidden' name='csrf' value='"
                  & Escape_HTML (Token) & "'>"
                  & "<label>지도 위도 <input name='center_lat' type='number'"
                  & " min='-90' max='90' step='any' required value='"
                  & Escape_HTML ((if Lat'Length = 0 then Latitude else Lat))
                  & "'></label>"
                  & "<label>지도 경도 <input name='center_lon' type='number'"
                  & " min='-180' max='180' step='any' required value='"
                  & Escape_HTML ((if Lon'Length = 0 then Longitude else Lon))
                  & "'></label>"
                  & "<label>확대 단계 <input name='zoom' type='number'"
                  & " min='2' max='18' step='1' required value='"
                  & Escape_HTML ((if Z'Length = 0 then Zoom else Z)) & "'></label>"
                  & "<label>기본 필터 <select name='filter'>"
                  & "<option value='all'" & (if Fil = "all" then " selected" else "")
                  & ">전체</option><option value='identified'"
                  & (if Fil = "identified" then " selected" else "")
                  & ">식별 정보 있음</option></select></label>"
                  & "<label>패널 순서 <select name='panels'>"
                  & "<option value='map,details,filters'"
                  & (if Pan = "map,details,filters" then " selected" else "")
                  & ">지도·상세·필터</option>"
                  & "<option value='filters,map,details'"
                  & (if Pan = "filters,map,details" then " selected" else "")
                  & ">필터·지도·상세</option></select></label>"
                  & "<button type='submit'>설정 저장</button></form>"
                  & "<p><a href='/radar/workspaces/main.html'>대시보드로 돌아가기</a></p>"
                  & "</main></body></html>");
            end;
            Response.Set_Status (Servlet.Responses.SC_OK);
            return;
         end;
      end if;
      Response.Set_Content_Type ("text/html; charset=UTF-8");
      Session.Set_Attribute (CSRF_ATTRIBUTE, EL.Objects.To_Object (Token));
      declare
         Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
      begin
         Output.Write
           ("<!doctype html><html lang='ko'><meta charset='utf-8'>"
            & "<title>화면 설정</title><body><main><h1>개인 화면 설정</h1>");
         if Notice'Length > 0 then
            Output.Write ("<p role='status'>" & Escape_HTML (Notice) & "</p>");
         end if;
         Output.Write
           ("<form method='post'><input type='hidden' name='csrf' value='"
            & Escape_HTML (Token) & "'>"
            & "<label>지도 위도 <input name='center_lat' type='number' min='-90'"
            & " max='90' step='any' required value='" & Latitude & "'></label>"
            & "<label>지도 경도 <input name='center_lon' type='number' min='-180'"
            & " max='180' step='any' required value='" & Longitude & "'></label>"
            & "<label>확대 단계 <input name='zoom' type='number' min='2' max='18'"
            & " step='1' required value='" & Zoom & "'></label>"
            & "<label>기본 필터 <select name='filter'><option value='all'>전체</option>"
            & "<option value='identified'>식별 정보 있음</option></select></label>"
            & "<label>패널 순서 <select name='panels'>"
            & "<option value='map,details,filters'>지도·상세·필터</option>"
            & "<option value='filters,map,details'>필터·지도·상세</option>"
            & "</select></label><button type='submit'>설정 저장</button></form>"
            & "<p><a href='/radar/workspaces/main.html'>대시보드로 돌아가기</a></p>"
            & "</main></body></html>");
      end;
      Response.Set_Status (Servlet.Responses.SC_OK);
   end Show_Page;

   overriding
   procedure Do_Get (Server   : in Preferences_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class) is
      pragma Unreferenced (Server);
   begin
      if AWA.Services.Contexts.Current = null then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      Show_Page (Request, Response);
   end Do_Get;

   overriding
   procedure Do_Post (Server   : in Preferences_Servlet;
                      Request  : in out Servlet.Requests.Request'Class;
                      Response : in out Servlet.Responses.Response'Class) is
      pragma Unreferenced (Server);
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => False);
      Stored  : constant String
        := (if Session.Is_Valid
            then EL.Objects.To_String (Session.Get_Attribute (CSRF_ATTRIBUTE))
            else "");
      Submitted : constant String := Request.Get_Parameter ("csrf");
      Latitude  : constant String := Request.Get_Parameter ("center_lat");
      Longitude : constant String := Request.Get_Parameter ("center_lon");
      Zoom      : constant String := Request.Get_Parameter ("zoom");
      Filter    : constant String := Request.Get_Parameter ("filter");
      Panels    : constant String := Request.Get_Parameter ("panels");
   begin
      if Context = null or else Stored'Length = 0 or else Submitted /= Stored then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;

      begin
         declare
            Lat_Value  : constant Float := Float'Value (Latitude);
            Lon_Value  : constant Float := Float'Value (Longitude);
            Zoom_Value : constant Integer := Integer'Value (Zoom);
         begin
            if Lat_Value < -90.0 or else Lat_Value > 90.0
              or else Lon_Value < -180.0 or else Lon_Value > 180.0
              or else Zoom_Value < 2 or else Zoom_Value > 18
              or else (Filter /= "all" and then Filter /= "identified")
              or else (Panels /= "map,details,filters"
                       and then Panels /= "filters,map,details")
            then
               Show_Page (Request, Response, "입력한 설정값을 확인해 주세요.");
               return;
            end if;

            declare
               User_Id : constant ADO.Identifier
                 := AWA.Services.Contexts.Get_User_Identifier (Context.all);
               DB      : ADO.Sessions.Master_Session
                 := AWA.Services.Contexts.Get_Master_Session (Context);
               Update  : ADO.Statements.Update_Statement
                 := DB.Create_Statement
                   ("INSERT INTO radar_user_settings (user_id, settings)"
                    & " VALUES (?, CAST(? AS jsonb))"
                    & " ON CONFLICT (user_id) DO UPDATE SET"
                    & " settings = EXCLUDED.settings, updated_at = CURRENT_TIMESTAMP");
               Changed : Integer;
               Settings : constant String
                 := "{""center_lat"":" & Float'Image (Lat_Value)
                    & ",""center_lon"":" & Float'Image (Lon_Value)
                    & ",""zoom"":" & Integer'Image (Zoom_Value)
                    & ",""filter"":""" & Filter
                    & """,""panels"":""" & Panels & """}";
            begin
               Update.Add_Param (User_Id);
               Update.Add_Param (Settings);
               Update.Execute (Changed);
               Session.Remove_Attribute (CSRF_ATTRIBUTE);
            end;
         end;
         Show_Page (Request, Response, "개인 설정을 저장했습니다.");
      exception
         when Constraint_Error =>
            Show_Page (Request, Response, "숫자 입력을 확인해 주세요.");
      end;
   end Do_Post;
end Radar.Settings.Servlets;
