--  The body for a host with Ada.Directories, built with Alire: the
--  library is found with the resources crate, beside the executable or
--  under RAVEN_ALIRE_PREFIX.

with Ada.Directories;

with Raven_Config;
with Resources;

package body Raven.Paths is

   package Raven_Resources is
     new Resources (Raven_Config.Crate_Name);

   --------------------------
   -- Containing_Directory --
   --------------------------

   function Containing_Directory (Path : String) return String
   is (Ada.Directories.Containing_Directory (Path));

   ------------
   -- Exists --
   ------------

   function Exists (Path : String) return Boolean
   is (Ada.Directories.Exists (Path));

   -------------------------
   -- Installed_Libraries --
   -------------------------

   function Installed_Libraries return String
   is (Raven_Resources.Resource_Path & "/libraries");

end Raven.Paths;
