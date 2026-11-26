frappe.pages["masar-live-map"].on_page_load = function (wrapper) {
	const page = frappe.ui.make_app_page({ parent: wrapper, title: __("Masar Live Map"), single_column: true });
	$(page.body).html(`
		<div id="masar-kpis" style="display:flex;gap:12px;margin:8px 0;flex-wrap:wrap"></div>
		<div id="masar-map" style="height:560px;border-radius:12px"></div>
		<div id="masar-alerts" style="margin-top:12px"></div>`);
	const css = document.createElement("link");
	css.rel = "stylesheet"; css.href = "https://unpkg.com/leaflet@1.9.4/dist/leaflet.css";
	document.head.appendChild(css);
	const js = document.createElement("script");
	js.src = "https://unpkg.com/leaflet@1.9.4/dist/leaflet.js";
	js.onload = start;
	document.head.appendChild(js);

	function start() {
		const map = L.map("masar-map").setView([30.05, 31.3], 10);
		L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", { attribution: "&copy; OpenStreetMap" }).addTo(map);
		const markers = {};
		const colors = { moving: "#3ddc84", stopped: "#f5b83d", offline: "#ef5b5b" };
		const api = "fleet_track.fleet_track.api.";
		function refresh() {
			frappe.call(api + "live_positions").then((r) => {
				(r.message || []).forEach((d) => {
					const ic = L.divIcon({ className: "", html: `<div style="background:${colors[d.state]};width:16px;height:16px;border-radius:50%;border:2px solid #fff"></div>` });
					if (markers[d.driver]) markers[d.driver].setLatLng([d.latitude, d.longitude]).setIcon(ic);
					else markers[d.driver] = L.marker([d.latitude, d.longitude], { icon: ic }).addTo(map);
					markers[d.driver].bindTooltip(`${d.driver} (${d.state})`);
				});
			});
			frappe.call(api + "kpis").then((r) => {
				const k = r.message || {};
				$("#masar-kpis").html([
					[__("Active drivers"), `${k.drivers_active}/${k.drivers_total}`],
					[__("Delivered"), k.delivered], [__("Failed"), k.failed], [__("Cash collected"), k.cash_collected],
				].map(([a, b]) => `<div class="frappe-card" style="padding:12px 18px"><div class="text-muted">${a}</div><h3>${b}</h3></div>`).join(""));
			});
			frappe.call(api + "alerts").then((r) => {
				$("#masar-alerts").html((r.message || []).map((a) => `<div class="alert alert-warning">${frappe.utils.escape_html(a.driver)}: ${a.type} ${a.minutes} min</div>`).join(""));
			});
		}
		refresh();
		const t = setInterval(refresh, 15000);
		$(wrapper).on("hide", () => clearInterval(t));
	}
};
