package dev.personal.mediahub.storage

/**
 * Videos and photos are listed by file name. Their embedded title is unreliable:
 * OPPO's camera writes "Oplus_0" into every recording. Songs keep their tag title.
 */
internal fun titleFromFileName(displayName: String): String {
    val stem = displayName.substringBeforeLast('.')
    return stem.ifBlank { displayName }
}
