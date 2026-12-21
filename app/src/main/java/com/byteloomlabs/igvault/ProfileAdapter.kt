package com.byteloomlabs.igvault

import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.ImageButton
import android.widget.TextView
import androidx.recyclerview.widget.RecyclerView
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class ProfileAdapter(
    private val onOpen: (VaultProfile) -> Unit,
    private val onMore: (VaultProfile, View) -> Unit
) : RecyclerView.Adapter<ProfileAdapter.Holder>() {

    private var items: List<VaultProfile> = emptyList()

    fun submit(list: List<VaultProfile>) {
        items = list
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): Holder {
        val view = LayoutInflater.from(parent.context)
            .inflate(R.layout.item_profile, parent, false)
        return Holder(view)
    }

    override fun onBindViewHolder(holder: Holder, position: Int) {
        val profile = items[position]
        holder.tvName.text = (if (profile.pinned) "📌 " else "") + profile.name
        holder.tvUsername.text =
            if (profile.username.isBlank()) "username দেওয়া হয়নি" else "@" + profile.username
        val loginText = if (profile.sessionPresent) "Login আছে" else "Login নেই"
        holder.tvStatusLine.text =
            "Status: " + VaultStore.statusLabel(profile.status) + "   •   " + loginText
        if (profile.note.isBlank()) {
            holder.tvNote.visibility = View.GONE
        } else {
            holder.tvNote.visibility = View.VISIBLE
            holder.tvNote.text = profile.note
        }
        holder.tvLastOpened.text = if (profile.lastOpenedAt > 0L) {
            val fmt = SimpleDateFormat("dd MMM yyyy, hh:mm a", Locale.US)
            "শেষ খোলা: " + fmt.format(Date(profile.lastOpenedAt))
        } else {
            "এখনো খোলা হয়নি"
        }
        holder.itemView.setOnClickListener { onOpen(profile) }
        holder.btnMore.setOnClickListener { onMore(profile, it) }
    }

    override fun getItemCount(): Int = items.size

    class Holder(view: View) : RecyclerView.ViewHolder(view) {
        val tvName: TextView = view.findViewById(R.id.tvName)
        val tvUsername: TextView = view.findViewById(R.id.tvUsername)
        val tvStatusLine: TextView = view.findViewById(R.id.tvStatusLine)
        val tvNote: TextView = view.findViewById(R.id.tvNote)
        val tvLastOpened: TextView = view.findViewById(R.id.tvLastOpened)
        val btnMore: ImageButton = view.findViewById(R.id.btnMore)
    }
}
