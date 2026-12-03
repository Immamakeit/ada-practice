with Ada.Calendar;
with Ada.Containers.Vectors;
with ADO.Sessions;
with Radar.Observations;

package Radar.Observations.Store is
   Invalid_Observation : exception;
   Invalid_Region : exception;

   --  Store one validated provider observation. The caller owns the transaction.
   procedure Save (DB   : in out ADO.Sessions.Master_Session;
                   Item : in Radar.Observations.Observation);

   package Observation_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Radar.Observations.Observation);

   function Search (DB         : in out ADO.Sessions.Master_Session;
                    Icao24     : String;
                    From_Time  : Ada.Calendar.Time;
                    Until_Time : Ada.Calendar.Time)
                    return Observation_Vectors.Vector;

   function Latest_In_Area
     (DB         : in out ADO.Sessions.Master_Session;
      Min_Latitude : Long_Float;
      Max_Latitude : Long_Float;
      Min_Longitude : Long_Float;
      Max_Longitude : Long_Float)
      return Observation_Vectors.Vector;
end Radar.Observations.Store;
