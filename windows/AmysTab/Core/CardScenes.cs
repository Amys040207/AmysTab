using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;

namespace AmysTab.Core
{
    /// <summary>The backgrounds in cards.txt, for the card with both pets. The same file as on the Mac (CardScenes.swift).</summary>
    public sealed class CardScenes
    {
        /// <summary>`Width` is 0 for what is filled. `Oval`: x, y, rx, ry. `Places`: x, y, size and turn of each shape around it, the innermost first.</summary>
        public sealed class Stroke
        {
            public string Path = "";
            public int Color;
            public double Width, Alpha;
            public double[]? Oval;
            public (double x, double y, double size, double turn)[] Places = new (double, double, double, double)[0];
        }

        public sealed class Scene
        {
            public string Name = "";
            public int Top, Bottom;
            public bool IsDark;
            public readonly List<Stroke> Strokes = new List<Stroke>();
        }

        public readonly List<Scene> Scenes = new List<Scene>();
        private readonly Dictionary<string, List<Stroke>> shapes = new Dictionary<string, List<Stroke>>();
        private static readonly Lazy<CardScenes> shared = new Lazy<CardScenes>(() =>
        {
            using (var reader = new StreamReader(typeof(CardScenes).Assembly.GetManifestResourceStream("cards.txt")!)) return new CardScenes(reader.ReadToEnd());
        });
        public static CardScenes Shared => shared.Value;

        public CardScenes(string text)
        {
            var open = new List<Stroke>();
            foreach (var line in text.Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0 && l[0] != '#'))
            {
                var words = line.Split(' ');
                switch (words[0])
                {
                    case "shape": shapes[words[1]] = open = new List<Stroke>(); break;
                    case "card":
                        var scene = new Scene { Name = line.Split('|')[1].Trim(), Top = Color(words[1]).color, Bottom = Color(words[2]).color, IsDark = words[3] == "dark" };
                        Scenes.Add(scene);
                        open = scene.Strokes;
                        break;
                    default: open.AddRange(Read(words)); break;
                }
            }
        }

        private static double Number(string word) => double.Parse(word, CultureInfo.InvariantCulture);

        private IEnumerable<Stroke> Read(string[] words)
        {
            if (words[0] == "put")
            {
                var at = words.Skip(2).Select(Number).ToArray();
                var place = (at[0], at[1], at[2], at.Length > 3 ? at[3] : 0);
                return shapes[words[1]].Select(s => new Stroke { Path = s.Path, Color = s.Color, Width = s.Width, Oval = s.Oval, Alpha = s.Alpha * (at.Length > 4 ? at[4] / 100 : 1), Places = s.Places.Append(place).ToArray() }).ToList();
            }
            var (color, alpha) = Color(words[1]);
            var isLine = words[0] == "line";
            var stroke = new Stroke { Color = color, Alpha = alpha, Width = isLine ? Number(words[2]) : 0 };
            if (words[0] == "oval") stroke.Oval = words.Skip(2).Select(Number).ToArray(); else stroke.Path = string.Join(" ", words.Skip(isLine ? 3 : 2));
            return new[] { stroke };
        }

        /// <summary>FFFFFF, or FFFFFF/40 for 40% visible</summary>
        private static (int color, double alpha) Color(string word)
        {
            var parts = word.Split('/');
            return (Convert.ToInt32(parts[0], 16), parts.Length > 1 ? Number(parts[1]) / 100 : 1);
        }
    }
}
