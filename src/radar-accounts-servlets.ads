with Servlet.Core;
with Servlet.Requests;
with Servlet.Responses;

package Radar.Accounts.Servlets is
   type Account_Admin_Servlet is new Servlet.Core.Servlet with null record;

   overriding
   procedure Do_Get (Server   : in Account_Admin_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class);

   overriding
   procedure Do_Post (Server   : in Account_Admin_Servlet;
                      Request  : in out Servlet.Requests.Request'Class;
                      Response : in out Servlet.Responses.Response'Class);
end Radar.Accounts.Servlets;
