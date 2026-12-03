with Servlet.Core;
with Servlet.Requests;
with Servlet.Responses;

package Radar.Map.Servlets is
   type Observations_Servlet is new Servlet.Core.Servlet with null record;

   overriding
   procedure Do_Get (Server   : in Observations_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class);
end Radar.Map.Servlets;
