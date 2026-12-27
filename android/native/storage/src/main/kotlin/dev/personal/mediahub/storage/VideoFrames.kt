package dev.personal.mediahub.storage

/** Points in a video to try, in order, when its default frame is black. */
internal val fallbackFramePositions = listOf(0.1, 0.25, 0.5, 0.75)

/** True when no sampled ARGB pixel is brighter than a dark fade or black intro. */
internal fun isNearlyBlack(pixels: IntArray, maxLuma: Int = 24): Boolean = pixels.all { pixel ->
    val r = (pixel shr 16) and 0xFF
    val g = (pixel shr 8) and 0xFF
    val b = pixel and 0xFF
    (r * 299 + g * 587 + b * 114) / 1000 <= maxLuma
}
