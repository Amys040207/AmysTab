using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Threading.Tasks;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>Looks for a newer version now and then. Installing it takes one click: the new exe replaces the running app, see Setup.</summary>
    internal sealed class Updater
    {
        private static readonly string folder = Path.Combine(Path.GetTempPath(), "AmysTab-update");
        private readonly Settings settings;
        private readonly DispatcherTimer timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(15) };
        private bool isChecking;
        private DateTime checkedAt;
        public static Version Current => typeof(Updater).Assembly.GetName().Version;
        public Release? Available { get; private set; }
        /// <summary>What is going on, for the settings window. Empty when there is nothing to say.</summary>
        public string Status { get; private set; } = "";
        public bool IsInstalling { get; private set; }
        public event System.Action? Changed;
        public event Action<Release>? Found;

        public Updater(Settings settings)
        {
            this.settings = settings;
            try { if (Directory.Exists(folder)) Directory.Delete(folder, true); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
            timer.Tick += async (s, e) => { timer.Interval = TimeSpan.FromHours(4); if (settings.ChecksUpdates) await Check(false); };
            timer.Start();
        }

        /// <summary>The settings were opened: what they say about updates should be true now.</summary>
        public async Task Refresh() { if (settings.ChecksUpdates && DateTime.UtcNow - checkedAt > TimeSpan.FromMinutes(10)) await Check(false); }

        public async Task Check(bool byHand)
        {
            if (isChecking || IsInstalling) return;
            isChecking = true;
            checkedAt = DateTime.UtcNow;
            if (byHand) Say("Đang kiểm tra…");
            try
            {
                using (var client = Client())
                {
                    var release = Release.Parse(await client.DownloadStringTaskAsync($"https://api.github.com/repos/{Release.Repository}/releases/latest"));
                    var isNews = release != null && release.IsNewerThan(Current) && release.Version != Available?.Version;
                    Available = release != null && release.IsNewerThan(Current) ? release : null;
                    Say(byHand && Available == null ? "Bạn đang dùng bản mới nhất." : "");
                    if (isNews && !byHand) Found?.Invoke(release!);
                }
            }
            // everyone behind the same address shares GitHub's hourly limit
            catch (WebException e) { Say(!byHand ? "" : e.Response is HttpWebResponse ? "GitHub đang bận, thử lại sau ít phút nhé." : "Không vào được mạng, thử lại sau nhé."); }
            finally { isChecking = false; }
        }

        public async Task Install()
        {
            if (IsInstalling || !(Available is Release release)) return;
            IsInstalling = true;
            Say("Đang tải…");
            try
            {
                Directory.CreateDirectory(folder);
                var file = Path.Combine(folder, Release.FileName);
                using (var client = Client())
                {
                    client.DownloadProgressChanged += (s, e) => { if (IsInstalling) Say($"Đang tải… {e.ProgressPercentage}%"); };
                    await client.DownloadFileTaskAsync(release.Url, file);
                }
                if (!string.Equals(Hash(file), release.Sha256, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("The download doesn't match its checksum.");
                Say("Đang cài, app sẽ mở lại ngay…");
                // it asks this app to quit, takes its place and starts again
                Process.Start(new ProcessStartInfo(file, Setup.Updated) { UseShellExecute = false });
            }
            catch (Exception e) when (e is WebException || e is IOException || e is InvalidDataException || e is UnauthorizedAccessException || e is Win32Exception)
            {
                Program.Log(e);
                IsInstalling = false;
                Say("Cập nhật chưa được, thử lại hoặc tải ở trang tải về nhé.");
            }
        }

        private void Say(string status) { Status = status; Changed?.Invoke(); }

        private static WebClient Client()
        {
            var client = new WebClient { Encoding = System.Text.Encoding.UTF8 };
            client.Headers[HttpRequestHeader.UserAgent] = "AmysTab";
            return client;
        }

        private static string Hash(string file)
        {
            using (var sha = SHA256.Create())
            using (var stream = File.OpenRead(file)) return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "");
        }
    }
}
