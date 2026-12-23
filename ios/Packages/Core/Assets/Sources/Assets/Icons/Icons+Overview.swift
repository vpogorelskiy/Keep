import Foundation

extension Icons {
    /// Icons for the Overview feature.
    public enum Overview {
        public static let tab = "glyph.chart-pie-slice"

        /// Chart mode toggle in donut mode: switches to the line chart.
        public static let lineChartMode = "glyph.chart-line"
        /// Chart mode toggle in line mode: switches back to the donut (same symbol as the tab).
        public static let donutMode = "glyph.chart-pie-slice"

        /// Trends row toggle, line shown.
        public static let trendOn = "glyph.check-circle.fill"
        /// Trends row toggle, line hidden.
        public static let trendOff = "glyph.circle"
    }
}
