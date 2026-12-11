using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;

class PortableLauncher
{
    [STAThread]
    static int Main(string[] args)
    {
        var version = Assembly.GetExecutingAssembly().GetName().Version.ToString();
        var targetDir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "CountMarble",
            "Portable",
            version
        );
        var marker = Path.Combine(targetDir, ".ready");
        var exePath = Path.Combine(targetDir, "count_marble.exe");

        if (!File.Exists(marker) || !File.Exists(exePath))
        {
            if (Directory.Exists(targetDir))
                Directory.Delete(targetDir, true);
            Directory.CreateDirectory(targetDir);

            var zipPath = Path.Combine(Path.GetTempPath(), "CountMarble_" + Guid.NewGuid().ToString("N") + ".zip");
            try
            {
                using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("app.zip"))
                using (var fs = File.Create(zipPath))
                {
                    stream.CopyTo(fs);
                }
                ZipFile.ExtractToDirectory(zipPath, targetDir);
                File.WriteAllText(marker, version);
            }
            finally
            {
                if (File.Exists(zipPath)) File.Delete(zipPath);
            }
        }

        var psi = new ProcessStartInfo(exePath)
        {
            WorkingDirectory = targetDir,
            UseShellExecute = false
        };
        Process.Start(psi);
        return 0;
    }
}
