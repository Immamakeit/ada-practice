with Ada.Calendar;

package Radar.Replay is
   Invalid_Range : exception;
   Unsupported_Speed : exception;

   type Controller is limited private;

   function Create
     (From_Time  : Ada.Calendar.Time;
      Until_Time : Ada.Calendar.Time) return Controller;

   procedure Play (State : in out Controller; At_Time : Ada.Calendar.Time);
   procedure Pause (State : in out Controller; At_Time : Ada.Calendar.Time);
   procedure Seek
     (State : in out Controller;
      To_Time : Ada.Calendar.Time;
      At_Time : Ada.Calendar.Time);
   procedure Set_Speed
     (State : in out Controller;
      Value : Long_Float;
      At_Time : Ada.Calendar.Time);
   procedure Tick (State : in out Controller; At_Time : Ada.Calendar.Time);

   function Position (State : Controller) return Ada.Calendar.Time;
   function Speed (State : Controller) return Long_Float;
   function Is_Playing (State : Controller) return Boolean;

private
   type Controller is limited record
      From_Time  : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Until_Time : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Position   : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Last_Tick  : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Playback_Speed : Long_Float := 1.0;
      Playing    : Boolean := False;
   end record;
end Radar.Replay;
