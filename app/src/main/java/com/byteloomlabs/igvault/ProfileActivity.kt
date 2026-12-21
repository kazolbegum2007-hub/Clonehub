package com.byteloomlabs.igvault

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.webkit.CookieManager
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.ProgressBar
import android.widget.Toast
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.webkit.ProfileStore
import androidx.webkit.WebViewCompat
import com.google.android.material.appbar.MaterialToolbar

class ProfileActivity : AppCompatActivity() {

    companion object {
        const val EXTRA_PROFILE_ID = "profile_id"
        private const val URL_ACCOUNTS_CENTER = "https://accountscenter.instagram.com"
        private const val URL_IG_HOME = "https://www.instagram.com/"
        private const val URL_IG_LOGIN = "https://www.instagram.com/accounts/login/"
    }

    private lateinit var webView: WebView
    private lateinit var toolbar: MaterialToolbar
    private var profile: VaultProfile? = null
    private var filePathCallback: ValueCallback<Array<Uri>>? = null

    private val fileChooserLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { result ->
        val callback = filePathCallback
        filePathCallback = null
        if (callback == null) return@registerForActivityResult
        val uris: Array<Uri>? = if (result.resultCode == RESULT_OK) {
            val data = result.data
            val clip = data?.clipData
            when {
                clip != null && clip.itemCount > 0 -> {
                    val list = mutableListOf<Uri>()
                    for (i in 0 until clip.itemCount) {
                        list.add(clip.getItemAt(i).uri)
                    }
                    list.toTypedArray()
                }
                data?.data != null -> arrayOf(data.data!!)
                else -> null
            }
        } else {
            null
        }
        callback.onReceiveValue(uris)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_profile)

        val profileId = intent.getStringExtra(EXTRA_PROFILE_ID)
        val found = if (profileId == null) null else VaultStore.find(this, profileId)
        if (found == null) {
            toast("Profile পাওয়া যায়নি।")
            finish()
            return
        }
        profile = found

        toolbar = findViewById(R.id.toolbar)
        toolbar.title = found.name
        toolbar.subtitle = "Status: " + VaultStore.statusLabel(found.status)
        toolbar.setNavigationIcon(android.R.drawable.ic_menu_revert)
        toolbar.setNavigationOnClickListener { finish() }
        toolbar.inflateMenu(R.menu.menu_profile)
        toolbar.setOnMenuItemClickListener { item ->
            when (item.itemId) {
                R.id.action_done_next -> {
                    doneAndNext()
                    true
                }
                R.id.action_skip_next -> {
                    skipToNext()
                    true
                }
                R.id.action_accounts_center -> {
                    webView.loadUrl(URL_ACCOUNTS_CENTER)
                    true
                }
                R.id.action_ig_home -> {
                    webView.loadUrl(URL_IG_HOME)
                    true
                }
                R.id.action_ig_login -> {
                    webView.loadUrl(URL_IG_LOGIN)
                    true
                }
                R.id.action_reload -> {
                    webView.reload()
                    true
                }
                R.id.action_status -> {
                    showStatusDialog()
                    true
                }
                R.id.action_deep_reset -> {
                    confirmDeepReset()
                    true
                }
                else -> false
            }
        }

        webView = findViewById(R.id.webView)
        val progressBar = findViewById<ProgressBar>(R.id.progressBar)
        setupWebView(found, progressBar)

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (webView.canGoBack()) {
                    webView.goBack()
                } else {
                    finish()
                }
            }
        })

        found.lastOpenedAt = System.currentTimeMillis()
        VaultStore.upsert(this, found)

        val startUrl = if (found.sessionPresent) URL_IG_HOME else URL_ACCOUNTS_CENTER
        webView.loadUrl(startUrl)
    }

    private fun setupWebView(current: VaultProfile, progressBar: ProgressBar) {
        // Assign this profile's separate storage BEFORE any page loads.
        if (VaultStore.multiProfileSupported()) {
            try {
                val webProfile =
                    ProfileStore.getInstance().getOrCreateProfile(current.webProfileName)
                WebViewCompat.setProfile(webView, webProfile.name)
            } catch (e: Exception) {
                toast("আলাদা profile চালু করা যায়নি, সাধারণ mode-এ খুলছে।")
            }
        }

        val settings: WebSettings = webView.settings
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.loadsImagesAutomatically = true
        settings.setSupportZoom(false)
        settings.builtInZoomControls = false
        settings.displayZoomControls = false
        settings.safeBrowsingEnabled = true
        settings.mediaPlaybackRequiresUserGesture = true

        val cookieManager: CookieManager = VaultStore.cookieManagerFor(current)
        cookieManager.setAcceptCookie(true)
        try {
            cookieManager.setAcceptThirdPartyCookies(webView, true)
        } catch (e: Exception) {
            // Some WebView builds reject this; login still works without it.
        }

        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView?,
                request: WebResourceRequest?
            ): Boolean {
                val url = request?.url?.toString() ?: return false
                if (url.startsWith("https://") || url.startsWith("http://")) {
                    return false
                }
                // tel:, mailto:, intent: and friends go to other apps, safely.
                return try {
                    val intent = if (url.startsWith("intent:")) {
                        Intent.parseUri(url, Intent.URI_INTENT_SCHEME)
                    } else {
                        Intent(Intent.ACTION_VIEW, Uri.parse(url))
                    }
                    startActivity(intent)
                    true
                } catch (e: Exception) {
                    true
                }
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                super.onPageFinished(view, url)
                persistSessionFlag()
            }
        }

        webView.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                progressBar.progress = newProgress
                progressBar.visibility = if (newProgress >= 100) View.GONE else View.VISIBLE
            }

            override fun onShowFileChooser(
                view: WebView?,
                callback: ValueCallback<Array<Uri>>?,
                params: FileChooserParams?
            ): Boolean {
                filePathCallback?.onReceiveValue(null)
                filePathCallback = callback
                val intent = Intent(Intent.ACTION_GET_CONTENT)
                intent.addCategory(Intent.CATEGORY_OPENABLE)
                intent.type = "*/*"
                val types = params?.acceptTypes
                if (types != null && types.isNotEmpty() && types[0].isNotBlank()) {
                    intent.type = types[0]
                }
                return try {
                    fileChooserLauncher.launch(Intent.createChooser(intent, "ফাইল বাছুন"))
                    true
                } catch (e: Exception) {
                    filePathCallback = null
                    false
                }
            }
        }
    }

    /** Mark this profile done, then open the next incomplete one (replacing this screen). */
    private fun doneAndNext() {
        val current = profile ?: return
        persistSessionFlag()
        current.status = VaultStore.STATUS_DONE
        current.lastOpenedAt = System.currentTimeMillis()
        VaultStore.upsert(this, current)
        val next = VaultStore.nextIncomplete(VaultStore.load(this), current.id)
        if (next == null) {
            toast("সম্পন্ন হয়েছে। সব profile সম্পন্ন।")
            finish()
            return
        }
        toast("সম্পন্ন হয়েছে। পরের profile খুলছে: " + next.name)
        openReplacement(next)
    }

    /** Open the next incomplete profile in queue order without changing status. */
    private fun skipToNext() {
        val current = profile ?: return
        persistSessionFlag()
        current.lastOpenedAt = System.currentTimeMillis()
        VaultStore.upsert(this, current)
        val next = VaultStore.skipTarget(VaultStore.load(this), current.id)
        if (next == null) {
            toast("আর কোনো অসম্পন্ন profile নেই।")
            return
        }
        toast("এড়িয়ে পরেরটা খুলছে: " + next.name)
        openReplacement(next)
    }

    /**
     * Replace this screen with the next profile's screen, so Back returns to
     * the main list instead of the finished/skipped profile. The old WebView
     * is destroyed in onDestroy; the new activity sets its own WebView profile
     * before loading, so logins stay separate.
     */
    private fun openReplacement(next: VaultProfile) {
        val intent = Intent(this, ProfileActivity::class.java)
        intent.putExtra(EXTRA_PROFILE_ID, next.id)
        startActivity(intent)
        finish()
    }

    private fun showStatusDialog() {
        val current = profile ?: return
        val labels = VaultStore.STATUS_KEYS.map { VaultStore.statusLabel(it) }.toTypedArray()
        val checked = VaultStore.STATUS_KEYS.indexOf(current.status)
        AlertDialog.Builder(this)
            .setTitle("Status বাছুন")
            .setSingleChoiceItems(labels, checked) { dialog, which ->
                current.status = VaultStore.STATUS_KEYS[which]
                VaultStore.upsert(this, current)
                toolbar.subtitle = "Status: " + VaultStore.statusLabel(current.status)
                dialog.dismiss()
                toast("Status save হয়েছে: " + VaultStore.statusLabel(current.status))
            }
            .setNegativeButton("বাতিল", null)
            .show()
    }

    private fun confirmDeepReset() {
        val current = profile ?: return
        AlertDialog.Builder(this)
            .setTitle("Deep Reset করবেন?")
            .setMessage(
                "শুধু \"" + current.name + "\" profile-এর login আর data মুছে যাবে। " +
                    "অন্য profile-এ কিছু হবে না। তারপর IG Login page খুলবে।"
            )
            .setNegativeButton("বাতিল", null)
            .setPositiveButton("Reset করুন") { _, _ -> deepReset(current) }
            .show()
    }

    private fun deepReset(current: VaultProfile) {
        try {
            val cookieManager = VaultStore.cookieManagerFor(current)
            cookieManager.removeAllCookies {
                cookieManager.flush()
            }
        } catch (e: Exception) {
            // Continue with the rest of the reset even if cookies fail.
        }
        webView.clearCache(true)
        webView.clearHistory()
        webView.clearFormData()
        current.sessionPresent = false
        current.status = VaultStore.STATUS_NEW
        VaultStore.upsert(this, current)
        toolbar.subtitle = "Status: " + VaultStore.statusLabel(current.status)
        webView.loadUrl(URL_IG_LOGIN)
        toast("Deep Reset হয়ে গেছে। এখন নতুন করে login করুন।")
    }

    private fun persistSessionFlag() {
        val current = profile ?: return
        val present = VaultStore.hasIgSession(current)
        if (present != current.sessionPresent) {
            current.sessionPresent = present
            VaultStore.upsert(this, current)
        }
    }

    override fun onPause() {
        super.onPause()
        persistSessionFlag()
        val current = profile
        if (current != null) {
            current.lastOpenedAt = System.currentTimeMillis()
            VaultStore.upsert(this, current)
        }
        if (::webView.isInitialized) webView.onPause()
    }

    override fun onResume() {
        super.onResume()
        if (::webView.isInitialized) webView.onResume()
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            webView.stopLoading()
            webView.destroy()
        }
        super.onDestroy()
    }

    private fun toast(text: String) {
        Toast.makeText(this, text, Toast.LENGTH_LONG).show()
    }
}
