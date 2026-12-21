package com.byteloomlabs.igvault

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.View
import android.widget.EditText
import android.widget.PopupMenu
import android.widget.TextView
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.floatingactionbutton.FloatingActionButton

class MainActivity : AppCompatActivity() {

    private lateinit var adapter: ProfileAdapter
    private lateinit var tvSummary: TextView
    private lateinit var tvEmpty: TextView
    private lateinit var etSearch: EditText
    private var allProfiles: MutableList<VaultProfile> = mutableListOf()

    private val exportLauncher = registerForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri: Uri? ->
        if (uri == null) return@registerForActivityResult
        try {
            val text = VaultStore.exportJson(allProfiles)
            contentResolver.openOutputStream(uri)?.use { out ->
                out.write(text.toByteArray(Charsets.UTF_8))
            }
            toast("Export হয়ে গেছে। এতে কোনো password বা cookie নেই।")
        } catch (e: Exception) {
            toast("Export করা যায়নি: " + (e.message ?: "অজানা error"))
        }
    }

    private val importLauncher = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri == null) return@registerForActivityResult
        try {
            val text = contentResolver.openInputStream(uri)?.use { input ->
                input.readBytes().toString(Charsets.UTF_8)
            } ?: ""
            val imported = VaultStore.parseImport(text)
            if (imported == null) {
                toast("এই ফাইলটা IG Vault-এর export মনে হচ্ছে না।")
                return@registerForActivityResult
            }
            val list = VaultStore.load(this)
            list.addAll(imported)
            VaultStore.save(this, list)
            refresh()
            toast(imported.size.toString() + "টা profile import হয়েছে। Login আবার করতে হবে।")
        } catch (e: Exception) {
            toast("Import করা যায়নি: " + (e.message ?: "অজানা error"))
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        val toolbar = findViewById<MaterialToolbar>(R.id.toolbar)
        toolbar.inflateMenu(R.menu.menu_main)
        toolbar.setOnMenuItemClickListener { item ->
            when (item.itemId) {
                R.id.action_export -> {
                    exportLauncher.launch("igvault-profiles.json")
                    true
                }
                R.id.action_import -> {
                    importLauncher.launch(arrayOf("application/json", "text/plain", "*/*"))
                    true
                }
                R.id.action_about -> {
                    showAbout()
                    true
                }
                else -> false
            }
        }

        tvSummary = findViewById(R.id.tvSummary)
        tvEmpty = findViewById(R.id.tvEmpty)
        etSearch = findViewById(R.id.etSearch)

        val rv = findViewById<RecyclerView>(R.id.rvProfiles)
        rv.layoutManager = LinearLayoutManager(this)
        adapter = ProfileAdapter(
            onOpen = { profile -> openProfile(profile) },
            onMore = { profile, anchor -> showProfileMenu(profile, anchor) }
        )
        rv.adapter = adapter

        findViewById<FloatingActionButton>(R.id.fabAdd).setOnClickListener {
            showEditDialog(null)
        }

        etSearch.addTextChangedListener(object : TextWatcher {
            override fun afterTextChanged(s: Editable?) {
                applyFilter()
            }

            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
        })

        warnIfNoMultiProfile()
    }

    override fun onResume() {
        super.onResume()
        refresh()
    }

    private fun refresh() {
        allProfiles = VaultStore.refreshAllSessions(this)
        val total = allProfiles.size
        var loggedIn = 0
        var done = 0
        for (p in allProfiles) {
            if (p.sessionPresent) loggedIn++
            if (p.status == VaultStore.STATUS_DONE) done++
        }
        tvSummary.text =
            "মোট profile: " + total + "   •   Login আছে: " + loggedIn + "   •   সম্পন্ন: " + done
        applyFilter()
    }

    private fun applyFilter() {
        val query = etSearch.text?.toString()?.trim()?.lowercase() ?: ""
        val filtered = if (query.isEmpty()) {
            allProfiles
        } else {
            allProfiles.filter { p ->
                p.name.lowercase().contains(query) ||
                    p.username.lowercase().contains(query) ||
                    p.note.lowercase().contains(query)
            }
        }
        adapter.submit(VaultStore.sorted(filtered))
        tvEmpty.visibility = if (allProfiles.isEmpty()) View.VISIBLE else View.GONE
    }

    private fun openProfile(profile: VaultProfile) {
        val intent = Intent(this, ProfileActivity::class.java)
        intent.putExtra(ProfileActivity.EXTRA_PROFILE_ID, profile.id)
        startActivity(intent)
    }

    private fun showProfileMenu(profile: VaultProfile, anchor: View) {
        val popup = PopupMenu(this, anchor)
        popup.menu.add(0, 1, 0, "খুলুন")
        popup.menu.add(0, 2, 0, "Edit")
        popup.menu.add(0, 3, 0, if (profile.pinned) "Pin খুলুন" else "Pin করুন")
        popup.menu.add(0, 4, 0, "Duplicate (খালি copy)")
        for ((index, key) in VaultStore.STATUS_KEYS.withIndex()) {
            val mark = if (profile.status == key) "✓ " else ""
            popup.menu.add(0, 100 + index, 0, mark + "Status: " + VaultStore.statusLabel(key))
        }
        popup.menu.add(0, 5, 0, "Delete")
        popup.setOnMenuItemClickListener { item ->
            when {
                item.itemId == 1 -> openProfile(profile)
                item.itemId == 2 -> showEditDialog(profile)
                item.itemId == 3 -> {
                    profile.pinned = !profile.pinned
                    VaultStore.upsert(this, profile)
                    refresh()
                }
                item.itemId == 4 -> duplicateProfile(profile)
                item.itemId in 100..103 -> {
                    profile.status = VaultStore.STATUS_KEYS[item.itemId - 100]
                    VaultStore.upsert(this, profile)
                    refresh()
                }
                item.itemId == 5 -> confirmDelete(profile)
            }
            true
        }
        popup.show()
    }

    private fun duplicateProfile(profile: VaultProfile) {
        val copy = VaultStore.newProfile(
            name = profile.name + " (copy)",
            username = profile.username,
            note = if (profile.note.isBlank()) "Duplicate করা খালি profile" else profile.note
        )
        VaultStore.upsert(this, copy)
        refresh()
        toast("খালি copy তৈরি হয়েছে। এতে আলাদা করে login করতে হবে।")
    }

    private fun confirmDelete(profile: VaultProfile) {
        AlertDialog.Builder(this)
            .setTitle("Profile delete করবেন?")
            .setMessage(
                "\"" + profile.name + "\" profile আর এর login data মুছে যাবে। " +
                    "এটা ফেরত আনা যাবে না।"
            )
            .setNegativeButton("বাতিল", null)
            .setPositiveButton("Delete") { _, _ ->
                VaultStore.deleteWebProfile(profile)
                VaultStore.remove(this, profile.id)
                refresh()
                toast("Profile delete হয়েছে।")
            }
            .show()
    }

    private fun showEditDialog(existing: VaultProfile?) {
        val view = layoutInflater.inflate(R.layout.dialog_profile_edit, null)
        val etName = view.findViewById<EditText>(R.id.etName)
        val etUsername = view.findViewById<EditText>(R.id.etUsername)
        val etNote = view.findViewById<EditText>(R.id.etNote)
        if (existing != null) {
            etName.setText(existing.name)
            etUsername.setText(existing.username)
            etNote.setText(existing.note)
        }
        val title = if (existing == null) "নতুন profile" else "Profile edit"
        AlertDialog.Builder(this)
            .setTitle(title)
            .setView(view)
            .setNegativeButton("বাতিল", null)
            .setPositiveButton("Save") { _, _ ->
                val name = etName.text?.toString()?.trim() ?: ""
                if (name.isEmpty()) {
                    toast("নাম দেওয়া বাধ্যতামূলক।")
                    return@setPositiveButton
                }
                val username = (etUsername.text?.toString()?.trim() ?: "").removePrefix("@")
                val note = etNote.text?.toString()?.trim() ?: ""
                if (existing == null) {
                    VaultStore.upsert(this, VaultStore.newProfile(name, username, note))
                    toast("Profile তৈরি হয়েছে।")
                } else {
                    existing.name = name
                    existing.username = username
                    existing.note = note
                    VaultStore.upsert(this, existing)
                    toast("Save হয়েছে।")
                }
                refresh()
            }
            .show()
    }

    private fun warnIfNoMultiProfile() {
        if (VaultStore.multiProfileSupported()) return
        if (VaultStore.wasWarnedNoMulti(this)) return
        VaultStore.markWarnedNoMulti(this)
        AlertDialog.Builder(this)
            .setTitle("সতর্কতা: আলাদা login রাখা যাবে না")
            .setMessage(
                "এই ফোনের WebView পুরোনো, তাই প্রতিটা profile-এর login আলাদা রাখার " +
                    "সুবিধা (multi-profile) এখানে নেই। Profile list ঠিকমতো চলবে, কিন্তু " +
                    "সব profile একই login ভাগ করে নেবে।\n\n" +
                    "Play Store থেকে Android System WebView / Chrome update দিলে এই " +
                    "সুবিধা চালু হতে পারে।"
            )
            .setPositiveButton("বুঝেছি", null)
            .show()
    }

    private fun showAbout() {
        val multiText = if (VaultStore.multiProfileSupported()) {
            "এই ফোনে আলাদা login (multi-profile): চালু আছে ✓"
        } else {
            "এই ফোনে আলাদা login (multi-profile): নেই ✗ (WebView update দরকার)"
        }
        val message =
            "IG Vault 0.1.0 (Step 1)\n" +
                "ByteLoom Labs\n\n" +
                "কাজ: প্রতিটা Instagram account আলাদা profile-এ রাখা, আর Meta থেকে " +
                "IG বানানোর ধাপগুলো নিজে হাতে করার সময় status ধরে রাখা।\n\n" +
                "যা করে না: password সেভ করে না, cookie দেখায় বা copy করে না, " +
                "নিজে থেকে account খোলে না। সব login আর তৈরি করার কাজ আপনি নিজে করেন।\n\n" +
                multiText
        AlertDialog.Builder(this)
            .setTitle("About")
            .setMessage(message)
            .setPositiveButton("ঠিক আছে", null)
            .show()
    }

    private fun toast(text: String) {
        Toast.makeText(this, text, Toast.LENGTH_LONG).show()
    }
}
