import FactoryKit
import IconPicker
import IconPickerApi
import Icons

extension Container {
    /// Registered here because the suggester's lemmatizer is the iOS one (ADR 0081).
    var iconPickerViewsFactory: Factory<IconPickerViewsFactory> {
        self { IconPickerViewsFactoryImpl(suggester: self.iconSuggester()) }.shared
    }

    /// Icon suggestions with the base forms that `NaturalLanguage` finds.
    var iconSuggester: Factory<IconSuggester> {
        self { IconSuggester(search: .shared, lemmatizer: NLWordLemmatizer()) }.singleton
    }
}
