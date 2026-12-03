with ADO;
with ADO.Sessions;
with ADO.Statements;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AWA.Services.Contexts;
with EL.Objects;
with Radar.Retention.Store;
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

   function Image (Value : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim (Long_Long_Integer'Image (Value), Ada.Strings.Both));

   procedure Show_Page (Request  : in out Servlet.Requests.Request'Class;
                        Response : in out Servlet.Responses.Response'Class;
                        Notice   : in String := "") is
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => True);
      Token   : constant String := New_CSRF_Token;
      DB : ADO.Sessions.Master_Session
        := AWA.Services.Contexts.Get_Master_Session (Context);
      Limits : constant Radar.Retention.Store.Policy
        := Radar.Retention.Store.Read_Policy (DB);
      Usage : constant Long_Long_Integer
        := Radar.Retention.Store.Logical_Usage (DB);
      Last : constant Radar.Retention.Store.Run_Summary
        := Radar.Retention.Store.Last_Run (DB);
   begin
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
            & " 계정과 개인 설정은 정리 대상이 아닙니다.</p>");
         if Limits.Max_Age_Days = 0 or else Limits.Max_Storage_Bytes = 0 then
            Output.Write ("<p role='status'>보관 한도를 아직 설정하지 않았습니다.</p>");
         end if;
         Output.Write
           ("<form method='post'><input type='hidden' name='action' value='save'>"
            & "<input type='hidden' name='csrf' value='"
            & Escape_HTML (Token) & "'>"
            & "<label>최대 보관 기간(일) <input name='max_age_days'"
            & " type='number' min='1' step='1' required value='"
            & (if Limits.Max_Age_Days > 0 then Image (Limits.Max_Age_Days) else "")
            & "'></label>"
            & "<label>최대 항적 용량(바이트) <input name='max_storage_bytes'"
            & " type='number' min='1' step='1' required value='"
            & (if Limits.Max_Storage_Bytes > 0
               then Image (Limits.Max_Storage_Bytes) else "") & "'></label>"
            & "<button type='submit'>보관 한도 저장</button></form>"
            & "<p>현재 항적 논리 사용량: " & Image (Usage) & " 바이트</p>");
         if Limits.Max_Storage_Bytes > 0 then
            Output.Write ("<p>용량 한도: "
              & Image (Limits.Max_Storage_Bytes) & " 바이트</p>");
         end if;
         Output.Write
           ("<p>용량은 저장된 항적 행의 PostgreSQL 논리 크기를 기준으로 합니다.</p>"
            & "<form method='post'><input type='hidden' name='action' value='run'>"
            & "<input type='hidden' name='csrf' value='" & Escape_HTML (Token)
            & "'><button type='submit'>지금 정리 실행</button></form>");
         if Last.Has_Run then
            Output.Write
              ("<h2>최근 정리 결과</h2><dl><dt>완료 시각</dt><dd>"
               & Escape_HTML (Ada.Strings.Unbounded.To_String (Last.Completed_At))
               & "</dd><dt>상태</dt><dd>"
               & Escape_HTML (Ada.Strings.Unbounded.To_String (Last.Status))
               & "</dd><dt>삭제 항적</dt><dd>"
               & Image (Last.Deleted_Rows) & "건</dd><dt>실행 전 사용량</dt><dd>"
               & Image (Last.Used_Before) & " 바이트</dd><dt>실행 후 사용량</dt><dd>"
               & Image (Last.Used_After) & " 바이트</dd></dl>");
         else
            Output.Write ("<p>최근 정리 결과: 아직 실행되지 않았습니다.</p>");
         end if;
         Output.Write
           ("<p><a href='/radar/workspaces/main.html'>대시보드로 돌아가기</a></p>"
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
      Action : constant String := Request.Get_Parameter ("action");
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
      if Action = "run" then
         declare
            DB : ADO.Sessions.Master_Session
              := AWA.Services.Contexts.Get_Master_Session (Context);
            Limits : constant Radar.Retention.Store.Policy
              := Radar.Retention.Store.Read_Policy (DB);
         begin
            if Limits.Max_Age_Days <= 0 or else Limits.Max_Storage_Bytes <= 0 then
               Show_Page (Request, Response, "먼저 보관 기간과 용량 한도를 저장해 주세요.");
               return;
            end if;
            declare
               Result : constant Radar.Retention.Store.Cleanup_Result
                 := Radar.Retention.Store.Cleanup (DB, Limits);
            begin
               Radar.Retention.Store.Record_Run (DB, Limits, Result);
               Session.Remove_Attribute (CSRF_ATTRIBUTE);
               Show_Page
                 (Request, Response,
                  "정리가 완료됐습니다. 삭제 "
                  & Natural'Image (Result.Deleted_Rows) & "건.");
            end;
         end;
         return;
      elsif Action /= "save" then
         Response.Set_Status (Servlet.Responses.SC_BAD_REQUEST);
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
