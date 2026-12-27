package dev.personal.mediahub.storage

/**
 * Width and height as a file is shown. Cameras store upright pictures and videos lying on
 * their side, with a note of how far to turn them.
 */
internal fun shownSize(width: Int?, height: Int?, degrees: Int?): Pair<Int?, Int?> =
    if (degrees != null && degrees % 180 != 0) height to width else width to height
