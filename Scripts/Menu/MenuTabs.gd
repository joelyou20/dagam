class_name MenuTabs

enum Tab {
	UNSET,
	PARTY,
	PARTYMEMBER,
	EQUIPMENT,
	SKILLS,
	INVENTORY,
	FORMATION,
	OPTIONS,
	HEX,
	ADVENTURE,
	JOURNAL,
	COLLECTION,
}

static func compact_tab(tab: Tab) -> Tab:
	if tab in [Tab.COLLECTION, Tab.HEX, Tab.EQUIPMENT, Tab.SKILLS, Tab.FORMATION]:
		return Tab.COLLECTION

	if tab in [Tab.JOURNAL, Tab.PARTYMEMBER]:
		return Tab.JOURNAL

	if tab == Tab.OPTIONS:
		return Tab.OPTIONS

	return Tab.COLLECTION
