with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with ADO.Postgresql;
with ADO.Sessions;
with ADO.Sessions.Factory;
with AWA.Commands.Drivers;
with AWA.Commands.List;
with AWA.Commands.Migrate;
with AWA.Commands.Start;
with AWA.Commands.Stop;
with AWA.Commands.User;
with Radar.Simulator;
with Radar.Retention.Store;
with Radar.Tracks;
with Radar.Web.Applications;
with Servlet.Server.Web;
with Util.Commands;

procedure Ada_Practice is
   package Server_Commands is
     new AWA.Commands.Drivers
       (Driver_Name    => "ada-practice",
        Container_Type => Servlet.Server.Web.AWS_Container);

   package List_Command is new AWA.Commands.List (Server_Commands);
   package Start_Command is new AWA.Commands.Start (Server_Commands);
   package Stop_Command is new AWA.Commands.Stop (Server_Commands);
   package User_Command is new AWA.Commands.User (Server_Commands);
   package Migrate_Command is new AWA.Commands.Migrate (Server_Commands);
   pragma Unreferenced
     (List_Command, Start_Command, Stop_Command, User_Command, Migrate_Command);

   task Retention_Worker is
      entry Start;
      entry Stop;
   end Retention_Worker;

   task body Retention_Worker is
      use Ada.Real_Time;
      Next_Run : Time;
      Started : Boolean := False;
   begin
      select
         accept Start;
         Started := True;
      or
         accept Stop;
      end select;

      if Started then
         Next_Run := Clock + Seconds (60);
         loop
            select
               accept Stop;
               exit;
            or
               delay until Next_Run;
            end select;

            begin
               declare
                  Factory : ADO.Sessions.Factory.Session_Factory;
                  DB : ADO.Sessions.Master_Session;
               begin
                  Factory.Create
                    (Ada.Environment_Variables.Value ("DATABASE_URL"));
                  DB := Factory.Get_Master_Session;
                  declare
                     Limits : constant Radar.Retention.Store.Policy
                       := Radar.Retention.Store.Read_Policy (DB);
                  begin
                     if Limits.Max_Age_Days > 0
                       and then Limits.Max_Storage_Bytes > 0
                     then
                        declare
                           Result : constant Radar.Retention.Store.Cleanup_Result
                             := Radar.Retention.Store.Cleanup (DB, Limits);
                        begin
                           Radar.Retention.Store.Record_Run (DB, Limits, Result);
                           Ada.Text_IO.Put_Line
                             ("항적 보관 정리 완료: 삭제"
                              & Natural'Image (Result.Deleted_Rows)
                              & "건, 사용량"
                              & Long_Long_Integer'Image (Result.Used_After)
                              & "/"
                              & Long_Long_Integer'Image
                                (Limits.Max_Storage_Bytes)
                              & " 바이트");
                        end;
                     end if;
                  end;
               end;
            exception
               when Error : others =>
                  Ada.Text_IO.Put_Line
                    (Ada.Text_IO.Standard_Error,
                     "항적 보관 정리 실패: "
                     & Ada.Exceptions.Exception_Name (Error));
            end;
            Next_Run := Next_Run + Seconds (60);
         end loop;
      end if;
   end Retention_Worker;

   function Has_Start_Command return Boolean is
   begin
      for Index in 1 .. Ada.Command_Line.Argument_Count loop
         if Ada.Command_Line.Argument (Index) = "start" then
            return True;
         end if;
      end loop;
      return False;
   end Has_Start_Command;

   procedure Demo is
      use Ada.Real_Time;
      use Ada.Text_IO;
      use type Radar.Tracks.Read_Result;

      Tracks : Radar.Tracks.Store;
      Update_Interval : constant Time_Span := Milliseconds (500);
      Scan_Count : constant Positive := 8;

      task Collect_Observations;

      task body Collect_Observations is
         Next_Update : Time := Clock;
      begin
         for Step in 1 .. Scan_Count loop
            delay until Next_Update;
            Tracks.Publish (Radar.Simulator.Observe (Step));
            --  주기를 실제 실행 시각이 아니라 예약 시각을 기준으로 유지한다.
            Next_Update := Next_Update + Update_Interval;
         end loop;
         Tracks.Close;
      exception
         when Error : others =>
            Tracks.Close (Failed => True);
            Put_Line (Standard_Error, Ada.Exceptions.Exception_Information (Error));
      end Collect_Observations;

      procedure Display (Value : Radar.Tracks.Snapshot) is
      begin
         Put_Line ("관측" & Natural'Image (Value.Sequence));
         for Id in Value.Items'Range loop
            declare
               Item : Radar.Track renames Value.Items (Id);
            begin
               Put_Line
                 ("  항적" & Radar.Track_Id'Image (Id)
                  & "  방위각" & Radar.Degrees'Image (Item.Bearing) & "°"
                  & "  거리" & Radar.Meters'Image (Item.Distance) & " m");
            end;
         end loop;
      end Display;

      Value  : Radar.Tracks.Snapshot;
      Result : Radar.Tracks.Read_Result;
   begin
      loop
         Tracks.Wait_For_Update (Value, Result);
         exit when Result /= Radar.Tracks.Updated;
         Display (Value);
      end loop;

      if Result = Radar.Tracks.Source_Failed then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Demo;

   App       : constant Radar.Web.Applications.Application_Access :=
     new Radar.Web.Applications.Application;
   Context   : AWA.Commands.Context_Type;
   Arguments : Util.Commands.Dynamic_Argument_List;
begin
   if Ada.Command_Line.Argument_Count > 0
     and then Ada.Command_Line.Argument (1) = "demo"
   then
      Demo;
      Retention_Worker.Stop;
      return;
   end if;

   ADO.Postgresql.Initialize;
   Server_Commands.WS.Register_Application ("/radar", App.all'Access);
   if Has_Start_Command then
      Retention_Worker.Start;
   end if;
   begin
      Server_Commands.Run (Context, Arguments);
   exception
      when others =>
         raise;
   end;
   Retention_Worker.Stop;
exception
   when Error : others =>
      Retention_Worker.Stop;
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         Ada.Exceptions.Exception_Information (Error));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Ada_Practice;
