using System;

namespace AmysTab.Core
{
    /// <summary>A rectangle with y going down, in whatever unit the caller uses.</summary>
    public readonly struct Box : IEquatable<Box>
    {
        public readonly double X, Y, Width, Height;
        public Box(double x, double y, double width, double height) { X = x; Y = y; Width = width; Height = height; }
        public double Right => X + Width;
        public double Bottom => Y + Height;
        public double MidX => X + Width / 2;
        public double MidY => Y + Height / 2;
        public double Area => Math.Max(0, Width) * Math.Max(0, Height);
        public bool Contains(double x, double y) => x >= X && x < Right && y >= Y && y < Bottom;
        public bool Intersects(Box o) => X < o.Right && o.X < Right && Y < o.Bottom && o.Y < Bottom;
        public Box Intersect(Box o)
        {
            double x = Math.Max(X, o.X), y = Math.Max(Y, o.Y);
            return new Box(x, y, Math.Max(0, Math.Min(Right, o.Right) - x), Math.Max(0, Math.Min(Bottom, o.Bottom) - y));
        }
        public Box Union(Box o)
        {
            double x = Math.Min(X, o.X), y = Math.Min(Y, o.Y);
            return new Box(x, y, Math.Max(Right, o.Right) - x, Math.Max(Bottom, o.Bottom) - y);
        }
        public Box MoveTo(double x, double y) => new Box(x, y, Width, Height);
        public Box Scale(double k) => new Box(X * k, Y * k, Width * k, Height * k);
        public bool Equals(Box o) => X == o.X && Y == o.Y && Width == o.Width && Height == o.Height;
        public override bool Equals(object? o) => o is Box b && Equals(b);
        public override int GetHashCode() => X.GetHashCode() ^ (Y.GetHashCode() * 397) ^ Width.GetHashCode() ^ (Height.GetHashCode() * 31);
        public override string ToString() => $"({X:0.#}, {Y:0.#}, {Width:0.#}, {Height:0.#})";
    }
}
