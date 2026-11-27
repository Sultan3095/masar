frappe.query_reports["Customers and Suppliers"] = {
	filters: [
		{ fieldname: "company", label: __("Company"), fieldtype: "Link", options: "Company", default: frappe.defaults.get_user_default("Company"), reqd: 1 },
		{ fieldname: "party_type", label: __("Type"), fieldtype: "Select", options: "Customer\nSupplier", default: "Customer", reqd: 1 },
		{ fieldname: "to_date", label: __("As of"), fieldtype: "Date", default: frappe.datetime.get_today(), reqd: 1 },
		{ fieldname: "hide_zero", label: __("Hide zero balances"), fieldtype: "Check", default: 0 },
	],
};
