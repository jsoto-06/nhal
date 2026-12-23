// El instalador de Nhal, hecho con lo que ya trae Windows (.NET). El juego va pegado detrás de este programa, como un .zip.
// Se instala solo para quien lo abre, sin permisos de administrador. Este mismo programa, sin el juego, es el desinstalador:
// quita lo que puso y nada más; las partidas (en AppData) se quedan. Se construye con reparto/crear_instalador.py
//   Nhal_instalador.exe [/silencio] [/carpeta=C:\sitio] [/sinescritorio]      desinstalar.exe [/silencio]
using System;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Nhal")]
[assembly: AssemblyProduct("Nhal")]
[assembly: AssemblyVersion("2026.12.23.0")]

static class Instalador
{
    const string CLAVE = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Nhal";
    const string DESINSTALADOR = "desinstalar.exe";
    static readonly string[] PIEZAS = { "Nhal.exe", "LEEME.txt", "CREDITOS.txt" };
    static readonly bool es = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "es";
    static readonly string yo = Application.ExecutablePath;

    static string T(string esp, string ing) { return es ? esp : ing; }
    static string Escritorio { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Nhal.lnk"); } }
    static string Inicio { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Nhal.lnk"); } }

    [STAThread]
    static int Main(string[] args)
    {
        Application.EnableVisualStyles();
        bool silencio = args.Contains("/silencio");
        bool quitar = Path.GetFileName(yo).Equals(DESINSTALADOR, StringComparison.OrdinalIgnoreCase);
        try
        {
            if (quitar) return Desinstalar(silencio);
            string carpeta = args.Where(a => a.StartsWith("/carpeta=")).Select(a => a.Substring(9)).FirstOrDefault()
                ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "Nhal");
            if (silencio) { Instalar(carpeta, !args.Contains("/sinescritorio"), delegate { }); return 0; }
            Application.Run(new Ventana(carpeta));
            return 0;
        }
        catch (Exception e)
        {
            if (silencio) Console.Error.WriteLine(e.Message);
            else MessageBox.Show(Explicar(e), "Nhal", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    public static string Explicar(Exception e)
    {
        if (e is InvalidDataException)
            return T("El instalador está incompleto. Vuelve a descargarlo.", "The installer is incomplete. Please download it again.");
        return e.Message;
    }

    public static void Instalar(string carpeta, bool escritorio, Action<int> avance)
    {
        carpeta = Path.GetFullPath(carpeta);
        Directory.CreateDirectory(carpeta);
        using (var f = new FileStream(yo, FileMode.Open, FileAccess.Read, FileShare.Read))
        using (var zip = new ZipArchive(f, ZipArchiveMode.Read))
        {
            foreach (string n in PIEZAS.Concat(new[] { DESINSTALADOR }))
                if (zip.GetEntry(n) == null) throw new InvalidDataException();
            long total = zip.Entries.Sum(x => x.Length), hecho = 0;
            if (new DriveInfo(Path.GetPathRoot(carpeta)).AvailableFreeSpace < total + 50000000)
                throw new IOException(T("No hay sitio en el disco: hacen falta ", "Not enough disk space: you need ") + (total / 1000000 + 50) + " MB.");
            // Primero se copia todo aparte y al final se cambia: si algo falla, la versión anterior sigue entera.
            try
            {
                foreach (var x in zip.Entries)
                {
                    using (var de = x.Open())
                    using (var a = new FileStream(Path.Combine(carpeta, Path.GetFileName(x.Name) + ".nuevo"), FileMode.Create))
                    {
                        var trozo = new byte[1 << 20];
                        int n;
                        while ((n = de.Read(trozo, 0, trozo.Length)) > 0)
                        {
                            a.Write(trozo, 0, n);
                            hecho += n;
                            avance((int)(hecho * 100 / total));
                        }
                        if (a.Length != x.Length) throw new InvalidDataException();
                    }
                }
                Libre(Path.Combine(carpeta, PIEZAS[0]));
                foreach (var x in zip.Entries)
                {
                    string sitio = Path.Combine(carpeta, Path.GetFileName(x.Name));
                    File.Delete(sitio);
                    File.Move(sitio + ".nuevo", sitio);
                }
            }
            finally
            {
                foreach (var x in zip.Entries) File.Delete(Path.Combine(carpeta, Path.GetFileName(x.Name) + ".nuevo"));
            }
            using (var k = Registry.CurrentUser.CreateSubKey(CLAVE))
            {
                k.SetValue("DisplayName", "Nhal");
                k.SetValue("DisplayVersion", Assembly.GetExecutingAssembly().GetName().Version.ToString(3));
                k.SetValue("DisplayIcon", Path.Combine(carpeta, PIEZAS[0]));
                k.SetValue("InstallLocation", carpeta);
                k.SetValue("UninstallString", "\"" + Path.Combine(carpeta, DESINSTALADOR) + "\"");
                k.SetValue("EstimatedSize", (int)(total / 1024));
                k.SetValue("NoModify", 1);
                k.SetValue("NoRepair", 1);
            }
        }
        Acceso(Inicio, carpeta);
        if (escritorio) Acceso(Escritorio, carpeta);
    }

    static void Libre(string juego)
    {
        if (!File.Exists(juego)) return;
        try { using (new FileStream(juego, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { } }
        catch (IOException) { throw new IOException(T("Nhal está abierto. Ciérralo y prueba otra vez.", "Nhal is running. Close it and try again.")); }
    }

    static dynamic Enlace(string lnk) { return ((dynamic)Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"))).CreateShortcut(lnk); }

    static void Acceso(string lnk, string carpeta)
    {
        dynamic a = Enlace(lnk);
        a.TargetPath = Path.Combine(carpeta, PIEZAS[0]);
        a.WorkingDirectory = carpeta;
        a.Save();
    }

    static int Desinstalar(bool silencio)
    {
        string carpeta = Path.GetDirectoryName(yo);
        string juego = Path.Combine(carpeta, PIEZAS[0]);
        if (!silencio && MessageBox.Show(T("¿Quitar Nhal de este ordenador?\nTus partidas guardadas se quedan.", "Remove Nhal from this computer?\nYour saved games will be kept."),
            "Nhal", MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return 2;
        Libre(juego);
        foreach (string lnk in new[] { Escritorio, Inicio })  // solo los que llevan a este juego
            if (File.Exists(lnk) && string.Equals((string)Enlace(lnk).TargetPath, juego, StringComparison.OrdinalIgnoreCase)) File.Delete(lnk);
        foreach (string n in PIEZAS) File.Delete(Path.Combine(carpeta, n));
        Registry.CurrentUser.DeleteSubKeyTree(CLAVE, false);
        if (!silencio) MessageBox.Show(T("Nhal se ha quitado.", "Nhal has been removed."), "Nhal");
        // Un programa no puede borrarse mientras funciona. "rd" sin /s solo quita la carpeta si ha quedado vacía.
        Process.Start(new ProcessStartInfo("cmd.exe", "/c ping -n 3 127.0.0.1 >nul & del \"" + yo + "\" & rd \"" + carpeta + "\"")
            { CreateNoWindow = true, UseShellExecute = false, WorkingDirectory = Path.GetTempPath() });
        return 0;
    }

    class Ventana : Form
    {
        readonly TextBox carpeta = new TextBox { Left = 24, Top = 92, Width = 372 };
        readonly Button elegir = new Button { Left = 404, Top = 90, Width = 92, Height = 27, Text = T("Cambiar...", "Browse...") };
        readonly CheckBox icono = new CheckBox { Left = 24, Top = 130, Width = 460, Checked = true, Text = T("Poner un icono en el escritorio", "Add a desktop icon") };
        readonly ProgressBar barra = new ProgressBar { Left = 24, Top = 168, Width = 472, Visible = false };
        readonly Button seguir = new Button { Left = 376, Top = 208, Width = 120, Height = 32, Text = T("Instalar", "Install") };
        readonly Label texto = new Label { Left = 24, Top = 62, Width = 472, Height = 24, Text = T("Se instalará en esta carpeta:", "It will be installed in this folder:") };
        bool copiando, hecho;

        public Ventana(string donde)
        {
            Text = T("Instalar Nhal", "Install Nhal");
            Icon = Icon.ExtractAssociatedIcon(yo);
            Font = new Font("Segoe UI", 9.75f);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(520, 258);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            carpeta.Text = donde;
            AcceptButton = seguir;
            Controls.AddRange(new Control[] { new PictureBox { Left = 24, Top = 10, Width = 44, Height = 44, SizeMode = PictureBoxSizeMode.Zoom, Image = new Icon(Icon, 48, 48).ToBitmap() },
                new Label { Left = 76, Top = 12, Width = 340, Height = 44, Text = "Nhal", Font = new Font("Palatino Linotype", 24f) },
                texto, carpeta, elegir, icono, barra, seguir });
            ActiveControl = seguir;
            elegir.Click += delegate
            {
                using (var d = new FolderBrowserDialog())
                    if (d.ShowDialog() == DialogResult.OK) carpeta.Text = Path.Combine(d.SelectedPath, "Nhal");
            };
            seguir.Click += delegate { if (hecho) { Process.Start(new ProcessStartInfo(Path.Combine(carpeta.Text, PIEZAS[0])) { WorkingDirectory = carpeta.Text }); Close(); } else Empezar(); };
            FormClosing += delegate(object o, FormClosingEventArgs e) { e.Cancel = copiando; };
        }

        void Empezar()
        {
            copiando = true;
            carpeta.Enabled = elegir.Enabled = icono.Enabled = seguir.Enabled = false;
            barra.Visible = true;
            texto.Text = T("Instalando...", "Installing...");
            string donde = carpeta.Text;
            bool conIcono = icono.Checked;
            var hilo = new Thread(delegate()
            {
                Exception fallo = null;
                try { Instalar(donde, conIcono, n => BeginInvoke((Action)(() => barra.Value = Math.Min(n, 100)))); }
                catch (Exception e) { fallo = e; }
                BeginInvoke((Action)(() => Acabar(fallo)));
            });
            hilo.SetApartmentState(ApartmentState.STA);  // lo piden los accesos directos
            hilo.Start();
        }

        void Acabar(Exception fallo)
        {
            copiando = false;
            seguir.Enabled = true;
            hecho = fallo == null;
            barra.Visible = hecho;
            texto.Text = hecho ? T("Nhal está instalado.", "Nhal is installed.") : T("Se instalará en esta carpeta:", "It will be installed in this folder:");
            if (hecho) { seguir.Text = T("Jugar", "Play"); return; }
            carpeta.Enabled = elegir.Enabled = icono.Enabled = true;
            MessageBox.Show(Explicar(fallo), "Nhal", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
