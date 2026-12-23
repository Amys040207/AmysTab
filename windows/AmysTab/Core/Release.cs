using System;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace AmysTab.Core
{
    /// <summary>The newest version on GitHub, as its API describes it.</summary>
    public sealed class Release
    {
        public const string Repository = "Amys040207/AmysTab", FileName = "AmysTab-Windows.exe";
        public readonly Version Version;
        public readonly string Url, Sha256;
        private Release(Version version, string url, string sha256) { Version = version; Url = url; Sha256 = sha256; }

        [DataContract] private sealed class Answer { [DataMember(Name = "tag_name")] public string? Tag = null; [DataMember(Name = "assets")] public Asset[]? Assets = null; }
        [DataContract] private sealed class Asset { [DataMember(Name = "name")] public string? Name = null; [DataMember(Name = "browser_download_url")] public string? Url = null; [DataMember(Name = "digest")] public string? Digest = null; }

        /// <summary>Null unless there is a file from our own releases, with a checksum to hold it against.</summary>
        public static Release? Parse(string json)
        {
            Answer? answer;
            try
            {
                using (var stream = new MemoryStream(Encoding.UTF8.GetBytes(json))) answer = (Answer?)new DataContractJsonSerializer(typeof(Answer)).ReadObject(stream);
            }
            catch (SerializationException) { return null; }
            var asset = answer?.Assets?.FirstOrDefault(a => a.Name == FileName);
            const string kind = "sha256:";
            if (answer?.Tag == null || asset?.Url == null || asset.Digest == null || !asset.Digest.StartsWith(kind, StringComparison.Ordinal)) return null;
            if (!asset.Url.StartsWith($"https://github.com/{Repository}/releases/download/", StringComparison.Ordinal)) return null;
            return Version.TryParse(answer.Tag.Substring(answer.Tag.LastIndexOf('-') + 1), out var version) ? new Release(version, asset.Url, asset.Digest.Substring(kind.Length)) : null;
        }

        public bool IsNewerThan(Version current) => Fill(Version) > Fill(current);
        private static Version Fill(Version v) => new Version(v.Major, v.Minor, Math.Max(0, v.Build));
    }
}
