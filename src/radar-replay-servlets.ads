with Servlet.Core;
with Servlet.Requests;
with Servlet.Responses;

package Radar.Replay.Servlets is
   type Replay_Data_Servlet is new Servlet.Core.Servlet with null record;

   overriding
   procedure Do_Get (Server   : in Replay_Data_Servlet;
                     Request  : in out Servlet.Requests.Request'Class;
                     Response : in out Servlet.Responses.Response'Class);
end Radar.Replay.Servlets;
