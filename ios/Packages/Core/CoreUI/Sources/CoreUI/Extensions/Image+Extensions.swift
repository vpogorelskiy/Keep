import Assets
import SwiftUI

extension Image {
    public static func clear() -> some View {
        Image(systemName: Icons.Common.closeCircle)
            .scaledFont(size: Dimensions.clearButtonSize)
            .foregroundColor(AppColors.Text.secondary)
    }
}
