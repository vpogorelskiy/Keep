import Foundation
import Assets

extension Strings {
    public enum Currencies {
        public static let title = String(
            localized: "currencies.title",
            defaultValue: "Currencies",
            bundle: .module
        )

        public static let pickerTitle = String(
            localized: "currencies.picker_title",
            defaultValue: "Currency",
            bundle: .module
        )

        public static let defaultCurrency = String(
            localized: "currencies.default_currency",
            defaultValue: "Default Currency",
            bundle: .module
        )

        public static let searchPlaceholder = String(
            localized: "currencies.search_placeholder",
            defaultValue: "Search by name or code",
            bundle: .module
        )

        public static let sectionPinned = String(
            localized: "currencies.section_pinned",
            defaultValue: "Pinned",
            bundle: .module
        )

        public static let sectionAll = String(
            localized: "currencies.section_all",
            defaultValue: "All Currencies",
            bundle: .module
        )

        public static let pinnedFooter = String(
            localized: "currencies.pinned_footer",
            defaultValue: "Currencies of your accounts are pinned automatically. Swipe right on a currency to pin or unpin it.",
            bundle: .module
        )

        public static let pin = String(
            localized: "currencies.pin",
            defaultValue: "Pin",
            bundle: .module
        )

        public static let unpin = String(
            localized: "currencies.unpin",
            defaultValue: "Unpin",
            bundle: .module
        )

        public static let defaultLabel = String(
            localized: "currencies.default_label",
            defaultValue: "Default",
            bundle: .module
        )

        public static let noRate = String(
            localized: "currencies.no_rate",
            defaultValue: "No rate",
            bundle: .module
        )

        public static let ratesNeverUpdated = String(
            localized: "currencies.rates_never_updated",
            defaultValue: "Rates haven't been downloaded yet.",
            bundle: .module
        )

        public static let exchangeRate = String(
            localized: "currencies.exchange_rate",
            defaultValue: "Exchange rate",
            bundle: .module
        )

        public static let exchangeRateError = String(
            localized: "currencies.exchange_rate_error",
            defaultValue: "Exchange rate must be greater than zero",
            bundle: .module
        )

        public static let customRate = String(
            localized: "currencies.custom_rate",
            defaultValue: "Custom Rate",
            bundle: .module
        )

        public static let ratesAttribution = String(
            localized: "currencies.rates_attribution",
            defaultValue: "Rates by Exchange Rate API",
            bundle: .module
        )

        public static let pinToTop = String(
            localized: "currencies.pin_to_top",
            defaultValue: "Pin to Top",
            bundle: .module
        )

        public static let defaultAlwaysPinned = String(
            localized: "currencies.default_always_pinned",
            defaultValue: "The default currency is always pinned.",
            bundle: .module
        )

        public static let sectionAccounts = String(
            localized: "currencies.section_accounts",
            defaultValue: "Accounts",
            bundle: .module
        )

        public static let makeDefaultFooter = String(
            localized: "currencies.make_default_footer",
            defaultValue: "Totals and Overview will show amounts in this currency.",
            bundle: .module
        )

        public static let defaultFooter = String(
            localized: "currencies.default_footer",
            defaultValue: "Totals, Overview and exchange rates use this currency. To change it, open another currency and turn on Default Currency.",
            bundle: .module
        )

        public static let noRateFooter = String(
            localized: "currencies.no_rate_footer",
            defaultValue: "The rates service has no rate for this currency. Turn on Custom Rate to set one.",
            bundle: .module
        )

        /// "1 EUR = 117.18 RSD".
        public static func rateLine(currencyId: String, amount: String, baseId: String) -> String {
            String(
                format: String(
                    localized: "currencies.rate_line",
                    defaultValue: "1 %1$@ = %2$@ %3$@",
                    bundle: .module
                ),
                currencyId,
                amount,
                baseId
            )
        }

        /// "Rates update daily. Last update: Today."
        public static func ratesUpdated(_ day: String) -> String {
            String(
                format: String(
                    localized: "currencies.rates_updated",
                    defaultValue: "Rates update daily. Last update: %@.",
                    bundle: .module
                ),
                day
            )
        }

        /// "A custom rate isn't updated automatically. Today's rate: 1 EUR = 117.18 RSD."
        public static func rateCustomFooter(_ marketRate: String) -> String {
            String(
                format: String(
                    localized: "currencies.rate_custom_footer",
                    defaultValue: "A custom rate isn't updated automatically. Today's rate: %@.",
                    bundle: .module
                ),
                marketRate
            )
        }

        /// "2 accounts" (pluralized in the catalog).
        public static func accountsCount(_ count: Int) -> String {
            let format = String(
                localized: "currencies.accounts_count",
                defaultValue: "%lld accounts",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        /// "2 accounts use this currency." (pluralized in the catalog).
        public static func accountsUseCurrency(_ count: Int) -> String {
            let format = String(
                localized: "currencies.accounts_use_currency",
                defaultValue: "%lld accounts use this currency.",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }
    }
}
