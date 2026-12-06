//
//  SettingsView.swift
//  DiskInventoryY
//
//  Application settings/preferences
//

import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            AboutTab()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 450, height: 300)
    }
}

struct GeneralSettingsTab: View {
    @AppStorage("showPhysicalSize") private var showPhysicalSize = false
    @AppStorage("showPackageContents") private var showPackageContents = false
    @AppStorage("showFreeSpace") private var showFreeSpace = true
    @AppStorage("showOtherSpace") private var showOtherSpace = true
    @AppStorage("useParallelScanning") private var useParallelScanning = true

    var body: some View {
        Form {
            Section("File Sizes") {
                Toggle("Show physical file size (disk space used)", isOn: $showPhysicalSize)
                    .help("Show the actual disk space used instead of logical file size")
            }

            Section("Packages & Bundles") {
                Toggle("Show package contents", isOn: $showPackageContents)
                    .help("Display contents of application bundles and packages")            }

            Section("Volume Display") {
                Toggle("Show free space", isOn: $showFreeSpace)
                    .help("Display free space on the volume in the treemap")

                Toggle("Show other space", isOn: $showOtherSpace)
                    .help("Display space used by other files on the volume")
            }

            Section("Scanning") {
                Toggle("Parallel scanning", isOn: $useParallelScanning)
                    .help("Scan directories in parallel for faster results. Disable for sequential scanning if you experience issues.")
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct AboutTab: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.pie.fill")
                .font(.system(size: 64))
                .foregroundStyle(.blue)

            Text("Disk Inventory Y")
                .font(.title)
                .fontWeight(.bold)

            Text("Version 2.0")
                .foregroundStyle(.secondary)

            Text("A disk usage visualization tool using treemaps")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Divider()

            Text("Originally by Tjark Derlien")
                .font(.caption)
                .foregroundStyle(.tertiary)

            Text("Swift rewrite - 2024")
                .font(.caption)
                .foregroundStyle(.tertiary)

            Link("GPL v3 License", destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!)
                .font(.caption)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    SettingsView()
}
