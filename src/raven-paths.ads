--  What raven asks of the file system, in one place (#208).
--
--  A host that runs raven where there is no Ada.Directories, or no
--  Alire, builds the minimal body instead of the one that uses them:
--  raven.gpr chooses with RAVEN_HOST, "alire" (the default) or
--  "minimal", and a build that lists its own sources takes the body
--  from src/host/alire or src/host/minimal.

private package Raven.Paths is

   --  Whether there is a file at Path, which Find_File asks of each
   --  directory on the library path in turn.

   function Exists (Path : String) return Boolean;

   --  The directory a file is in, which a library's include forms are
   --  read relative to.

   function Containing_Directory (Path : String) return String;

   --  Where the scheme library raven is installed with is, or "" if
   --  this build has no installation to find, and the host must say
   --  where the library is with New_VM's Library_Path.

   function Installed_Libraries return String;

end Raven.Paths;
