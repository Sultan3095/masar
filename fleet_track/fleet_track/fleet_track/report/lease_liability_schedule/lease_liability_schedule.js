frappe.query_reports["Lease Liability Schedule (IFRS 16)"] = {
	filters: [
		{ fieldname: "payment", label: __("Payment per Period"), fieldtype: "Currency", reqd: 1 },
		{ fieldname: "periods", label: __("Number of Payments"), fieldtype: "Int", reqd: 1 },
		{ fieldname: "payments_per_year", label: __("Payments per Year"), fieldtype: "Select", options: "12\n4\n2\n1", default: "12", reqd: 1 },
		{ fieldname: "annual_rate", label: __("Annual Discount Rate % (IBR or implicit rate)"), fieldtype: "Float", reqd: 1 },
		{ fieldname: "timing", label: __("Payment Timing"), fieldtype: "Select", options: "End of period\nStart of period", default: "End of period" },
		{ fieldname: "start_date", label: __("Commencement Date"), fieldtype: "Date", reqd: 1 },
		{ fieldname: "initial_direct_costs", label: __("Initial Direct Costs"), fieldtype: "Currency", default: 0 },
		{ fieldname: "incentives", label: __("Lease Incentives Received"), fieldtype: "Currency", default: 0 },
	],
};
