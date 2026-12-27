package dev.personal.mediahub.media

import java.util.Locale

/** What to call a sound or subtitle track in a menu. */
internal fun trackName(
    label: String?,
    languageTag: String?,
    channels: Int,
    number: Int,
    locale: Locale = Locale.getDefault(),
): String {
    val language = languageTag
        ?.takeUnless { it.isBlank() || it == "und" }
        ?.let { tag -> Locale.forLanguageTag(tag).getDisplayLanguage(locale).ifBlank { tag } }
    val title = label?.trim()?.takeUnless { it.isEmpty() || it.equals(language, ignoreCase = true) }
    val layout = when (channels) {
        1 -> "mono"
        2 -> "stereo"
        6 -> "5.1 surround"
        8 -> "7.1 surround"
        else -> null
    }
    val name = listOfNotNull(language, title).joinToString(", ").ifEmpty { "Track $number" }
    return if (layout == null) name else "$name, $layout"
}

/** Subtitles stored as pictures. Only text can be shown over the video. */
internal fun isPictureSubtitle(vararg types: String?): Boolean =
    types.any { type ->
        type != null && listOf("pgs", "vobsub", "dvbsubs").any { type.contains(it, ignoreCase = true) }
    }

/** Groups Media3's error numbers by what the user can do about them. */
internal fun errorKind(code: Int): String = when (code) {
    2005 -> "missing"
    2006 -> "noAccess"
    in 3000..3999, in 4000..4999 -> "unsupported"
    else -> "other"
}
