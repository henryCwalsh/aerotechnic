# Runs Godot with a real, rendering window on a separate hidden desktop, so it
# never takes the focus from a game or anything else that is open.
#   powershell -File tests/run_hidden.ps1 -Seconds 50 -Arguments "-s C:/x/pictures.gd -- C:/x"
param([string]$Arguments, [int]$Seconds = 50, [string]$Project = (Split-Path $PSScriptRoot),
	[string]$Godot = "$HOME\Godot\Godot_v4.8-stable_win64_console.exe")
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class Hidden {
	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Startup {
		public int cb; public string reserved, desktop, title; public int x, y, w, h, cw, ch, fill, flags;
		public short show, reserved2; public IntPtr reserved3, input, output, error; }
	[StructLayout(LayoutKind.Sequential)] struct Info { public IntPtr process, thread; public int pid, tid; }
	[DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
	[DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcessW(string app, System.Text.StringBuilder line, IntPtr a, IntPtr b, bool inherit, int flags, IntPtr env, string dir, ref Startup s, out Info i);
	[DllImport("kernel32")] static extern IntPtr GetStdHandle(int which);
	[DllImport("kernel32")] static extern bool SetHandleInformation(IntPtr h, int mask, int flags);
	[DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
	[DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr h, out int code);
	public static int Run(string line, int seconds) {
		if (CreateDesktopW("GodotTests", IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero) == IntPtr.Zero) throw new Exception("no hidden desktop");
		var s = new Startup(); s.cb = Marshal.SizeOf(s); s.desktop = "GodotTests"; s.flags = 0x100;
		s.output = GetStdHandle(-11); s.error = GetStdHandle(-12);
		SetHandleInformation(s.output, 1, 1); SetHandleInformation(s.error, 1, 1);
		Info i;
		if (!CreateProcessW(null, new System.Text.StringBuilder(line), IntPtr.Zero, IntPtr.Zero, true, 0x08000000, IntPtr.Zero, null, ref s, out i)) throw new Exception("could not start " + line);
		if (WaitForSingleObject(i.process, (uint)seconds * 1000) != 0) {
			var kill = new System.Diagnostics.ProcessStartInfo("taskkill", "/T /F /PID " + i.pid); kill.UseShellExecute = false; kill.CreateNoWindow = true;
			System.Diagnostics.Process.Start(kill).WaitForExit(); return 124; }
		int code; GetExitCodeProcess(i.process, out code); return code; }
}
'@
exit [Hidden]::Run("`"$Godot`" --path `"$Project`" --audio-driver Dummy $Arguments", $Seconds)
