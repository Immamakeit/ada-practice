with ADO.Sessions;
with Radar.Observations;

package Radar.Observations.Store is
   Invalid_Observation : exception;

   --  Store one validated provider observation. The caller owns the transaction.
   procedure Save (DB   : in out ADO.Sessions.Master_Session;
                   Item : in Radar.Observations.Observation);
end Radar.Observations.Store;
