/*
 *   SPDX-FileCopyrightText: 2026 Raphaël Perrin
 *
 *   SPDX-License-Identifier: LGPL-2.0-or-later
 */

pragma Singleton

import QtQml
import org.kde.discover as Discover

/*
 * The root categories, split between applications (tiles of the Explore
 * page) and add-ons (tiles of the Plasma page).
 */
QtObject {
    // The add-ons root categories are created by the KNS backend with these exact names
    readonly property string plasmaAddonsName: i18nd("libdiscover", "Plasma Addons")
    readonly property string applicationAddonsName: i18nd("libdiscover", "Application Addons")

    readonly property var split: {
        const applications = [];
        const customization = [];
        for (const ptr of Discover.CategoryModel.rootCategories) {
            const category = Discover.CategoryModel.get(ptr);
            if (!category) {
                continue;
            }
            if (category.name === plasmaAddonsName) {
                // One tile per kind of Plasma add-on (widgets, wallpapers…)
                const kinds = category.subcategories;
                if (kinds.length > 0) {
                    customization.push(...kinds);
                } else {
                    customization.push(ptr);
                }
            } else if (category.name === applicationAddonsName) {
                customization.push(ptr);
            } else {
                applications.push(ptr);
            }
        }
        return { applications, customization };
    }
    readonly property var applications: split.applications
    readonly property var customization: split.customization
}
