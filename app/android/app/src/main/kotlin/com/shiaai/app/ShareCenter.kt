package com.shiaai.app

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileOutputStream

/**
 * Hands a finished poster — or a plain line of text — to the system share
 * sheet.
 *
 * The poster is drawn by Flutter (the Hashmi Qalmi Arabic and Nastaleeq faces,
 * the amber plate and gold hairline of the moment card), so nothing is
 * rendered here. This object only has to turn the PNG into a file that the
 * chooser can hand to WhatsApp, Telegram, Gmail or anything else.
 */
object ShareCenter {
    private const val FOLDER = "share"

    /** A fresh file per share, so a messenger never re-sends an old poster it
     * has cached under the same name. Older posters are dropped first: one
     * share is one picture. */
    private fun target(context: Context): File {
        val dir = File(context.cacheDir, FOLDER).apply { mkdirs() }
        dir.listFiles()?.forEach { file -> if (file.isFile) file.delete() }
        return File(dir, "shiaverse-${System.currentTimeMillis()}.png")
    }

    /** Writes [bytes] as a poster and opens the chooser. Returns false when the
     * bytes are not an image, so Flutter can fall back to sharing the text. */
    fun shareImage(context: Context, bytes: ByteArray, text: String): Boolean {
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return false
        val file = target(context)
        FileOutputStream(file).use { out ->
            bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, out)
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (text.isNotBlank()) putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(send, "شیئر کریں").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            // The chooser itself needs read access to the poster, not only the
            // app the reader eventually picks.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                clipData = ClipData.newRawUri("ShiaVerse", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }
        context.startActivity(chooser)
        return true
    }

    fun shareText(context: Context, text: String): Boolean {
        if (text.isBlank()) return false
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        context.startActivity(Intent.createChooser(send, "شیئر کریں").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        })
        return true
    }
}
