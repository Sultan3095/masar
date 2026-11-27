frappe.ui.form.on("Sales Invoice", {
	refresh(frm) {
		if (frm.is_new() || frm.doc.docstatus !== 1) return;
		frappe.call({
			method: "fleet_track.fleet_track.api.invoice_trace",
			args: { invoice: frm.doc.name },
		}).then((r) => {
			const t = r.message;
			if (!t) return;
			const e = frappe.utils.escape_html;
			const link = (dt, n) => `<a href="/app/${frappe.router.slug(dt)}/${encodeURIComponent(n)}">${e(n)}</a>`;
			const money = (v) => format_currency(v, frm.doc.currency);
			let h = `<div class="form-message blue" style="margin:8px 0"><b>${__("Masar trace")}</b><br>`;
			h += `${__("Payments")}: ` + (t.payments.length ? t.payments.map((p) => `${link("Payment Entry", p.name)} (${money(p.allocated_amount)})`).join(", ") : __("none")) + "<br>";
			if (t.credit_notes.length) h += `${__("Credit notes")}: ` + t.credit_notes.map((c) => `${link("Sales Invoice", c.name)} (${money(c.base_grand_total)})`).join(", ") + "<br>";
			h += `${__("Outstanding")}: ${money(frm.doc.outstanding_amount)}<br>`;
			if (t.deliveries.length) {
				h += `${__("Deliveries")}:<ul style="margin:4px 0 0">`;
				t.deliveries.forEach((d) => {
					h += `<li>${link("Delivery Note", d.delivery_note)}: ` + (d.proofs.length ? d.proofs.map((p) =>
						`${e(p.status)} ${__("by")} ${link("Driver", p.driver)} ${e(p.driver_name || "")}` +
						(p.cash_collected ? `, ${__("cash")} ${money(p.cash_collected)}` : "") +
						(p.failure_reason ? `, ${e(p.failure_reason)}` : "") +
						(p.payment_entry ? `, ${link("Payment Entry", p.payment_entry)}` : "") +
						(p.photo ? `, <a href="${e(p.photo)}" target="_blank">${__("photo")}</a>` : "") +
						(p.signature ? `, <a href="${e(p.signature)}" target="_blank">${__("signature")}</a>` : "")).join("; ")
						: __("no driver proof yet")) + "</li>";
				});
				h += "</ul>";
			} else {
				h += `${__("Deliveries")}: ${__("no delivery note linked")}<br>`;
			}
			h += "</div>";
			frm.dashboard.add_section(h, __("Masar"));
			// the dashboard strip stays collapsed unless it is told it has content
			if (frm.dashboard.show) frm.dashboard.show();
			if (frm.dashboard.toggle_visibility) frm.dashboard.toggle_visibility(true);
		});
	},
});
