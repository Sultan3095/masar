frappe.query_reports["Overdue Debts"] = {
	filters: [
		{ fieldname: "company", label: __("Company"), fieldtype: "Link", options: "Company", default: frappe.defaults.get_user_default("Company"), reqd: 1 },
		{ fieldname: "as_of", label: __("As of"), fieldtype: "Date", default: frappe.datetime.get_today(), reqd: 1 },
		{ fieldname: "customer", label: __("Customer"), fieldtype: "Link", options: "Customer" },
		{ fieldname: "group_by", label: __("Group By"), fieldtype: "Select", options: "Invoice\nCustomer", default: "Invoice" },
		{ fieldname: "min_days", label: __("Late by at least (days)"), fieldtype: "Int", default: 1 },
	],
};
