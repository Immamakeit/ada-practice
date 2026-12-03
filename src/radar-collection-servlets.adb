with ADO;
with ADO.Statements;
with ADO.Sessions;
with AWA.Services.Contexts;
with EL.Objects;
with Security.Random;
with Servlet.Streams;
with Servlet.Sessions;
with Ada.Strings.Unbounded;
with Ada.Exceptions;
with Ada.Text_IO;

package body Radar.Collection.Servlets is
   use type ADO.Identifier;
   use type AWA.Services.Contexts.Service_Context_Access;

   CSRF_ATTRIBUTE : constant String := "radar.collection.csrf";

   function Is_Admin return Boolean is
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
   begin
      if Context = null then
         return False;
      end if;
      declare
         User_Id : constant ADO.Identifier
           := AWA.Services.Contexts.Get_User_Identifier (Context.all);
         Query : ADO.Statements.Query_Statement
           := AWA.Services.Contexts.Get_Session (Context).Create_Statement
             ("SELECT COUNT(*) FROM radar_user_role"
              & " WHERE user_id = ? AND role = 'admin'");
      begin
         Query.Add_Param (User_Id);
         Query.Execute;
         return User_Id /= ADO.NO_IDENTIFIER and then Query.Get_Integer (0) = 1;
      end;
   exception
      when others => return False;
   end Is_Admin;

   function Escape_HTML (Value : String) return String is
      Result : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for Ch of Value loop
         case Ch is
            when '&' => Ada.Strings.Unbounded.Append (Result, "&amp;");
            when '<' => Ada.Strings.Unbounded.Append (Result, "&lt;");
            when '>' => Ada.Strings.Unbounded.Append (Result, "&gt;");
            when '"' => Ada.Strings.Unbounded.Append (Result, "&quot;");
            when Character'Val (39) => Ada.Strings.Unbounded.Append (Result, "&#39;");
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
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => True);
      Token   : constant String := New_CSRF_Token;
      Min_Lat : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Max_Lat : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Min_Lon : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Max_Lon : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Poll    : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Query   : ADO.Statements.Query_Statement
        := AWA.Services.Contexts.Get_Session (Context).Create_Statement
          ("SELECT CAST(min_latitude AS text), CAST(max_latitude AS text),"
           & " CAST(min_longitude AS text), CAST(max_longitude AS text),"
           & " CAST(poll_seconds AS text)"
           & " FROM radar_collection_config WHERE id = 1");
   begin
      Query.Execute;
      if Query.Has_Elements then
         Min_Lat := Ada.Strings.Unbounded.To_Unbounded_String (Query.Get_String (0));
         Max_Lat := Ada.Strings.Unbounded.To_Unbounded_String (Query.Get_String (1));
         Min_Lon := Ada.Strings.Unbounded.To_Unbounded_String (Query.Get_String (2));
         Max_Lon := Ada.Strings.Unbounded.To_Unbounded_String (Query.Get_String (3));
         Poll := Ada.Strings.Unbounded.To_Unbounded_String (Query.Get_String (4));
      end if;
      Session.Set_Attribute (CSRF_ATTRIBUTE, EL.Objects.To_Object (Token));
      Response.Set_Content_Type ("text/html; charset=UTF-8");
      declare
         Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
      begin
         Output.Write
           ("<!doctype html><html lang='ko'><meta charset='utf-8'>"
            & "<title>항적 수집 설정</title><body><main><h1>항적 수집 설정</h1>");
         if Notice'Length > 0 then
            Output.Write ("<p role='status'>" & Escape_HTML (Notice) & "</p>");
         end if;
         Output.Write
           ("<p>한국 주변 수집 범위와 주기를 입력하세요. 기본값은 정하지 않았습니다.</p>"
            & "<form method='post'><input type='hidden' name='csrf' value='"
            & Escape_HTML (Token) & "'>");
         Output.Write
           ("<label>최소 위도 <input name='min_latitude' type='number' min='-90'"
            & " max='90' step='any' required value='" & Escape_HTML (Ada.Strings.Unbounded.To_String (Min_Lat))
            & "'></label><label>최대 위도 <input name='max_latitude' type='number'"
            & " min='-90' max='90' step='any' required value='" & Escape_HTML (Ada.Strings.Unbounded.To_String (Max_Lat))
            & "'></label><label>최소 경도 <input name='min_longitude' type='number'"
            & " min='-180' max='180' step='any' required value='" & Escape_HTML (Ada.Strings.Unbounded.To_String (Min_Lon))
            & "'></label><label>최대 경도 <input name='max_longitude' type='number'"
            & " min='-180' max='180' step='any' required value='" & Escape_HTML (Ada.Strings.Unbounded.To_String (Max_Lon))
            & "'></label><label>수집 주기(초) <input name='poll_seconds' type='number'"
            & " min='10' max='3600' step='1' required value='" & Escape_HTML (Ada.Strings.Unbounded.To_String (Poll))
            & "'></label><button type='submit'>설정 저장</button></form>"
            & "<p><a href='/radar/workspaces/main.html'>대시보드로 돌아가기</a></p>"
            & "</main></body></html>");
      end;
      Response.Set_Status (Servlet.Responses.SC_OK);
   exception
      when Error : others =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "수집 설정 화면 오류: " & Ada.Exceptions.Exception_Name (Error));
         raise;
   end Show_Page;

   overriding
   procedure Do_Get (Server   : in Collection_Settings_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class) is
      pragma Unreferenced (Server);
   begin
      if not Is_Admin then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      Show_Page (Request, Response);
   end Do_Get;

   overriding
   procedure Do_Post (Server   : in Collection_Settings_Servlet;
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
      Min_Lat   : constant String := Request.Get_Parameter ("min_latitude");
      Max_Lat   : constant String := Request.Get_Parameter ("max_latitude");
      Min_Lon   : constant String := Request.Get_Parameter ("min_longitude");
      Max_Lon   : constant String := Request.Get_Parameter ("max_longitude");
      Poll_Text : constant String := Request.Get_Parameter ("poll_seconds");
   begin
      if not Is_Admin then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      if Stored'Length = 0 or else Submitted /= Stored then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      begin
         declare
            Min_Lat_Value : constant Float := Float'Value (Min_Lat);
            Max_Lat_Value : constant Float := Float'Value (Max_Lat);
            Min_Lon_Value : constant Float := Float'Value (Min_Lon);
            Max_Lon_Value : constant Float := Float'Value (Max_Lon);
            Poll_Seconds  : constant Integer := Integer'Value (Poll_Text);
         begin
            if Min_Lat_Value < -90.0 or else Max_Lat_Value > 90.0
              or else Min_Lat_Value >= Max_Lat_Value
              or else Min_Lon_Value < -180.0 or else Max_Lon_Value > 180.0
              or else Min_Lon_Value >= Max_Lon_Value
              or else Poll_Seconds < 10 or else Poll_Seconds > 3_600
            then
               Show_Page (Request, Response, "좌표 범위와 수집 주기를 확인해 주세요.");
               return;
            end if;
            declare
               DB : ADO.Sessions.Master_Session
                 := AWA.Services.Contexts.Get_Master_Session (Context);
               Update : ADO.Statements.Update_Statement
                 := DB.Create_Statement
                   ("INSERT INTO radar_collection_config"
                    & " (id, min_latitude, max_latitude, min_longitude,"
                    & " max_longitude, poll_seconds)"
                    & " VALUES (1, CAST(? AS double precision),"
                    & " CAST(? AS double precision), CAST(? AS double precision),"
                    & " CAST(? AS double precision), ?)"
                    & " ON CONFLICT (id) DO UPDATE SET"
                    & " min_latitude = EXCLUDED.min_latitude,"
                    & " max_latitude = EXCLUDED.max_latitude,"
                    & " min_longitude = EXCLUDED.min_longitude,"
                    & " max_longitude = EXCLUDED.max_longitude,"
                    & " poll_seconds = EXCLUDED.poll_seconds,"
                    & " updated_at = CURRENT_TIMESTAMP");
               Changed : Integer;
            begin
               Update.Add_Param (Min_Lat);
               Update.Add_Param (Max_Lat);
               Update.Add_Param (Min_Lon);
               Update.Add_Param (Max_Lon);
               Update.Add_Param (Poll_Seconds);
               Update.Execute (Changed);
               Session.Remove_Attribute (CSRF_ATTRIBUTE);
            end;
            Show_Page (Request, Response, "수집 설정을 저장했습니다.");
         end;
      exception
         when Constraint_Error =>
            Show_Page (Request, Response, "좌표와 수집 주기를 숫자로 입력해 주세요.");
      end;
   end Do_Post;
end Radar.Collection.Servlets;
