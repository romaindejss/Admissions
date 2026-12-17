// Admissions pour Mac : une fenêtre qui ouvre l'application en ligne.
// Le site est rechargé à chaque ouverture : les mises à jour arrivent toutes seules.
import Cocoa
import WebKit

let adresse = URL(string: "https://romaindejss.github.io/Admissions/")!
let hoteAutorise = "romaindejss.github.io"

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate,
                 WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKScriptMessageHandler {
    var fenetre: NSWindow!
    var web: WKWebView!

    // MARK: démarrage
    func applicationDidFinishLaunching(_ n: Notification) {
        construireMenu()

        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()          // garde la connexion et les données locales
        cfg.applicationNameForUserAgent = "Version/17.0 Safari/605.1.15 AdmissionsMac"
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        if #available(macOS 12.3, *) { cfg.preferences.isElementFullscreenEnabled = true }

        // window.print() n'existe pas dans une fenêtre d'app : on le redirige vers l'impression du Mac
        let uc = WKUserContentController()
        uc.addUserScript(WKUserScript(
            source: "window.print=function(){try{window.webkit.messageHandlers.imprimer.postMessage(1)}catch(e){}};",
            injectionTime: .atDocumentStart, forMainFrameOnly: false))
        uc.add(self, name: "imprimer")
        cfg.userContentController = uc

        web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsMagnification = true
        if #available(macOS 13.3, *) { web.isInspectable = true }

        fenetre = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 840),
                           styleMask: [.titled, .closable, .miniaturizable, .resizable],
                           backing: .buffered, defer: false)
        fenetre.title = "Admissions"
        fenetre.minSize = NSSize(width: 480, height: 400)
        fenetre.center()
        fenetre.setFrameAutosaveName("FenetreAdmissions")
        fenetre.contentView = web
        fenetre.delegate = self
        fenetre.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // On vide seulement le cache des pages (jamais les données ni la connexion), puis on charge.
        WKWebsiteDataStore.default().removeData(
            ofTypes: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache],
            modifiedSince: .distantPast) { [weak self] in
                self?.web.load(URLRequest(url: adresse, cachePolicy: .reloadIgnoringLocalCacheData))
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    // MARK: menus (indispensables pour Cmd+C / Cmd+V)
    func construireMenu() {
        let barre = NSMenu()
        func sousMenu(_ titre: String, _ items: [NSMenuItem]) {
            let m = NSMenu(title: titre); items.forEach { m.addItem($0) }
            let i = NSMenuItem(); i.submenu = m; barre.addItem(i)
        }
        func item(_ t: String, _ a: Selector?, _ k: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: k); i.keyEquivalentModifierMask = mods; return i
        }
        sousMenu("Admissions", [
            item("À propos d'Admissions", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
            .separator(),
            item("Masquer Admissions", #selector(NSApplication.hide(_:)), "h"),
            item("Masquer les autres", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            .separator(),
            item("Quitter Admissions", #selector(NSApplication.terminate(_:)), "q"),
        ])
        sousMenu("Fichier", [
            item("Imprimer…", #selector(imprimer), "p"),
            item("Ouvrir dans le navigateur", #selector(ouvrirNavigateur), ""),
            .separator(),
            item("Fermer", #selector(NSWindow.performClose(_:)), "w"),
        ])
        sousMenu("Édition", [
            item("Annuler", Selector(("undo:")), "z"),
            item("Rétablir", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item("Couper", #selector(NSText.cut(_:)), "x"),
            item("Copier", #selector(NSText.copy(_:)), "c"),
            item("Coller", #selector(NSText.paste(_:)), "v"),
            item("Tout sélectionner", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            item("Démarrer la dictée…", Selector(("startDictation:")), ""),
        ])
        sousMenu("Présentation", [
            item("Recharger", #selector(recharger), "r"),
            item("Recharger la dernière version", #selector(rechargerTout), "r", [.command, .shift]),
            .separator(),
            item("Agrandir le texte", #selector(zoomPlus), "+"),
            item("Réduire le texte", #selector(zoomMoins), "-"),
            item("Taille réelle", #selector(zoomNormal), "0"),
            .separator(),
            item("Plein écran", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        sousMenu("Fenêtre", [
            item("Réduire", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoom", #selector(NSWindow.performZoom(_:)), ""),
        ])
        NSApp.mainMenu = barre
    }

    @objc func recharger() { web.reload() }
    @objc func rechargerTout() {
        WKWebsiteDataStore.default().removeData(
            ofTypes: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache],
            modifiedSince: .distantPast) { [weak self] in self?.web.reloadFromOrigin() }
    }
    @objc func zoomPlus() { web.pageZoom = min(web.pageZoom + 0.1, 3) }
    @objc func zoomMoins() { web.pageZoom = max(web.pageZoom - 0.1, 0.5) }
    @objc func zoomNormal() { web.pageZoom = 1 }
    @objc func ouvrirNavigateur() { NSWorkspace.shared.open(web.url ?? adresse) }

    @objc func imprimer() {
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.topMargin = 24; info.bottomMargin = 24; info.leftMargin = 24; info.rightMargin = 24
        let op = web.printOperation(with: info)
        op.view?.frame = web.bounds
        op.runModal(for: fenetre, delegate: nil, didRun: nil, contextInfo: nil)
    }

    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        if m.name == "imprimer" { DispatchQueue.main.async { self.imprimer() } }
    }

    // MARK: navigation : l'appli reste dans la fenêtre, les autres sites vont dans le navigateur
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if a.shouldPerformDownload { decisionHandler(.download); return }
        guard let url = a.request.url, let sch = url.scheme?.lowercased() else { decisionHandler(.allow); return }
        if sch == "mailto" || sch == "tel" { NSWorkspace.shared.open(url); decisionHandler(.cancel); return }
        let principal = a.targetFrame?.isMainFrame ?? true
        if principal && (sch == "http" || sch == "https") && url.host != hoteAutorise {
            NSWorkspace.shared.open(url); decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }

    func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if !r.canShowMIMEType { decisionHandler(.download); return }
        if let h = r.response as? HTTPURLResponse,
           let cd = h.value(forHTTPHeaderField: "Content-Disposition"), cd.lowercased().hasPrefix("attachment") {
            decisionHandler(.download); return
        }
        decisionHandler(.allow)
    }

    func webView(_ w: WKWebView, navigationAction a: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self }
    func webView(_ w: WKWebView, navigationResponse r: WKNavigationResponse, didBecome d: WKDownload) { d.delegate = self }

    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) {
        let ns = e as NSError
        if ns.code == NSURLErrorCancelled || ns.domain == "WebKitErrorDomain" { return }
        let html = """
        <html><body style="font-family:-apple-system;padding:60px;color:#0f2747">
        <h2>Pas de connexion à Internet</h2>
        <p>L'application Admissions n'a pas pu être chargée. Vérifiez le Wi-Fi puis choisissez
        <b>Présentation &gt; Recharger</b> (Cmd+R).</p></body></html>
        """
        w.loadHTMLString(html, baseURL: nil)
    }

    // fenêtres ouvertes par le site (target=_blank, window.open)
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration,
                 for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let url = a.request.url {
            if url.host == hoteAutorise || url.scheme == "blob" { w.load(a.request) }
            else if url.scheme == "http" || url.scheme == "https" { NSWorkspace.shared.open(url) }
        }
        return nil
    }

    // MARK: téléchargements (export Parcoursup, sauvegardes, PDF) → dossier Téléchargements
    func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename nom: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let dossier = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let base = (nom as NSString).deletingPathExtension, ext = (nom as NSString).pathExtension
        var dest = dossier.appendingPathComponent(nom), i = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = dossier.appendingPathComponent(ext.isEmpty ? "\(base) (\(i))" : "\(base) (\(i)).\(ext)"); i += 1
        }
        completionHandler(dest)
    }
    func downloadDidFinish(_ d: WKDownload) {
        let dossier = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        DistributedNotificationCenter.default().post(name: .init("com.apple.DownloadFileFinished"),
                                                     object: dossier.path)
        NSApp.requestUserAttention(.informationalRequest)
    }
    func download(_ d: WKDownload, didFailWithError e: Error, resumeData: Data?) {
        let a = NSAlert(); a.messageText = "Le téléchargement a échoué"; a.informativeText = e.localizedDescription
        a.beginSheetModal(for: fenetre)
    }

    // MARK: choix de fichiers (import Parcoursup, photos, sauvegardes)
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = p.allowsMultipleSelection
        panel.canChooseDirectories = p.allowsDirectories
        panel.canChooseFiles = true
        panel.beginSheetModal(for: fenetre) { r in completionHandler(r == .OK ? panel.urls : nil) }
    }

    // MARK: micro (dictée) : autorisé pour l'appli Admissions seulement
    @available(macOS 12.0, *)
    func webView(_ w: WKWebView, requestMediaCapturePermissionFor o: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(o.host == hoteAutorise ? .grant : .prompt)
    }

    // MARK: alert / confirm / prompt du site
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = "Admissions"; a.informativeText = m; a.addButton(withTitle: "OK")
        a.beginSheetModal(for: fenetre) { _ in completionHandler() }
    }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = "Admissions"; a.informativeText = m
        a.addButton(withTitle: "OK"); a.addButton(withTitle: "Annuler")
        a.beginSheetModal(for: fenetre) { r in completionHandler(r == .alertFirstButtonReturn) }
    }
    func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt m: String, defaultText t: String?,
                 initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let a = NSAlert(); a.messageText = "Admissions"; a.informativeText = m
        a.addButton(withTitle: "OK"); a.addButton(withTitle: "Annuler")
        let champ = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24)); champ.stringValue = t ?? ""
        a.accessoryView = champ
        a.beginSheetModal(for: fenetre) { r in completionHandler(r == .alertFirstButtonReturn ? champ.stringValue : nil) }
        a.window.initialFirstResponder = champ
    }
}

let app = NSApplication.shared
let delegue = App()
app.delegate = delegue
app.setActivationPolicy(.regular)
app.run()
