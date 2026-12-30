import Assets
import SwiftUI

extension Image {
    public static func clear() -> some View {
        Image(icon: Icons.Common.closeCircle)
            .scaledFont(size: Dimensions.clearButtonSize)
            .foregroundColor(AppColors.Text.secondary)
    }
}
