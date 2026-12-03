with ADO;
with ADO.Statements;
with ADO.Sessions;
with AWA.Mail.Clients;
with AWA.Mail.Modules;
with AWA.Services.Contexts;
with AWA.Users.Models;
with AWA.Users.Modules;
with AWA.Users.Services;
with EL.Objects;
with Security.Random;
with Servlet.Streams;
with Servlet.Sessions;
with Util.Beans.Objects;
with Ada.Strings.Unbounded;
with Ada.Exceptions;
with Ada.Text_IO;

package body Radar.Accounts.Servlets is
   use type ADO.Identifier;
   use type AWA.Users.Services.User_Service_Access;
   use type AWA.Mail.Modules.Mail_Module_Access;
   use type AWA.Mail.Clients.Mail_Message_Access;
   use type AWA.Services.Contexts.Service_Context_Access;

   CSRF_ATTRIBUTE : constant String := "radar.accounts.csrf";
   Account_Creation_Failed : exception;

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
         Session : ADO.Sessions.Session
           := AWA.Services.Contexts.Get_Session (Context);
         Query   : ADO.Statements.Query_Statement
           := Session.Create_Statement
             ("SELECT COUNT(*) FROM radar_user_role"
              & " WHERE user_id = ? AND role = 'admin'");
      begin
         if User_Id = ADO.NO_IDENTIFIER then
            return False;
         end if;
         Query.Add_Param (User_Id);
         Query.Execute;
         return Query.Get_Integer (0) = 1;
      end;
   exception
      when others =>
         return False;
   end Is_Admin;

   function Escape_HTML (Value : String) return String is
      Result : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for Ch of Value loop
         case Ch is
            when '&'  => Ada.Strings.Unbounded.Append (Result, "&amp;");
            when '<'  => Ada.Strings.Unbounded.Append (Result, "&lt;");
            when '>'  => Ada.Strings.Unbounded.Append (Result, "&gt;");
            when '"'  => Ada.Strings.Unbounded.Append (Result, "&quot;");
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

   procedure Create_Invited_Account
     (Context : in out AWA.Services.Contexts.Service_Context'Class;
      Email   : in String;
      Role    : in String) is
      Stage : Natural := 0;
   begin
      Stage := 1;
      declare
         Manager : AWA.Users.Services.User_Service_Access;
         User    : AWA.Users.Models.User_Ref;
         Address : AWA.Users.Models.Email_Ref;
         Key     : AWA.Users.Models.Access_Key_Ref;
         Mailer  : AWA.Mail.Modules.Mail_Module_Access;
         Message : AWA.Mail.Clients.Mail_Message_Access;
         DB      : ADO.Sessions.Master_Session;
         Existing : ADO.Statements.Query_Statement;
      begin
         Manager := AWA.Users.Modules.Get_User_Manager;
         if Manager = null then
            raise Program_Error with "사용자 관리 서비스를 사용할 수 없습니다.";
         end if;

         Stage := 2;
         DB := AWA.Services.Contexts.Get_Master_Session
           (AWA.Services.Contexts.Current);
         Stage := 3;
         Existing := DB.Create_Statement
           ("SELECT COUNT(*) FROM awa_email WHERE LOWER(email) = LOWER(?)");
         Stage := 5;
         Context.Start;
         Existing.Bind_Param (1, Email);
         Existing.Execute;
         if Existing.Get_Integer (0) > 0 then
            Context.Rollback;
            raise AWA.Users.Services.User_Exist;
         end if;

         Stage := 3;
         Address.Set_Email (Email);
         Address.Set_User_Id (0);
         Address.Save (DB);
         User.Set_Email (Address);
         User.Set_Name (Email);
         User.Set_Status (AWA.Users.Models.USER_REGISTERED);
         Stage := 4;
         User.Save (DB);
         Address.Set_User_Id (User.Get_Id);
         Address.Save (DB);

         Stage := 5;
         Manager.Create_Access_Key
           (User    => User,
            Key     => Key,
            Kind    => AWA.Users.Models.SIGNUP_KEY,
            Expire  => 86_400.0,
            Session => DB);
         Stage := 6;
         Mailer := AWA.Mail.Modules.Get_Mail_Module;
         if Mailer = null then
            raise Program_Error with "메일 전송 모듈을 사용할 수 없습니다.";
         end if;
         Message := Mailer.Create_Message;
         if Message = null then
            raise Program_Error with "메일 메시지를 만들 수 없습니다.";
         end if;
         Message.Set_From ("Ada Practice", "no-reply@example.invalid");
         Message.Add_Recipient
           (Kind => AWA.Mail.Clients.TO, Name => Email, Address => Email);
         Message.Set_Subject ("Ada Practice 계정 초대");
         Message.Set_Body
           (Content => Ada.Strings.Unbounded.To_Unbounded_String
              ("계정 초대가 도착했습니다." & ASCII.LF
               & "24시간 안에 다음 주소를 열어 암호를 설정해 주세요." & ASCII.LF
               & "http://localhost:8080/radar/auth/validate/"
               & Key.Get_Access_Key),
            Alternative => Ada.Strings.Unbounded.Null_Unbounded_String);
         Message.Send;

         Stage := 7;
         ADO.Sessions.Execute
           (DB,
            "INSERT INTO radar_user_role (user_id, role) VALUES ("
            & ADO.Identifier'Image (User.Get_Id) & ", '" & Role & "')");
         Stage := 8;
         Context.Commit;
      end;
   exception
      when AWA.Users.Services.User_Exist =>
         raise;
      when Error : others =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "계정 초대 처리 실패: " & Ada.Exceptions.Exception_Name (Error));
         raise Account_Creation_Failed with Natural'Image (Stage);
   end Create_Invited_Account;

   procedure Show_Page (Request  : in out Servlet.Requests.Request'Class;
                        Response : in out Servlet.Responses.Response'Class;
                        Message  : in String := "") is
      Context : constant AWA.Services.Contexts.Service_Context_Access
        := AWA.Services.Contexts.Current;
      Token   : constant String := New_CSRF_Token;
      Session : Servlet.Sessions.Session := Request.Get_Session (Create => True);
   begin
      Session.Set_Attribute (CSRF_ATTRIBUTE, EL.Objects.To_Object (Token));
      Response.Set_Content_Type ("text/html; charset=UTF-8");
      declare
         Output : Servlet.Streams.Print_Stream := Response.Get_Output_Stream;
      begin
      Output.Write
        ("<!doctype html><html lang='ko'><meta charset='utf-8'>"
         & "<title>계정 관리</title><body><main><h1>계정 관리</h1>");
      if Message /= "" then
         Output.Write ("<p role='status'>" & Escape_HTML (Message) & "</p>");
      end if;
      Output.Write
        ("<form method='post'><input type='hidden' name='csrf' value='"
         & Escape_HTML (Token) & "'><input type='hidden' name='action' value='create'>"
         & "<label>이메일 <input type='email' name='email' required></label>"
         & "<label>권한 <select name='role'><option value='user'>일반 사용자</option>"
         & "<option value='admin'>관리자</option></select></label>"
         & "<button type='submit'>계정 생성 및 초대 메일 보내기</button></form>");

      if Context /= null then
         declare
            Query : ADO.Statements.Query_Statement
              := AWA.Services.Contexts.Get_Session (Context).Create_Statement
                ("SELECT e.email, r.role FROM radar_user_role r"
                 & " JOIN awa_email e ON e.user_id = r.user_id"
                 & " ORDER BY e.email");
         begin
            Query.Execute;
            Output.Write ("<h2>등록된 계정</h2><table><thead><tr>"
                          & "<th>이메일</th><th>권한</th><th>변경</th>"
                          & "</tr></thead><tbody>");
            while Query.Has_Elements loop
               declare
                  Email : constant String := Escape_HTML (Query.Get_String (0));
                  Role  : constant String := Query.Get_String (1);
               begin
                  Output.Write ("<tr><td>" & Email & "</td><td>"
                                & (if Role = "admin" then "관리자" else "일반 사용자")
                                & "</td><td><form method='post'>"
                                & "<input type='hidden' name='csrf' value='"
                                & Escape_HTML (Token)
                                & "'><input type='hidden' name='action' value='role'>"
                                & "<input type='hidden' name='email' value='" & Email
                                & "'><select name='role'><option value='user'"
                                & (if Role = "user" then " selected" else "")
                                & ">일반 사용자</option><option value='admin'"
                                & (if Role = "admin" then " selected" else "")
                                & ">관리자</option></select><button>권한 저장</button>"
                                & "</form></td></tr>");
               end;
               Query.Next;
            end loop;
            Output.Write ("</tbody></table>");
         end;
      end if;
      Output.Write ("</main></body></html>");
      end;
      Response.Set_Status (Servlet.Responses.SC_OK);
   end Show_Page;

   overriding
   procedure Do_Get (Server   : in Account_Admin_Servlet;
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
   procedure Do_Post (Server   : in Account_Admin_Servlet;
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
      Action    : constant String := Request.Get_Parameter ("action");
      Email     : constant String := Request.Get_Parameter ("email");
      Role      : constant String := Request.Get_Parameter ("role");
   begin
      if not Is_Admin then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      if Stored'Length = 0 or else Submitted /= Stored then
         Response.Set_Status (Servlet.Responses.SC_FORBIDDEN);
         return;
      end if;
      if Context = null or else Email'Length = 0
        or else (Role /= "user" and then Role /= "admin")
      then
         Show_Page (Request, Response, "입력한 이메일 또는 권한을 확인해 주세요.");
         return;
      end if;

      if Action = "create" then
         declare
         begin
            Create_Invited_Account (Context.all, Email, Role);
            Session.Remove_Attribute (CSRF_ATTRIBUTE);
            Show_Page (Request, Response, "초대 메일을 보냈습니다: " & Email);
         exception
            when AWA.Users.Services.User_Exist =>
               Show_Page (Request, Response, "이미 등록된 이메일입니다.");
            when Error : Account_Creation_Failed =>
               Show_Page
                 (Request, Response,
                  "초대 처리 단계 " & Ada.Exceptions.Exception_Message (Error)
                  & "에서 실패했습니다. 자세한 내용은 서버 로그를 확인해 주세요.");
            when Error : others =>
               Show_Page
                 (Request, Response,
                  "계정을 만들지 못했습니다: "
                  & Ada.Exceptions.Exception_Name (Error));
         end;
      elsif Action = "role" then
         declare
            DB      : ADO.Sessions.Master_Session
              := AWA.Services.Contexts.Get_Master_Session (Context);
            Lookup  : ADO.Statements.Query_Statement
              := DB.Create_Statement
                ("SELECT r.user_id, r.role FROM radar_user_role r"
                 & " JOIN awa_email e ON e.user_id = r.user_id"
                 & " WHERE LOWER(e.email) = LOWER(?)");
            Update  : ADO.Statements.Update_Statement
              := DB.Create_Statement
                ("UPDATE radar_user_role r SET role = ? FROM awa_email e"
                 & " WHERE e.user_id = r.user_id AND LOWER(e.email) = LOWER(?)");
            Changed : Integer;
         begin
            Lookup.Bind_Param (1, Email);
            Lookup.Execute;
            if not Lookup.Has_Elements then
               Show_Page (Request, Response, "해당 이메일 계정을 찾지 못했습니다.");
               return;
            end if;
            if Role = "user"
              and then Lookup.Get_Identifier (0)
                = AWA.Services.Contexts.Get_User_Identifier (Context.all)
            then
               Show_Page (Request, Response, "현재 로그인한 관리자의 권한은 내릴 수 없습니다.");
               return;
            end if;
            if Role = "user" and then Lookup.Get_String (1) = "admin" then
               declare
                  Count_Admins : ADO.Statements.Query_Statement
                    := DB.Create_Statement
                      ("SELECT COUNT(*) FROM radar_user_role WHERE role = 'admin'");
               begin
                  Count_Admins.Execute;
                  if Count_Admins.Get_Integer (0) <= 1 then
                     Show_Page
                       (Request, Response, "마지막 관리자 권한은 내릴 수 없습니다.");
                     return;
                  end if;
               end;
            end if;
            Update.Add_Param (Role);
            Update.Add_Param (Email);
            Update.Execute (Changed);
            if Changed = 0 then
               Show_Page (Request, Response, "해당 이메일 계정을 찾지 못했습니다.");
            else
               Session.Remove_Attribute (CSRF_ATTRIBUTE);
               Show_Page (Request, Response, "권한을 저장했습니다.");
            end if;
         end;
      else
         Show_Page (Request, Response, "지원하지 않는 작업입니다.");
      end if;
   end Do_Post;
end Radar.Accounts.Servlets;
