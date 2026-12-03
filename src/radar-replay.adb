package body Radar.Replay is
   use type Ada.Calendar.Time;

   function Create
     (From_Time  : Ada.Calendar.Time;
      Until_Time : Ada.Calendar.Time) return Controller is
   begin
      if From_Time > Until_Time then
         raise Invalid_Range with "재생 종료 시각은 시작 시각보다 빠를 수 없습니다.";
      end if;
      return (From_Time       => From_Time,
              Until_Time      => Until_Time,
              Position        => From_Time,
              Last_Tick       => From_Time,
              Playback_Speed  => 1.0,
              Playing         => False);
   end Create;

   procedure Tick (State : in out Controller; At_Time : Ada.Calendar.Time) is
      Elapsed : Duration;
   begin
      if not State.Playing or else At_Time <= State.Last_Tick then
         return;
      end if;
      Elapsed := At_Time - State.Last_Tick;
      if State.Position + Elapsed * Duration (State.Playback_Speed)
        >= State.Until_Time
      then
         State.Position := State.Until_Time;
         State.Playing := False;
      else
         State.Position :=
           State.Position + Elapsed * Duration (State.Playback_Speed);
      end if;
      State.Last_Tick := At_Time;
   end Tick;

   procedure Play (State : in out Controller; At_Time : Ada.Calendar.Time) is
   begin
      if State.Position < State.Until_Time then
         State.Last_Tick := At_Time;
         State.Playing := True;
      end if;
   end Play;

   procedure Pause (State : in out Controller; At_Time : Ada.Calendar.Time) is
   begin
      Tick (State, At_Time);
      State.Playing := False;
   end Pause;

   procedure Seek
     (State : in out Controller;
      To_Time : Ada.Calendar.Time;
      At_Time : Ada.Calendar.Time) is
   begin
      Tick (State, At_Time);
      if To_Time < State.From_Time then
         State.Position := State.From_Time;
      elsif To_Time > State.Until_Time then
         State.Position := State.Until_Time;
         State.Playing := False;
      else
         State.Position := To_Time;
      end if;
      State.Last_Tick := At_Time;
   end Seek;

   procedure Set_Speed
     (State : in out Controller;
      Value : Long_Float;
      At_Time : Ada.Calendar.Time) is
   begin
      if Value not in 0.5 | 1.0 | 2.0 | 4.0 then
         raise Unsupported_Speed with "지원하지 않는 재생 속도입니다.";
      end if;
      Tick (State, At_Time);
      State.Playback_Speed := Value;
      if State.Playing then
         State.Last_Tick := At_Time;
      end if;
   end Set_Speed;

   function Position (State : Controller) return Ada.Calendar.Time is
     (State.Position);

   function Speed (State : Controller) return Long_Float is
     (State.Playback_Speed);

   function Is_Playing (State : Controller) return Boolean is
     (State.Playing);
end Radar.Replay;
