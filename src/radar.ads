package Radar is
   type Track_Id is range 1 .. 2;
   type Degrees is range 0 .. 359;
   type Meters is range 0 .. 100_000;

   type Track is record
      Bearing  : Degrees := 0;
      Distance : Meters := 0;
   end record;

   type Scan is array (Track_Id) of Track;
end Radar;
