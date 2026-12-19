import Factory
import IconPickerApi

public extension Container {
    var iconPickerViewsFactory: Factory<IconPickerViewsFactory> {
        self { IconPickerViewsFactoryImpl() }
    }
}
