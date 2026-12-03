package de.whosaidtim.radiomat

import android.content.ContentProvider
import android.content.ContentValues
import android.net.Uri
import android.os.ParcelFileDescriptor
import java.io.File

/**
 * Liefert die zwischengespeicherten Senderlogos als content://-URI.
 *
 * Android Auto lädt Artwork im eigenen Prozess und kann damit keine
 * file://-URIs aus dem App-Speicher öffnen. Über diesen Provider sind die
 * Logos auch für die Auto-Oberfläche lesbar.
 */
class LogoContentProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        if (mode != "r") return null
        val name = uri.lastPathSegment ?: return null
        if (!Regex("^[A-Za-z0-9_-]+\\.png$").matches(name)) return null
        val file = File(context!!.filesDir, "logo_cache/$name")
        if (!file.exists()) return null
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun getType(uri: Uri): String = "image/png"

    override fun query(
        uri: Uri,
        projection: Array<String>?,
        selection: String?,
        selectionArgs: Array<String>?,
        sortOrder: String?,
    ) = null

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<String>?,
    ): Int = 0
}
