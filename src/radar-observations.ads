with Ada.Calendar;
with Ada.Strings.Unbounded;

package Radar.Observations is
   type Optional_Real is record
      Has_Value : Boolean := False;
      Value     : Long_Float := 0.0;
   end record;

   type Optional_Integer is record
      Has_Value : Boolean := False;
      Value     : Integer := 0;
   end record;

   type Optional_Time is record
      Has_Value : Boolean := False;
      Value     : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
   end record;

   type Observation is record
      Icao24          : Ada.Strings.Unbounded.Unbounded_String;
      Callsign        : Ada.Strings.Unbounded.Unbounded_String;
      Origin_Country  : Ada.Strings.Unbounded.Unbounded_String;
      Observed_At     : Optional_Time;
      Last_Contact_At : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
      Longitude       : Optional_Real;
      Latitude        : Optional_Real;
      Baro_Altitude   : Optional_Real;
      On_Ground       : Boolean := False;
      Velocity        : Optional_Real;
      True_Track      : Optional_Real;
      Vertical_Rate   : Optional_Real;
      Geo_Altitude    : Optional_Real;
      Squawk          : Ada.Strings.Unbounded.Unbounded_String;
      Spi             : Boolean := False;
      Position_Source : Optional_Integer;
      Category        : Optional_Integer;
      Collected_At    : Ada.Calendar.Time := Ada.Calendar.Time_Of (1970, 1, 1);
   end record;

   function Is_Valid_Observation (Item : Observation) return Boolean;
end Radar.Observations;
