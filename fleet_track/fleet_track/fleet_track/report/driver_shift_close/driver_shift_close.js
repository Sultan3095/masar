frappe.query_reports["Driver Shift Close"] = {
	filters: [
		{ fieldname: "from_date", label: __("From Date"), fieldtype: "Date", default: frappe.datetime.get_today(), reqd: 1 },
		{ fieldname: "to_date", label: __("To Date"), fieldtype: "Date", default: frappe.datetime.get_today(), reqd: 1 },
		{ fieldname: "shift", label: __("Shift"), fieldtype: "Link", options: "Driver Shift" },
		{ fieldname: "customer", label: __("Customer"), fieldtype: "Link", options: "Customer" },
		{ fieldname: "group_by", label: __("Group By"), fieldtype: "Select", options: "Shift & Customer\nShift\nDay\nDriver\nCustomer\nDriver & Customer\nDay & Driver", default: "Shift & Customer" },
		{ fieldname: "driver", label: __("Driver"), fieldtype: "Link", options: "Driver" },
	],
};
