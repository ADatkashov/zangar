package kz.zangar.zangar_app_lock

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

/**
 * Notices a change of the enrolled biometrics. A Keystore key that requires biometric authentication is destroyed by the
 * system when a new fingerprint is enrolled or all biometrics are removed. The key encrypts nothing: preparing a cipher
 * with it (which shows no prompt) tells whether it still exists.
 *
 * Android 9+ only: below it the system prompt of local_auth needs an AppCompat activity theme, so the lock is not offered.
 */
class ZangarAppLockPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).also { it.setMethodCallHandler(this) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "supported") {
            result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            result.success(null)
            return
        }
        when (call.method) {
            "mark" -> result.success(mark())
            "check" -> result.success(check())
            "clear" -> {
                clear()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun keyStore() = KeyStore.getInstance(PROVIDER).apply { load(null) }

    /** A new marker for the biometrics enrolled now, or null when there is no strong biometric to bind it to. */
    private fun mark(): String? = try {
        clear()
        val spec = KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .build()
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).apply { init(spec) }.generateKey()
        ALIAS
    } catch (e: Exception) {
        null
    }

    /** True: unchanged. False: changed or removed. Null: cannot tell right now. */
    private fun check(): Boolean? = try {
        val key = keyStore().getKey(ALIAS, null) as SecretKey?
        if (key == null) {
            false
        } else {
            Cipher.getInstance("AES/GCM/NoPadding").init(Cipher.ENCRYPT_MODE, key)
            true
        }
    } catch (e: KeyPermanentlyInvalidatedException) {
        false
    } catch (e: Exception) {
        null
    }

    private fun clear() {
        try {
            keyStore().deleteEntry(ALIAS)
        } catch (e: Exception) {
            // Nothing to remove.
        }
    }

    private companion object {
        const val CHANNEL = "kz.zangar/app_lock"
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "zangar_app_lock_enrollment"
    }
}
