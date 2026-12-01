import UIKit
import ObjectiveC.runtime

struct AppItem {
    let name: String
    let bundleID: String
    let icon: UIImage?
}

final class DrawerViewController: UITableViewController, UISearchResultsUpdating {
    private var allApps: [AppItem] = []
    private var filteredApps: [AppItem] = []
    private let searchController = UISearchController(searchResultsController: nil)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Apps"
        view.backgroundColor = .systemBackground
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Caută aplicații..."
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        loadApps()
    }

    private func loadApps() {
        var found: [AppItem] = []
        let fm = FileManager.default
        let roots = ["/Applications", "/var/containers/Bundle/Application"]
        for root in roots {
            let rootURL = URL(fileURLWithPath: root)
            guard let en = fm.enumerator(at: rootURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for case let url as URL in en {
                guard url.pathExtension == "app" else { continue }
                en.skipDescendants()
                let plistURL = url.appendingPathComponent("Info.plist")
                guard let dict = NSDictionary(contentsOf: plistURL),
                      let bid = dict["CFBundleIdentifier"] as? String,
                      bid != "com.herolte.appdrawer" else { continue }
                let name = (dict["CFBundleDisplayName"] as? String)
                    ?? (dict["CFBundleName"] as? String)
                    ?? url.deletingPathExtension().lastPathComponent
                let icon = loadIcon(from: url)
                found.append(AppItem(name: name, bundleID: bid, icon: icon))
            }
        }
        allApps = found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        filteredApps = allApps
        tableView.reloadData()
    }

    private func loadIcon(from appURL: URL) -> UIImage? {
        guard let files = try? FileManager.default.contentsOfDirectory(at: appURL, includingPropertiesForKeys: nil) else { return nil }
        let icons = files.filter { $0.lastPathComponent.hasPrefix("AppIcon") && $0.pathExtension == "png" }
                         .sorted { $0.lastPathComponent.count > $1.lastPathComponent.count }
        for iconURL in icons {
            if let img = UIImage(contentsOfFile: iconURL.path) { return img }
        }
        return nil
    }

    func updateSearchResults(for sc: UISearchController) {
        let q = sc.searchBar.text ?? ""
        filteredApps = q.isEmpty ? allApps : allApps.filter { $0.name.localizedCaseInsensitiveContains(q) }
        tableView.reloadData()
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredApps.count
    }

    override func tableView(_ tv: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "c") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "c")
        let item = filteredApps[indexPath.row]
        cell.textLabel?.text = item.name
        cell.detailTextLabel?.text = item.bundleID
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.imageView?.image = item.icon ?? UIImage(systemName: "app.fill")
        cell.imageView?.layer.cornerRadius = 8
        cell.imageView?.clipsToBounds = true
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt indexPath: IndexPath) {
        tv.deselectRow(at: indexPath, animated: true)
        let bid = filteredApps[indexPath.row].bundleID
        guard let cls = objc_getClass("LSApplicationWorkspace") as? NSObject.Type,
              let ws = cls.perform(Selector(("defaultWorkspace")))?.takeUnretainedValue() else { return }
        _ = ws.perform(Selector(("openApplicationWithBundleID:")), with: bid)
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = UINavigationController(rootViewController: DrawerViewController())
        w.makeKeyAndVisible()
        window = w
        return true
    }
}
