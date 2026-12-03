with ASF.Servlets.Ajax;
with ASF.Servlets.Faces;
with AWA.Applications;
with AWA.Services.Filters;
with AWA.Users.Modules;
with AWA.Mail.Modules;
with AWA.Users.Servlets;
with Servlet.Core.Files;
with Servlet.Filters.Cache_Control;
with Servlet.Filters.Dump;
with Servlet.Security.Servlets;
with Radar.Accounts.Servlets;
with Radar.Settings.Servlets;
with Radar.Collection.Servlets;
with Radar.Map.Servlets;
with Radar.Replay.Servlets;
with Radar.Retention.Servlets;

package Radar.Web.Applications is
   type Application is new AWA.Applications.Application with private;
   type Application_Access is access all Application'Class;

   overriding
   procedure Initialize_Servlets (App : in out Application);

   overriding
   procedure Initialize_Filters (App : in out Application);

   overriding
   procedure Initialize_Modules (App : in out Application);

private
   type Application is new AWA.Applications.Application with record
      Self           : Application_Access;
      Faces          : aliased ASF.Servlets.Faces.Faces_Servlet;
      Ajax           : aliased ASF.Servlets.Ajax.Ajax_Servlet;
      Files          : aliased Servlet.Core.Files.File_Servlet;
      Auth           : aliased Servlet.Security.Servlets.Request_Auth_Servlet;
      Verify_Auth    : aliased AWA.Users.Servlets.Verify_Auth_Servlet;
      Dump           : aliased Servlet.Filters.Dump.Dump_Filter;
      Service_Filter : aliased AWA.Services.Filters.Service_Filter;
      No_Cache       : aliased Servlet.Filters.Cache_Control.Cache_Control_Filter;
      User_Module    : aliased AWA.Users.Modules.User_Module;
      Mail_Module    : aliased AWA.Mail.Modules.Mail_Module;
      Account_Admin  : aliased Radar.Accounts.Servlets.Account_Admin_Servlet;
      Preferences    : aliased Radar.Settings.Servlets.Preferences_Servlet;
      Collection_Settings : aliased Radar.Collection.Servlets.Collection_Settings_Servlet;
      Observations        : aliased Radar.Map.Servlets.Observations_Servlet;
      Replay_Data         : aliased Radar.Replay.Servlets.Replay_Data_Servlet;
      Retention_Settings  : aliased Radar.Retention.Servlets.Retention_Settings_Servlet;
   end record;
end Radar.Web.Applications;
