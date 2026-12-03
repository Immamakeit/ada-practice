with AWA.Applications;
with AWA.Mail.Modules;
with AWA.Users.Modules;

package body Radar.Web.Applications is
   overriding
   procedure Initialize_Servlets (App : in out Application) is
   begin
      App.Self := App'Unchecked_Access;
      AWA.Applications.Application (App).Initialize_Servlets;
      App.Add_Servlet (Name => "faces", Server => App.Self.Faces'Access);
      App.Add_Servlet (Name => "ajax", Server => App.Self.Ajax'Access);
      App.Add_Servlet (Name => "files", Server => App.Self.Files'Access);
      App.Add_Servlet (Name => "auth", Server => App.Self.Auth'Access);
      App.Add_Servlet
        (Name => "verify-auth", Server => App.Self.Verify_Auth'Access);
      App.Add_Servlet
        (Name => "accounts", Server => App.Self.Account_Admin'Access);
      App.Add_Servlet
        (Name => "preferences", Server => App.Self.Preferences'Access);
      App.Add_Servlet
        (Name => "collection-settings",
         Server => App.Self.Collection_Settings'Access);
      App.Add_Servlet
        (Name => "observations",
         Server => App.Self.Observations'Access);
      App.Add_Servlet
        (Name => "replay",
         Server => App.Self.Replay_Data'Access);
      App.Add_Servlet
        (Name => "retention-settings",
         Server => App.Self.Retention_Settings'Access);
   end Initialize_Servlets;

   overriding
   procedure Initialize_Filters (App : in out Application) is
   begin
      AWA.Applications.Application (App).Initialize_Filters;
      App.Add_Filter (Name => "dump", Filter => App.Self.Dump'Access);
      App.Add_Filter
        (Name => "service", Filter => App.Self.Service_Filter'Access);
      App.Add_Filter (Name => "no-cache", Filter => App.Self.No_Cache'Access);
      App.Set_Global ("contextPath", "/radar");
   end Initialize_Filters;

   overriding
   procedure Initialize_Modules (App : in out Application) is
   begin
      AWA.Applications.Application (App).Initialize_Modules;
      AWA.Applications.Register
        (App    => App.Self.all'Access,
         Name   => AWA.Users.Modules.NAME,
         URI    => "user",
         Module => App.User_Module'Access);
      AWA.Applications.Register
        (App    => App.Self.all'Access,
         Name   => AWA.Mail.Modules.NAME,
         URI    => "mail",
         Module => App.Mail_Module'Access);
   end Initialize_Modules;
end Radar.Web.Applications;
