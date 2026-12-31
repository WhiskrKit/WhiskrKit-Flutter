package eu.whiskrkit.flutter_whiskrkit

import android.content.res.AssetManager
import android.graphics.Typeface
import android.net.Uri
import android.util.Log
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight

/** Builds the survey font from the font files (`asset` and `weight`) the Dart side sends. */
internal object SurveyFont {
    /**
     * [assetPath] turns a Flutter asset into its path in the APK. A file that can't be
     * read is skipped, because Compose would crash on it while drawing. `null` when none
     * is left; surveys then keep the system font.
     */
    fun load(files: List<Map<String, Any?>>, assets: AssetManager, assetPath: (String) -> String): FontFamily? {
        val fonts = files.mapNotNull { file ->
            val asset = file["asset"] as? String ?: return@mapNotNull null
            // The font manifest may percent-encode names that are not encoded in the APK.
            val path = listOf(asset, Uri.decode(asset)).map(assetPath).firstOrNull { isReadable(it, assets) }
            if (path == null) {
                Log.w("WhiskrKit", "Can't read the font file $asset")
                return@mapNotNull null
            }
            val weight = (file["weight"] as? Number)?.toInt() ?: 400
            Font(path, assets, FontWeight(weight.coerceIn(1, 1000)))
        }
        return if (fonts.isEmpty()) null else FontFamily(fonts)
    }

    private fun isReadable(path: String, assets: AssetManager): Boolean =
        runCatching { Typeface.createFromAsset(assets, path) }.isSuccess
}
