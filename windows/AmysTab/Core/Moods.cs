using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    public enum Mood { Happy, Playful, Excited, Curious, Love, Sad, Sleepy, Sleeping, Weak }

    /// <summary>Same moods as the Mac app, see PuppySpecs.md. Times are in seconds.</summary>
    public static class Moods
    {
        public const double PlayDuration = 1.2, FallAsleepDelay = 5;

        public static Mood OnSummon(int windows, int? previousWindows, double? sinceLastSummon, int hour, bool isBatteryLow = false)
        {
            if (isBatteryLow) return Mood.Weak;
            if (windows == 0) return Mood.Curious;
            if (previousWindows is int p && p - windows >= 3) return Mood.Love;
            if (windows >= 15) return Mood.Sad;
            if (sinceLastSummon >= 30 * 60 || hour >= 23 || hour < 5) return Mood.Sleepy;
            return Mood.Happy;
        }

        public static List<double> RecentMoves(IEnumerable<double> moves, double now) => moves.Where(m => now - m <= 1.5).ToList();
        public static Mood OnMove(List<double> recentMoves) => recentMoves.Count >= 5 ? Mood.Excited : Mood.Playful;
    }
}
