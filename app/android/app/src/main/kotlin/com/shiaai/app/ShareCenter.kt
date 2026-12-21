package com.shiaai.app

import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileOutputStream

/**
 * Hands a finished poster — or a plain line of text — to the system share
 * sheet, and can also put the same poster in the reader's gallery.
 *
 * The poster is drawn by Flutter (the Hashmi Qalmi Arabic and Nastaleeq faces,
 * the amber plate and gold hairline of the moment card), so nothing is rendered
 * here. This object only has to turn the PNG into a file that the chooser can
 * hand to WhatsApp, Telegram, Gmail or anything else.
 *
 * Two details decide whether a messenger actually receives the picture:
 *
 *  * the bytes go to the file *as they are*. Decoding and re-compressing the
 *    poster in the platform used to lose nothing visible but cost a full
 *    decode-and-encode on the frame the sheet should have opened — and a failed
 *    decode silently turned the share into text only;
 *  * the read permission is granted to every app that can answer the share, not
 *    only carried as a flag on the intent. Some messengers (WhatsApp on several
 *    vendor ROMs is the loudest) read `EXTRA_STREAM` through their own process
 *    and never inherit the chooser's grant, which is exactly the "nothing was
 *    sent" the first build produced.
 */
object ShareCenter {
    private const val FOLDER = "share"

    /** `ok`, or a reason the caller can show the reader. */
    const val OK = "ok"
    const val NOT_AN_IMAGE = "not-an-image"
    const val NO_TARGET = "no-target"
    const val UNSUPPORTED = "unsupported"

    /** A fresh file per share, so a messenger never re-sends an old poster it
     * has cached under the same name. Older posters are dropped first: one
     * share is one picture. */
    private fun target(context: Context): File {
        val dir = File(context.cacheDir, FOLDER).apply { mkdirs() }
        dir.listFiles()?.forEach { file -> if (file.isFile) file.delete() }
        return File(dir, "shiaverse-${System.currentTimeMillis()}.png")
    }

    /** A PNG starts with `\u0089PNG`; anything else cannot be shared as one. */
    private fun isPng(bytes: ByteArray): Boolean =
        bytes.size > 8 &&
            bytes[0] == 0x89.toByte() &&
            bytes[1] == 'P'.code.toByte() &&
            bytes[2] == 'N'.code.toByte() &&
            bytes[3] == 'G'.code.toByte()

    private fun write(context: Context, bytes: ByteArray): Uri {
        val file = target(context)
        FileOutputStream(file).use { out -> out.write(bytes) }
        return FileProvider.getUriForFile(context, "${context.packageName}.share", file)
    }

    /**
     * Opens the chooser with the poster. Returns [OK] when a chooser was opened,
     * otherwise the reason it was not — Flutter shows that reason and offers the
     * gallery instead of quietly sending the text alone.
     */
    fun shareImage(context: Context, bytes: ByteArray, text: String): String {
        if (!isPng(bytes)) return NOT_AN_IMAGE
        val uri = try {
            write(context, bytes)
        } catch (error: Exception) {
            return "write: ${error.message}"
        }
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (text.isNotBlank()) putExtra(Intent.EXTRA_TEXT, text)
            // Both the clip data and the flag: the chooser reads the first, the
            // receiving app the second.
            clipData = ClipData.newUri(context.contentResolver, "ShiaVerse", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val targets = context.packageManager.queryIntentActivities(send, PackageManager.MATCH_DEFAULT_ONLY)
        if (targets.isEmpty()) return NO_TARGET
        // The explicit grant: every messenger that can take the picture is told
        // by name that it may read this one URI.
        targets.forEach { target ->
            try {
                context.grantUriPermission(
                    target.activityInfo.packageName,
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            } catch (_: Exception) {
                // Some launchers expose stub activities; the chooser still works.
            }
        }
        val chooser = Intent.createChooser(send, "شیئر کریں").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(chooser)
        return OK
    }

    /**
     * Puts the poster in the phone's gallery, under `Pictures/ShiaVerse`.
     *
     * This is the path that cannot be refused: a messenger that will not take a
     * picture from another app will still take one the reader picked from their
     * own gallery. MediaStore's own pending flag keeps half-written files out of
     * the gallery on Android 10 and later; older releases only have the app's
     * private folder, so they report [UNSUPPORTED] and the reader shares instead.
     */
    fun saveToGallery(context: Context, bytes: ByteArray): String {
        if (!isPng(bytes)) return NOT_AN_IMAGE
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return UNSUPPORTED
        val name = "shiaverse-${System.currentTimeMillis()}.png"
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/ShiaVerse")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        return try {
            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return "insert"
            resolver.openOutputStream(uri).use { out ->
                if (out == null) return "open"
                out.write(bytes)
            }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            OK
        } catch (error: Exception) {
            "gallery: ${error.message}"
        }
    }

    fun shareText(context: Context, text: String): String {
        if (text.isBlank()) return "empty"
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        context.startActivity(Intent.createChooser(send, "شیئر کریں").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        })
        return OK
    }
}
