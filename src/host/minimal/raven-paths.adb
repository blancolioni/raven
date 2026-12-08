--  The body for a host with neither Ada.Directories nor Alire, such as
--  Rose's userland run-time system (#208).  It needs only Stream_IO:
--  a file exists if it opens, a path's directory is what comes before
--  its last '/', and there is no installed library, so the host gives
--  New_VM a Library_Path.

with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;

package body Raven.Paths is

   --------------------------
   -- Containing_Directory --
   --------------------------

   function Containing_Directory (Path : String) return String is
   begin
      for I in reverse Path'Range loop
         if Path (I) = '/' then
            return (if I = Path'First
                    then "/"
                    else Path (Path'First .. I - 1));
         end if;
      end loop;
      return ".";
   end Containing_Directory;

   ------------
   -- Exists --
   ------------

   function Exists (Path : String) return Boolean is
      use Ada.Streams.Stream_IO;
      File : File_Type;
   begin
      Open (File, In_File, Path);
      Close (File);
      return True;
   exception
      when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
         return False;
   end Exists;

   -------------------------
   -- Installed_Libraries --
   -------------------------

   function Installed_Libraries return String
   is ("");

end Raven.Paths;
