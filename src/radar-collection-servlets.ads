with Servlet.Core;
with Servlet.Requests;
with Servlet.Responses;

package Radar.Collection.Servlets is
   type Collection_Settings_Servlet is new Servlet.Core.Servlet with null record;

   overriding
   procedure Do_Get (Server   : in Collection_Settings_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class);

   overriding
   procedure Do_Post (Server   : in Collection_Settings_Servlet;
                      Request  : in out Servlet.Requests.Request'Class;
                      Response : in out Servlet.Responses.Response'Class);
end Radar.Collection.Servlets;
