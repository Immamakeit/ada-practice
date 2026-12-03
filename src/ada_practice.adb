with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Radar.Simulator;
with Radar.Tracks;

procedure Ada_Practice is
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
         --  처리 시간이 주기마다 누적되지 않도록 예정 시각을 기준으로 더한다.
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
end Ada_Practice;
