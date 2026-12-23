using System.Linq;

namespace AmysTab.Core
{
    /// <summary>When to suggest a break. Only a dark or locked screen counts as one. Same as the Mac app, see PuppySpecs.md. Times are in minutes.</summary>
    public sealed class RestClock
    {
        public const double WorkTime = 60, RestTime = 5, LaterTime = 15;
        private double next;
        private double? leftAt;

        public RestClock(double now) { next = now + WorkTime; }

        /// <summary>Several notices may tell the same: the first one counts.</summary>
        public void Left(double now) => leftAt = leftAt ?? now;
        public void CameBack(double now) { if (now - leftAt >= RestTime) next = now + WorkTime; leftAt = null; }

        /// <summary>Asking once is enough for the next hour, whatever the answer.</summary>
        public bool ShouldAsk(double now) { if (now < next) return false; next = now + WorkTime; return true; }
        public void AskLater(double now) => next = now + LaterTime;
    }

    public enum BatteryNews { None, Low, Charged }

    /// <summary>What the puppy says about the battery: once at 20%, once more at 10%, and once when the power is back.</summary>
    public sealed class BatteryWatch
    {
        private static readonly int[] steps = { 10, 20 };
        private int? told;

        public static bool IsWeak((int percent, bool isCharging)? battery) => battery is (int percent, false) && percent <= steps.Last();

        public BatteryNews Note((int percent, bool isCharging)? battery)
        {
            if (!(battery is (int percent, bool isCharging))) return BatteryNews.None;
            if (isCharging) { var wasLow = told != null; told = null; return wasLow ? BatteryNews.Charged : BatteryNews.None; }
            if (percent > steps.Last()) { told = null; return BatteryNews.None; }
            var step = steps.First(s => percent <= s);
            if (told <= step) return BatteryNews.None;
            told = step;
            return BatteryNews.Low;
        }
    }
}
