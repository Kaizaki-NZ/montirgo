package id.montirgo.montirgo

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    // Dipakai lib/services/sesi_terenkripsi.dart untuk menyimpan sesi login.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val brankas = Brankas(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "montirgo/brankas")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "baca" -> result.success(brankas.baca())
                        "tulis" -> {
                            brankas.tulis(call.arguments as String)
                            result.success(null)
                        }
                        "hapus" -> {
                            brankas.hapus()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    // Mis. kunci hilang setelah HP dipulihkan: isi lama tidak bisa
                    // dibuka lagi, jadi dibuang. Isi rahasianya tidak ikut dilaporkan.
                    brankas.hapus()
                    result.error("brankas", e.javaClass.simpleName, null)
                }
            }
    }
}

/** Satu teks rahasia, dienkripsi AES-GCM dengan kunci dari Android Keystore. */
private class Brankas(context: Context) {
    private val prefs = context.getSharedPreferences("brankas", Context.MODE_PRIVATE)

    fun tulis(teks: String) {
        val cipher = Cipher.getInstance(ALGORITMA)
        cipher.init(Cipher.ENCRYPT_MODE, kunci())
        val acak = cipher.doFinal(teks.toByteArray(Charsets.UTF_8))
        prefs.edit()
            .putString("iv", Base64.encodeToString(cipher.iv, Base64.NO_WRAP))
            .putString("isi", Base64.encodeToString(acak, Base64.NO_WRAP))
            .apply()
    }

    fun baca(): String? {
        val iv = prefs.getString("iv", null) ?: return null
        val isi = prefs.getString("isi", null) ?: return null
        val cipher = Cipher.getInstance(ALGORITMA)
        cipher.init(
            Cipher.DECRYPT_MODE,
            kunci(),
            GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)),
        )
        return String(cipher.doFinal(Base64.decode(isi, Base64.NO_WRAP)), Charsets.UTF_8)
    }

    fun hapus() = prefs.edit().clear().apply()

    private fun kunci(): SecretKey {
        val keystore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (keystore.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val pembuat = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        pembuat.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return pembuat.generateKey()
    }

    private companion object {
        const val KEYSTORE = "AndroidKeyStore"
        const val ALIAS = "montirgo_sesi"
        const val ALGORITMA = "AES/GCM/NoPadding"
    }
}
