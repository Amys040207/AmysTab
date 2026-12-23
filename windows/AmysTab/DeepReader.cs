using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;
using AmysTab.Core;
using Windows.Data.Pdf;
using Windows.Graphics.Imaging;
using Windows.Media.Ocr;
using Windows.Storage;
using Windows.Storage.Streams;

namespace AmysTab
{
    /// <summary>Gets the text out of one file: what is written in a document, or what can be read on a picture.</summary>
    internal static class DeepReader
    {
        private static readonly HashSet<string> pictures = new HashSet<string> { ".png", ".jpg", ".jpeg", ".bmp", ".tif", ".tiff", ".webp", ".heic" };
        private static readonly HashSet<string> documents = new HashSet<string> { ".pdf", ".docx", ".xlsx", ".pptx", ".doc", ".rtf", ".txt", ".md", ".csv" };
        private const int ScannedPages = 5;
        private static readonly Lazy<OcrEngine?> eyes = new Lazy<OcrEngine?>(() => OcrEngine.TryCreateFromUserProfileLanguages() ?? OcrEngine.AvailableRecognizerLanguages.Select(OcrEngine.TryCreateFromLanguage).FirstOrDefault());

        public static bool Reads(string name) { var type = Path.GetExtension(name).ToLowerInvariant(); return pictures.Contains(type) || documents.Contains(type); }

        public static string Read(string path)
        {
            try
            {
                var type = Path.GetExtension(path).ToLowerInvariant();
                if (pictures.Contains(type)) return Task.Run(() => Picture(path)).Result;
                switch (type)
                {
                    case ".docx": case ".xlsx": case ".pptx": return Office(path);
                    case ".doc": case ".rtf": return Filtered(path);
                    case ".pdf": var text = Filtered(path); return text.Count(char.IsLetter) >= 20 ? text : text + Task.Run(() => Scanned(path)).Result;
                    default: return Plain(path);
                }
            }
            // locked, damaged or protected: nothing to find in it
            catch (Exception) { return ""; }
        }

        /// <summary>How a text file starts, for the closer look. Those with a layout of their own have a better picture.</summary>
        public static string? Glance(string path)
        {
            try
            {
                if (new[] { ".rtf", ".html", ".htm", ".lnk", ".url" }.Contains(Path.GetExtension(path).ToLowerInvariant())) return null;
                // only in the cloud: opening it would download it
                if (((int)File.GetAttributes(path) & (0x1000 | 0x40000 | 0x400000)) != 0) return null;
                var data = new byte[6000];
                using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) return DeepText.Glance(data, file.Read(data, 0, data.Length));
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is ArgumentException || e is NotSupportedException) { return null; }
        }

        private static string Plain(string path)
        {
            using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new StreamReader(file, Encoding.UTF8, true))
            {
                var text = new char[DeepText.Longest * 2];
                return new string(text, 0, reader.ReadBlock(text, 0, text.Length));
            }
        }

        private static string Office(string path)
        {
            var text = new StringBuilder();
            using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var zip = new ZipArchive(file, ZipArchiveMode.Read))
                foreach (var part in zip.Entries.Where(e => e.FullName == "word/document.xml" || e.FullName == "xl/sharedStrings.xml" || e.FullName.StartsWith("ppt/slides/slide", StringComparison.Ordinal)))
                {
                    if (text.Length > DeepText.Longest) break;
                    using (var reader = new StreamReader(part.Open(), Encoding.UTF8))
                    {
                        var xml = new char[4_000_000];
                        text.Append(DeepText.OfXml(new string(xml, 0, reader.ReadBlock(xml, 0, xml.Length)))).Append(' ');
                    }
                }
            return text.ToString();
        }

        /// <summary>The text Windows itself would index, for the kinds of files it knows.</summary>
        private static string Filtered(string path)
        {
            if (LoadIFilter(path, IntPtr.Zero, out var filter) != 0 || filter == null) return "";
            try
            {
                if (filter.Init(0x3F, 0, IntPtr.Zero, out _) < 0) return "";
                var text = new StringBuilder();
                var part = new char[4096];
                while (text.Length < DeepText.Longest)
                {
                    var status = filter.GetChunk(out var chunk);
                    if (status < 0) { if (status == unchecked((int)0x8004170B) || status == unchecked((int)0x8004170C)) continue; break; }
                    if ((chunk.State & 1) == 0) continue;
                    while (text.Length < DeepText.Longest)
                    {
                        var size = (uint)part.Length - 1;
                        var got = filter.GetText(ref size, part);
                        if (got < 0) break;
                        text.Append(part, 0, (int)Math.Min(size, part.Length));
                        if (got == 0x41709) break;
                    }
                    text.Append(' ');
                }
                return text.ToString();
            }
            finally { Marshal.ReleaseComObject(filter); }
        }

        private static async Task<string> Picture(string path)
        {
            var file = await StorageFile.GetFileFromPathAsync(path);
            using (var stream = await file.OpenReadAsync()) return await See(stream);
        }

        private static async Task<string> Scanned(string path)
        {
            var document = await PdfDocument.LoadFromFileAsync(await StorageFile.GetFileFromPathAsync(path));
            var text = new StringBuilder();
            for (uint i = 0; i < Math.Min(ScannedPages, document.PageCount); i++)
                using (var page = document.GetPage(i))
                using (var stream = new InMemoryRandomAccessStream())
                {
                    await page.RenderToStreamAsync(stream, new PdfPageRenderOptions { DestinationWidth = 1600 });
                    text.Append(await See(stream)).Append(' ');
                }
            return text.ToString();
        }

        private static async Task<string> See(IRandomAccessStream stream)
        {
            if (eyes.Value == null) return "";
            var decoder = await BitmapDecoder.CreateAsync(stream);
            var longest = Math.Max(decoder.PixelWidth, decoder.PixelHeight);
            var scale = Math.Min(1, Math.Min(2200u, OcrEngine.MaxImageDimension) / (double)longest);
            var size = new BitmapTransform { ScaledWidth = (uint)Math.Max(1, decoder.PixelWidth * scale), ScaledHeight = (uint)Math.Max(1, decoder.PixelHeight * scale), InterpolationMode = BitmapInterpolationMode.Fant };
            using (var bitmap = await decoder.GetSoftwareBitmapAsync(BitmapPixelFormat.Bgra8, BitmapAlphaMode.Premultiplied, size, ExifOrientationMode.RespectExifOrientation, ColorManagementMode.DoNotColorManage))
                return string.Join(" ", (await eyes.Value.RecognizeAsync(bitmap)).Lines.Select(l => l.Text));
        }

        [StructLayout(LayoutKind.Sequential)] private struct Chunk { public uint Id; public int Break, State; public uint Locale; public Guid Set; public IntPtr PropertyKind, Property; public uint Source, Start, Length; }
        [ComImport, Guid("89BCB740-6119-101A-BCB7-00DD010655AF"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IFilter
        {
            [PreserveSig] int Init(int flags, int count, IntPtr attributes, out int found);
            [PreserveSig] int GetChunk(out Chunk chunk);
            [PreserveSig] int GetText(ref uint size, [Out, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] char[] text);
        }
        [DllImport("query.dll", CharSet = CharSet.Unicode)] private static extern int LoadIFilter(string path, IntPtr outer, [MarshalAs(UnmanagedType.Interface)] out IFilter? filter);
    }
}
