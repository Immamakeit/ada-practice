with ADO;
with ADO.Sessions;
with ADO.Statements;
with Ada.Strings.Unbounded;
with AWA.Services.Contexts;
with EL.Objects;
with Security.Random;
with Servlet.Sessions;
with Servlet.Streams;

package body Radar.Retention.Servlets is
   use type ADO.Identifier;
   use type AWA.Services.Contexts.Service_Context_Access;

   CSRF_ATTRIBUTE : constant String := "radar.retention.csrf";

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
      Age_Days : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Storage_Bytes : Ada.Strings.Unbounded.Unbounded_String
        := Ada.Strings.Unbounded.Null_Unbounded_String;
      Query : ADO.Statements.Query_Statement
        := AWA.Services.Contexts.Get_Session (Context).Create_Statement
          ("SELECT max_age_days::text, max_storage_bytes::text"
           & " FROM radar_retention_config WHERE id = 1");
   begin
      Query.Execute;
      if Query.Has_Elements then
         Age_Days := Ada.Strings.Unbounded.To_Unbounded_String
           (Query.Get_String (0));
         Storage_Bytes := Ada.Strings.Unbounded.To_Unbounded_String
           (Query.Get_String (1));
      end if;
      Session.Set_Attribute (CSRF_ATTRIBUTE, EL.Objects.To_Object (Token));
      Response.Set_Content_Type ("text/html; charset=UTF-8");
      declare
         Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
      begin
         Output.Write
           ("<!doctype html><html lang='ko'><meta charset='utf-8'>"
            & "<title>항적 보관 설정</title><body><main>"
            & "<h1>공용 항적 보관 설정</h1>");
         if Notice'Length > 0 then
            Output.Write ("<p role='status'>" & Escape_HTML (Notice) & "</p>");
         end if;
         Output.Write
           ("<p>기간 또는 용량 한도 중 먼저 도달한 조건으로 오래된 항적을 정리합니다."
            & " 계정과 개인 설정은 정리 대상이 아닙니다.</p>"
            & "<form method='post'><input type='hidden' name='csrf' value='"
            & Escape_HTML (Token) & "'>"
            & "<label>최대 보관 기간(일) <input name='max_age_days'"
            & " type='number' min='1' step='1' required value='"
            & Escape_HTML (Ada.Strings.Unbounded.To_String (Age_Days)) & "'></label>"
            & "<label>최대 항적 용량(바이트) <input name='max_storage_bytes'"
            & " type='number' min='1' step='1' required value='"
            & Escape_HTML (Ada.Strings.Unbounded.To_String (Storage_Bytes)) & "'></label>"
            & "<button type='submit'>보관 한도 저장</button></form>"
            & "<p>용량은 저장된 항적 행의 PostgreSQL 논리 크기를 기준으로 합니다.</p>"
            & "<p><a href='/radar/workspaces/main.html'>대시보드로 돌아가기</a></p>"
            & "</main></body></html>");
      end;
      Response.Set_Status (Servlet.Responses.SC_OK);
   end Show_Page;

   overriding
   procedure Do_Get (Server   : in Retention_Settings_Servlet;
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
   procedure Do_Post (Server   : in Retention_Settings_Servlet;
                      Request  : in out Servlet.Requests.Request'Class;
                      Response : in out Servlet.Responses.Response'Class) is
      pragma Unreferenced (Server);
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => False);
      Stored : constant String
        := (if Session.Is_Valid
            then EL.Objects.To_String (Session.Get_Attribute (CSRF_ATTRIBUTE))
            else "");
      Submitted : constant String := Request.Get_Parameter ("csrf");
      Age_Days : constant String := Request.Get_Parameter ("max_age_days");
      Storage_Bytes : constant String := Request.Get_Parameter ("max_storage_bytes");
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
            Age_Value : constant Long_Long_Integer
              := Long_Long_Integer'Value (Age_Days);
            Storage_Value : constant Long_Long_Integer
              := Long_Long_Integer'Value (Storage_Bytes);
         begin
            if Age_Value <= 0 or else Storage_Value <= 0 then
               Show_Page (Request, Response, "기간과 용량은 0보다 커야 합니다.");
               return;
            end if;
            declare
               DB : ADO.Sessions.Master_Session
                 := AWA.Services.Contexts.Get_Master_Session (Context);
               Update : ADO.Statements.Update_Statement
                 := DB.Create_Statement
                   ("INSERT INTO radar_retention_config"
                    & " (id, max_age_days, max_storage_bytes)"
                    & " VALUES (1, CAST(? AS bigint), CAST(? AS bigint))"
                    & " ON CONFLICT (id) DO UPDATE SET"
                    & " max_age_days = EXCLUDED.max_age_days,"
                    & " max_storage_bytes = EXCLUDED.max_storage_bytes,"
                    & " updated_at = CURRENT_TIMESTAMP");
               Changed : Integer;
            begin
               Update.Add_Param (Age_Days);
               Update.Add_Param (Storage_Bytes);
               Update.Execute (Changed);
               Session.Remove_Attribute (CSRF_ATTRIBUTE);
            end;
            Show_Page (Request, Response, "공용 항적 보관 한도를 저장했습니다.");
         end;
      exception
         when Constraint_Error =>
            Show_Page (Request, Response, "양의 정수 기간과 용량을 입력해 주세요.");
         when others =>
            Response.Set_Status (Servlet.Responses.SC_INTERNAL_SERVER_ERROR);
      end;
   end Do_Post;
end Radar.Retention.Servlets;
