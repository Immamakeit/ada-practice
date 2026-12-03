package body Radar.Simulator is
   function Observe (Step : Positive) return Scan is
      Phase : constant Natural := Step mod 360;
   begin
      return
        (1 => (Bearing  => Degrees ((30 + Phase * 4) mod 360),
               Distance => Meters (12_000 + Phase * 20)),
         2 => (Bearing  => Degrees ((210 - Phase * 3) mod 360),
               Distance => Meters (26_000 - Phase * 15)));
   end Observe;
end Radar.Simulator;
