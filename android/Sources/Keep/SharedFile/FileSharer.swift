#if SKIP
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import Foundation
import SwiftUI

/// Android's share sheet for a file, called from native Swift by `AndroidPlatformPresenters`.
public final class FileSharer: @unchecked Sendable {
    public init() {}

    /// Shows the share sheet for the file at `path`. Returns why it couldn't, or nil when it is showing.
    ///
    /// The file has to be in the folder `res/xml/shared_files.xml` names.
    public func share(_ path: String, type: String) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return "The app has no activity" }
        do {
            // The authority is the provider's in AndroidManifest.xml.
            let uri = FileProvider.getUriForFile(activity, activity.packageName + ".files", java.io.File(path))
            let intent = Intent(Intent.ACTION_SEND)
            intent.setType(type)
            intent.putExtra(Intent.EXTRA_STREAM, uri)
            // The sheet's preview and the chosen app get the access from the clip data.
            intent.setClipData(ClipData.newRawUri(nil, uri))
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            activity.startActivity(Intent.createChooser(intent, nil))
            return nil
        } catch {
            return (error as? ErrorException)?.cause?.toString() ?? "\(error)"
        }
    }
}
#endif
