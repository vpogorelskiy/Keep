import Foundation

extension Icons {
    /// Icons for the Overview feature.
    public enum Overview {
        public static let tab = "chart.pie"

        /// Chart mode toggle in donut mode: switches to the line chart.
        public static let lineChartMode = "chart.xyaxis.line"
        /// Chart mode toggle in line mode: switches back to the donut (same symbol as the tab).
        public static let donutMode = "chart.pie"

        /// Trends row toggle, line shown.
        public static let trendOn = "checkmark.circle.fill"
        /// Trends row toggle, line hidden.
        public static let trendOff = "circle"
    }
}
