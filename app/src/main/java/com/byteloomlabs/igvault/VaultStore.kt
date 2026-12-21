package com.byteloomlabs.igvault

import android.content.Context
import android.webkit.CookieManager
import androidx.webkit.ProfileStore
import androidx.webkit.WebViewFeature
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * One saved profile record. No password and no cookie value is ever stored here;
 * [sessionPresent] is only a cached yes/no flag for the dashboard.
 */
data class VaultProfile(
    var id: String,
    var webProfileName: String,
    var name: String,
    var username: String,
    var note: String,
    var status: String,
    var pinned: Boolean,
    var createdAt: Long,
    var lastOpenedAt: Long,
    var sessionPresent: Boolean
) {
    fun toJson(): JSONObject {
        val o = JSONObject()
        o.put("id", id)
        o.put("webProfileName", webProfileName)
        o.put("name", name)
        o.put("username", username)
        o.put("note", note)
        o.put("status", status)
        o.put("pinned", pinned)
        o.put("createdAt", createdAt)
        o.put("lastOpenedAt", lastOpenedAt)
        o.put("sessionPresent", sessionPresent)
        return o
    }

    companion object {
        fun fromJson(o: JSONObject): VaultProfile {
            val id = o.optString("id", UUID.randomUUID().toString())
            return VaultProfile(
                id = id,
                webProfileName = o.optString("webProfileName", webNameFor(id)),
                name = o.optString("name", "Profile"),
                username = o.optString("username", ""),
                note = o.optString("note", ""),
                status = o.optString("status", VaultStore.STATUS_NEW),
                pinned = o.optBoolean("pinned", false),
                createdAt = o.optLong("createdAt", System.currentTimeMillis()),
                lastOpenedAt = o.optLong("lastOpenedAt", 0L),
                sessionPresent = o.optBoolean("sessionPresent", false)
            )
        }

        fun webNameFor(id: String): String {
            return "p_" + id.replace("-", "")
        }
    }
}

/**
 * Data layer: SharedPreferences + JSON. Named VaultStore so it never clashes
 * with androidx.webkit.ProfileStore.
 */
object VaultStore {
    const val STATUS_NEW = "new"
    const val STATUS_META = "meta"
    const val STATUS_IG_CREATED = "ig_created"
    const val STATUS_DONE = "done"

    val STATUS_KEYS: List<String> = listOf(STATUS_NEW, STATUS_META, STATUS_IG_CREATED, STATUS_DONE)

    fun statusLabel(key: String): String {
        return when (key) {
            STATUS_META -> "Meta login হয়েছে"
            STATUS_IG_CREATED -> "IG তৈরি হয়েছে"
            STATUS_DONE -> "সম্পন্ন"
            else -> "নতুন"
        }
    }

    private const val PREFS = "igvault_profiles"
    private const val KEY_PROFILES = "profiles_json"
    private const val KEY_WARNED_NO_MULTI = "warned_no_multi_profile"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun load(context: Context): MutableList<VaultProfile> {
        val raw = prefs(context).getString(KEY_PROFILES, null) ?: return mutableListOf()
        val result = mutableListOf<VaultProfile>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i)
                if (item != null) result.add(VaultProfile.fromJson(item))
            }
        } catch (e: Exception) {
            // Corrupt data must never crash the app; start from an empty list.
            return mutableListOf()
        }
        return result
    }

    fun save(context: Context, profiles: List<VaultProfile>) {
        val arr = JSONArray()
        for (p in profiles) arr.put(p.toJson())
        prefs(context).edit().putString(KEY_PROFILES, arr.toString()).apply()
    }

    fun find(context: Context, id: String): VaultProfile? {
        for (p in load(context)) {
            if (p.id == id) return p
        }
        return null
    }

    fun upsert(context: Context, profile: VaultProfile) {
        val list = load(context)
        var replaced = false
        for (i in list.indices) {
            if (list[i].id == profile.id) {
                list[i] = profile
                replaced = true
                break
            }
        }
        if (!replaced) list.add(profile)
        save(context, list)
    }

    fun remove(context: Context, id: String) {
        val list = load(context)
        val kept = mutableListOf<VaultProfile>()
        for (p in list) {
            if (p.id != id) kept.add(p)
        }
        save(context, kept)
    }

    fun newProfile(name: String, username: String, note: String): VaultProfile {
        val id = UUID.randomUUID().toString()
        val now = System.currentTimeMillis()
        return VaultProfile(
            id = id,
            webProfileName = VaultProfile.webNameFor(id),
            name = name,
            username = username,
            note = note,
            status = STATUS_NEW,
            pinned = false,
            createdAt = now,
            lastOpenedAt = 0L,
            sessionPresent = false
        )
    }

    fun sorted(profiles: List<VaultProfile>): List<VaultProfile> {
        return profiles.sortedWith(
            compareByDescending<VaultProfile> { it.pinned }
                .thenByDescending { it.lastOpenedAt }
                .thenByDescending { it.createdAt }
        )
    }

    fun multiProfileSupported(): Boolean {
        return try {
            WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)
        } catch (e: Exception) {
            false
        }
    }

    fun wasWarnedNoMulti(context: Context): Boolean {
        return prefs(context).getBoolean(KEY_WARNED_NO_MULTI, false)
    }

    fun markWarnedNoMulti(context: Context) {
        prefs(context).edit().putBoolean(KEY_WARNED_NO_MULTI, true).apply()
    }

    /**
     * Cookie manager for one profile, or the default one when this phone's
     * WebView has no multi-profile support. Must be called on the UI thread.
     */
    fun cookieManagerFor(profile: VaultProfile): CookieManager {
        if (multiProfileSupported()) {
            try {
                val webProfile = ProfileStore.getInstance().getOrCreateProfile(profile.webProfileName)
                return webProfile.cookieManager
            } catch (e: Exception) {
                // Fall through to the default cookie manager.
            }
        }
        return CookieManager.getInstance()
    }

    /**
     * Yes/no login check only. The cookie value itself is never returned,
     * shown, copied, or logged anywhere in this app.
     */
    fun hasIgSession(profile: VaultProfile): Boolean {
        return try {
            val cookie = cookieManagerFor(profile).getCookie("https://www.instagram.com/")
                ?: return false
            var present = false
            for (part in cookie.split(";")) {
                val trimmed = part.trim()
                if (trimmed.startsWith("sessionid=")) {
                    val value = trimmed.substring("sessionid=".length).trim()
                    if (value.isNotEmpty() && value != "\"\"") present = true
                }
            }
            present
        } catch (e: Exception) {
            false
        }
    }

    /** Refresh the cached login flag for every profile. UI thread only. */
    fun refreshAllSessions(context: Context): MutableList<VaultProfile> {
        val list = load(context)
        var changed = false
        for (p in list) {
            val now = hasIgSession(p)
            if (now != p.sessionPresent) {
                p.sessionPresent = now
                changed = true
            }
        }
        if (changed) save(context, list)
        return list
    }

    /** Delete this profile's WebView data store, when supported. UI thread only. */
    fun deleteWebProfile(profile: VaultProfile) {
        if (!multiProfileSupported()) return
        try {
            ProfileStore.getInstance().deleteProfile(profile.webProfileName)
        } catch (e: Exception) {
            // A living WebView may still hold it; deleting the record is enough.
        }
    }

    // ---------- Work queue ----------

    /**
     * Queue order: incomplete profiles only, oldest first (createdAt ascending).
     * Pin does NOT jump the queue, so the order stays predictable.
     */
    fun queue(profiles: List<VaultProfile>): List<VaultProfile> {
        return profiles
            .filter { it.status != STATUS_DONE }
            .sortedWith(compareBy<VaultProfile> { it.createdAt }.thenBy { it.id })
    }

    /** First incomplete profile, optionally excluding one id. */
    fun nextIncomplete(profiles: List<VaultProfile>, excludeId: String?): VaultProfile? {
        for (p in queue(profiles)) {
            if (p.id != excludeId) return p
        }
        return null
    }

    /**
     * The incomplete profile after [currentId] in queue order, wrapping to the
     * first incomplete one when current is last. Null when no other incomplete
     * profile exists.
     */
    fun skipTarget(profiles: List<VaultProfile>, currentId: String): VaultProfile? {
        val q = queue(profiles)
        if (q.isEmpty()) return null
        var index = -1
        for (i in q.indices) {
            if (q[i].id == currentId) {
                index = i
                break
            }
        }
        if (index < 0) {
            // Current profile is already done (not in queue): start from the top.
            return nextIncomplete(profiles, currentId)
        }
        if (q.size == 1) return null
        return q[(index + 1) % q.size]
    }

    // ---------- Bulk import (name / username / note only) ----------

    data class BulkCandidate(val name: String, val username: String, val note: String)

    data class BulkParseResult(
        val candidates: List<BulkCandidate>,
        val skippedDuplicate: Int,
        val skippedBlank: Int,
        val extraColumnLines: Int
    )

    private fun splitCsvLine(line: String): List<String> {
        val fields = mutableListOf<String>()
        val current = StringBuilder()
        var inQuotes = false
        var i = 0
        while (i < line.length) {
            val c = line[i]
            if (inQuotes) {
                if (c == '"') {
                    if (i + 1 < line.length && line[i + 1] == '"') {
                        current.append('"')
                        i++
                    } else {
                        inQuotes = false
                    }
                } else {
                    current.append(c)
                }
            } else {
                when (c) {
                    '"' -> inQuotes = true
                    ',' -> {
                        fields.add(current.toString())
                        current.setLength(0)
                    }
                    else -> current.append(c)
                }
            }
            i++
        }
        fields.add(current.toString())
        return fields
    }

    private fun splitLine(line: String): List<String> {
        return when {
            line.contains('\t') -> line.split('\t')
            line.contains('|') -> line.split('|')
            line.contains(',') -> splitCsvLine(line)
            else -> listOf(line)
        }
    }

    private fun isHeaderLine(columns: List<String>): Boolean {
        for (col in columns) {
            val v = col.trim().lowercase()
            if (v == "name" || v == "username" || v == "নাম" || v == "ইউজারনেম") return true
        }
        return false
    }

    /**
     * Parse bulk text: one profile per line, columns name | username | note,
     * separated by tab, comma, or "|". Only the first 3 columns are ever kept;
     * extra columns are dropped and counted, never stored. Duplicates (same
     * non-empty username, or same name+username pair, against existing profiles
     * and within the batch) are skipped and counted.
     */
    fun parseBulk(text: String, existing: List<VaultProfile>): BulkParseResult {
        val clean = text.removePrefix("\uFEFF")
        val existingUsernames = mutableSetOf<String>()
        val existingPairs = mutableSetOf<String>()
        for (p in existing) {
            val u = p.username.trim().removePrefix("@").lowercase()
            if (u.isNotEmpty()) existingUsernames.add(u)
            existingPairs.add(p.name.trim().lowercase() + "\u0000" + u)
        }

        val candidates = mutableListOf<BulkCandidate>()
        var skippedDuplicate = 0
        var skippedBlank = 0
        var extraColumnLines = 0
        var firstContentLine = true

        for (rawLine in clean.lines()) {
            val line = rawLine.trim()
            if (line.isEmpty()) {
                skippedBlank++
                continue
            }
            val columns = splitLine(line).map { it.trim().trim('"').trim() }
            if (firstContentLine && isHeaderLine(columns)) {
                firstContentLine = false
                continue
            }
            firstContentLine = false
            if (columns.size > 3) extraColumnLines++
            val name = columns.getOrElse(0) { "" }
            val username = columns.getOrElse(1) { "" }.removePrefix("@").trim()
            val note = columns.getOrElse(2) { "" }
            if (name.isEmpty()) {
                skippedBlank++
                continue
            }
            val uKey = username.lowercase()
            val pairKey = name.lowercase() + "\u0000" + uKey
            if ((uKey.isNotEmpty() && existingUsernames.contains(uKey)) ||
                existingPairs.contains(pairKey)
            ) {
                skippedDuplicate++
                continue
            }
            candidates.add(BulkCandidate(name, username, note))
            if (uKey.isNotEmpty()) existingUsernames.add(uKey)
            existingPairs.add(pairKey)
        }
        return BulkParseResult(candidates, skippedDuplicate, skippedBlank, extraColumnLines)
    }

    /**
     * Turn parsed candidates into profiles. createdAt is base + index so the
     * queue order exactly matches the imported list order.
     */
    fun bulkToProfiles(candidates: List<BulkCandidate>): List<VaultProfile> {
        val base = System.currentTimeMillis()
        val result = mutableListOf<VaultProfile>()
        for ((index, c) in candidates.withIndex()) {
            val p = newProfile(c.name, c.username, c.note)
            p.createdAt = base + index
            result.add(p)
        }
        return result
    }

    // ---------- Report ----------

    fun formatDate(millis: Long): String {
        if (millis <= 0L) return ""
        return SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).format(Date(millis))
    }

    private fun csvField(value: String): String {
        val needsQuote = value.contains(',') || value.contains('"') ||
            value.contains('\n') || value.contains('\r')
        if (!needsQuote) return value
        return "\"" + value.replace("\"", "\"\"") + "\""
    }

    /** Report rows in creation order. Username/status/login-flag only. */
    fun reportCsv(profiles: List<VaultProfile>): String {
        val ordered = profiles.sortedWith(
            compareBy<VaultProfile> { it.createdAt }.thenBy { it.id }
        )
        val sb = StringBuilder()
        sb.append("নাম,Username,Status,Login আছে/নেই,তৈরি তারিখ,শেষ খোলা,Note\n")
        for (p in ordered) {
            val row = listOf(
                p.name,
                if (p.username.isEmpty()) "" else "@" + p.username,
                statusLabel(p.status),
                if (p.sessionPresent) "Login আছে" else "Login নেই",
                formatDate(p.createdAt),
                formatDate(p.lastOpenedAt),
                p.note
            )
            sb.append(row.joinToString(",") { csvField(it) })
            sb.append("\n")
        }
        return sb.toString()
    }

    /** Plain-text report for pasting into a Sheet or Telegram. */
    fun reportText(profiles: List<VaultProfile>): String {
        val ordered = profiles.sortedWith(
            compareBy<VaultProfile> { it.createdAt }.thenBy { it.id }
        )
        val sb = StringBuilder()
        var done = 0
        for (p in ordered) {
            if (p.status == STATUS_DONE) done++
        }
        sb.append("IG Vault report — সম্পন্ন ").append(done)
            .append(" / মোট ").append(ordered.size).append("\n")
        for (p in ordered) {
            sb.append(p.name)
            if (p.username.isNotEmpty()) sb.append(" | @").append(p.username)
            sb.append(" | ").append(statusLabel(p.status))
            sb.append(" | ").append(if (p.sessionPresent) "Login আছে" else "Login নেই")
            sb.append("\n")
        }
        return sb.toString().trimEnd()
    }

    /** Export text: names/usernames/notes/status/pin only. No cookies, no passwords. */
    fun exportJson(profiles: List<VaultProfile>): String {
        val root = JSONObject()
        root.put("app", "IG Vault")
        root.put("exportedAt", System.currentTimeMillis())
        val arr = JSONArray()
        for (p in profiles) {
            val o = JSONObject()
            o.put("name", p.name)
            o.put("username", p.username)
            o.put("note", p.note)
            o.put("status", p.status)
            o.put("pinned", p.pinned)
            o.put("createdAt", p.createdAt)
            arr.put(o)
        }
        root.put("profiles", arr)
        return root.toString(2)
    }

    /**
     * Parse an exported file into brand-new profiles (new IDs, fresh WebView
     * profiles). Returns null when the text is not a valid export.
     */
    fun parseImport(text: String): List<VaultProfile>? {
        return try {
            val trimmed = text.trim()
            val arr: JSONArray = if (trimmed.startsWith("[")) {
                JSONArray(trimmed)
            } else {
                val root = JSONObject(trimmed)
                root.optJSONArray("profiles") ?: return null
            }
            val result = mutableListOf<VaultProfile>()
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val name = item.optString("name", "").trim()
                if (name.isEmpty()) continue
                val p = newProfile(
                    name = name,
                    username = item.optString("username", ""),
                    note = item.optString("note", "")
                )
                val status = item.optString("status", STATUS_NEW)
                if (STATUS_KEYS.contains(status)) p.status = status
                p.pinned = item.optBoolean("pinned", false)
                result.add(p)
            }
            result
        } catch (e: Exception) {
            null
        }
    }
}
