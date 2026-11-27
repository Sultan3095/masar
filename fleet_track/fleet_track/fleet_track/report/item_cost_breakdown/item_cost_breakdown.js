frappe.query_reports["Item Cost Breakdown"] = {
	filters: [
		{ fieldname: "company", label: __("Company"), fieldtype: "Link", options: "Company", default: frappe.defaults.get_user_default("Company"), reqd: 1 },
		{ fieldname: "from_date", label: __("From Date"), fieldtype: "Date", default: frappe.datetime.month_start(), reqd: 1 },
		{ fieldname: "to_date", label: __("To Date"), fieldtype: "Date", default: frappe.datetime.get_today(), reqd: 1 },
		{ fieldname: "cost_basis", label: __("Cost Basis"), fieldtype: "Select", options: "COGS\nPurchase Cost", default: "COGS" },
		{ fieldname: "cost_center", label: __("Cost Center"), fieldtype: "Link", options: "Cost Center" },
		{ fieldname: "project", label: __("Project"), fieldtype: "Link", options: "Project" },
		{ fieldname: "dimension", label: __("Accounting Dimension"), fieldtype: "Link", options: "Accounting Dimension" },
		{ fieldname: "dimension_value", label: __("Dimension Value"), fieldtype: "Data" },
		{ fieldname: "group_by", label: __("Group By"), fieldtype: "Select", options: "Item\nCost Center\nProject\nAccounting Dimension\nItem & Cost Center", default: "Item" },
	],
};
