// Admissions pour Mac : une fenêtre qui ouvre l'application en ligne.
// Le site est rechargé à chaque ouverture : les mises à jour arrivent toutes seules.
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>

static NSString *const kAdresse = @"https://romaindejss.github.io/Admissions/";
static NSString *const kHote = @"romaindejss.github.io";

@interface App : NSObject <NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKScriptMessageHandler>
@property (strong) NSWindow *fenetre;
@property (strong) WKWebView *web;
@end

@implementation App

- (NSMenuItem *)item:(NSString *)t action:(SEL)a key:(NSString *)k mods:(NSEventModifierFlags)m {
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:a keyEquivalent:k];
    i.keyEquivalentModifierMask = m; return i;
}
- (NSMenuItem *)item:(NSString *)t action:(SEL)a key:(NSString *)k {
    return [self item:t action:a key:k mods:NSEventModifierFlagCommand];
}
- (void)sousMenu:(NSString *)titre items:(NSArray *)items dans:(NSMenu *)barre {
    NSMenu *m = [[NSMenu alloc] initWithTitle:titre];
    for (NSMenuItem *i in items) [m addItem:i];
    NSMenuItem *h = [NSMenuItem new]; h.submenu = m; [barre addItem:h];
}

- (void)construireMenu {
    NSMenu *b = [NSMenu new];
    [self sousMenu:@"Admissions" items:@[
        [self item:@"À propos d'Admissions" action:@selector(orderFrontStandardAboutPanel:) key:@""],
        NSMenuItem.separatorItem,
        [self item:@"Masquer Admissions" action:@selector(hide:) key:@"h"],
        [self item:@"Masquer les autres" action:@selector(hideOtherApplications:) key:@"h" mods:NSEventModifierFlagCommand|NSEventModifierFlagOption],
        NSMenuItem.separatorItem,
        [self item:@"Quitter Admissions" action:@selector(terminate:) key:@"q"]] dans:b];
    [self sousMenu:@"Fichier" items:@[
        [self item:@"Imprimer…" action:@selector(imprimer) key:@"p"],
        [self item:@"Ouvrir dans le navigateur" action:@selector(ouvrirNavigateur) key:@""],
        NSMenuItem.separatorItem,
        [self item:@"Fermer" action:@selector(performClose:) key:@"w"]] dans:b];
    [self sousMenu:@"Édition" items:@[
        [self item:@"Annuler" action:NSSelectorFromString(@"undo:") key:@"z"],
        [self item:@"Rétablir" action:NSSelectorFromString(@"redo:") key:@"z" mods:NSEventModifierFlagCommand|NSEventModifierFlagShift],
        NSMenuItem.separatorItem,
        [self item:@"Couper" action:@selector(cut:) key:@"x"],
        [self item:@"Copier" action:@selector(copy:) key:@"c"],
        [self item:@"Coller" action:@selector(paste:) key:@"v"],
        [self item:@"Tout sélectionner" action:@selector(selectAll:) key:@"a"],
        NSMenuItem.separatorItem,
        [self item:@"Démarrer la dictée…" action:NSSelectorFromString(@"startDictation:") key:@""]] dans:b];
    [self sousMenu:@"Présentation" items:@[
        [self item:@"Recharger" action:@selector(recharger) key:@"r"],
        [self item:@"Recharger la dernière version" action:@selector(rechargerTout) key:@"r" mods:NSEventModifierFlagCommand|NSEventModifierFlagShift],
        NSMenuItem.separatorItem,
        [self item:@"Agrandir le texte" action:@selector(zoomPlus) key:@"+"],
        [self item:@"Réduire le texte" action:@selector(zoomMoins) key:@"-"],
        [self item:@"Taille réelle" action:@selector(zoomNormal) key:@"0"],
        NSMenuItem.separatorItem,
        [self item:@"Plein écran" action:@selector(toggleFullScreen:) key:@"f" mods:NSEventModifierFlagCommand|NSEventModifierFlagControl]] dans:b];
    NSMenu *fen = [[NSMenu alloc] initWithTitle:@"Fenêtre"];
    [fen addItem:[self item:@"Réduire" action:@selector(performMiniaturize:) key:@"m"]];
    [fen addItem:[self item:@"Zoom" action:@selector(performZoom:) key:@""]];
    NSMenuItem *hf = [NSMenuItem new]; hf.submenu = fen; [b addItem:hf];
    NSApp.mainMenu = b;
    NSApp.windowsMenu = fen;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    [self construireMenu];
    WKWebViewConfiguration *cfg = [WKWebViewConfiguration new];
    cfg.websiteDataStore = WKWebsiteDataStore.defaultDataStore;   // garde la connexion et les données locales
    cfg.applicationNameForUserAgent = @"Version/17.0 Safari/605.1.15 AdmissionsMac";
    cfg.preferences.javaScriptCanOpenWindowsAutomatically = YES;
    if ([cfg.preferences respondsToSelector:@selector(setElementFullscreenEnabled:)]) [cfg.preferences setValue:@YES forKey:@"elementFullscreenEnabled"];

    // window.print() ne fait rien dans une fenêtre d'app : on le redirige vers l'impression du Mac
    WKUserContentController *uc = [WKUserContentController new];
    [uc addUserScript:[[WKUserScript alloc] initWithSource:
        @"window.print=function(){try{window.webkit.messageHandlers.imprimer.postMessage(1)}catch(e){}};"
        injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO]];
    [uc addScriptMessageHandler:self name:@"imprimer"];
    cfg.userContentController = uc;

    self.web = [[WKWebView alloc] initWithFrame:NSZeroRect configuration:cfg];
    self.web.navigationDelegate = self;
    self.web.UIDelegate = self;
    self.web.allowsMagnification = YES;
    if ([self.web respondsToSelector:@selector(setInspectable:)]) [self.web setValue:@YES forKey:@"inspectable"];

    self.fenetre = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1280, 840)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable
        backing:NSBackingStoreBuffered defer:NO];
    self.fenetre.title = @"Admissions";
    self.fenetre.minSize = NSMakeSize(480, 400);
    self.fenetre.releasedWhenClosed = NO;
    [self.fenetre center];
    [self.fenetre setFrameAutosaveName:@"FenetreAdmissions"];
    self.fenetre.contentView = self.web;
    self.fenetre.delegate = self;
    [self.fenetre makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    // On vide seulement le cache des pages (jamais les données ni la connexion), puis on charge.
    [WKWebsiteDataStore.defaultDataStore removeDataOfTypes:[NSSet setWithArray:@[WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]]
        modifiedSince:NSDate.distantPast completionHandler:^{
            [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:kAdresse]
                cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:60]];
        }];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)s { return YES; }

- (void)recharger { [self.web reload]; }
- (void)rechargerTout {
    [WKWebsiteDataStore.defaultDataStore removeDataOfTypes:[NSSet setWithArray:@[WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]]
        modifiedSince:NSDate.distantPast completionHandler:^{
            if (!self.web.URL || [self.web.URL.scheme isEqualToString:@"about"])
                [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:kAdresse]]];
            else [self.web reloadFromOrigin];
        }];
}
- (void)zoomPlus { self.web.pageZoom = MIN(self.web.pageZoom + 0.1, 3); }
- (void)zoomMoins { self.web.pageZoom = MAX(self.web.pageZoom - 0.1, 0.5); }
- (void)zoomNormal { self.web.pageZoom = 1; }
- (void)ouvrirNavigateur { [NSWorkspace.sharedWorkspace openURL:self.web.URL ?: [NSURL URLWithString:kAdresse]]; }

- (void)imprimer {
    NSPrintInfo *info = [NSPrintInfo.sharedPrintInfo copy];
    info.horizontalPagination = NSPrintingPaginationModeFit;
    info.verticalPagination = NSPrintingPaginationModeAutomatic;
    info.topMargin = info.bottomMargin = info.leftMargin = info.rightMargin = 24;
    NSPrintOperation *op = [self.web printOperationWithPrintInfo:info];
    op.view.frame = self.web.bounds;
    [op runOperationModalForWindow:self.fenetre delegate:nil didRunSelector:nil contextInfo:nil];
}
- (void)userContentController:(WKUserContentController *)u didReceiveScriptMessage:(WKScriptMessage *)m {
    if ([m.name isEqualToString:@"imprimer"]) dispatch_async(dispatch_get_main_queue(), ^{ [self imprimer]; });
}

// --- navigation : l'appli reste dans la fenêtre, les autres sites partent dans le navigateur
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))d {
    if (a.shouldPerformDownload) { d(WKNavigationActionPolicyDownload); return; }
    NSURL *u = a.request.URL; NSString *s = u.scheme.lowercaseString;
    if ([s isEqualToString:@"mailto"] || [s isEqualToString:@"tel"]) { [NSWorkspace.sharedWorkspace openURL:u]; d(WKNavigationActionPolicyCancel); return; }
    BOOL principal = a.targetFrame ? a.targetFrame.isMainFrame : YES;
    if (principal && ([s isEqualToString:@"http"] || [s isEqualToString:@"https"]) && ![u.host isEqualToString:kHote]) {
        [NSWorkspace.sharedWorkspace openURL:u]; d(WKNavigationActionPolicyCancel); return;
    }
    d(WKNavigationActionPolicyAllow);
}
- (void)webView:(WKWebView *)w decidePolicyForNavigationResponse:(WKNavigationResponse *)r decisionHandler:(void (^)(WKNavigationResponsePolicy))d {
    if (!r.canShowMIMEType) { d(WKNavigationResponsePolicyDownload); return; }
    if ([r.response isKindOfClass:NSHTTPURLResponse.class]) {
        NSString *cd = [(NSHTTPURLResponse *)r.response valueForHTTPHeaderField:@"Content-Disposition"];
        if ([cd.lowercaseString hasPrefix:@"attachment"]) { d(WKNavigationResponsePolicyDownload); return; }
    }
    d(WKNavigationResponsePolicyAllow);
}
- (void)webView:(WKWebView *)w navigationAction:(WKNavigationAction *)a didBecomeDownload:(WKDownload *)dl { dl.delegate = self; }
- (void)webView:(WKWebView *)w navigationResponse:(WKNavigationResponse *)r didBecomeDownload:(WKDownload *)dl { dl.delegate = self; }

- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e {
    if (e.code == NSURLErrorCancelled || [e.domain isEqualToString:@"WebKitErrorDomain"]) return;
    [w loadHTMLString:@"<html><body style=\"font-family:-apple-system;padding:60px;color:#0f2747\">"
        "<h2>Pas de connexion à Internet</h2><p>L'application Admissions n'a pas pu être chargée. "
        "Vérifiez le Wi-Fi puis choisissez <b>Présentation &gt; Recharger la dernière version</b> (Cmd+Maj+R).</p></body></html>" baseURL:nil];
}

// fenêtres ouvertes par le site (target=_blank, window.open)
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f {
    NSURL *u = a.request.URL; NSString *s = u.scheme.lowercaseString;
    if ([u.host isEqualToString:kHote] || [s isEqualToString:@"blob"]) [w loadRequest:a.request];
    else if ([s isEqualToString:@"http"] || [s isEqualToString:@"https"]) [NSWorkspace.sharedWorkspace openURL:u];
    return nil;
}

// --- téléchargements (export Parcoursup, sauvegardes, PDF) → dossier Téléchargements
- (void)download:(WKDownload *)dl decideDestinationUsingResponse:(NSURLResponse *)r suggestedFilename:(NSString *)nom completionHandler:(void (^)(NSURL *))ch {
    NSURL *dossier = [NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject;
    if (nom.length == 0) nom = @"telechargement";
    NSString *base = nom.stringByDeletingPathExtension, *ext = nom.pathExtension;
    NSURL *dest = [dossier URLByAppendingPathComponent:nom]; int i = 2;
    while ([NSFileManager.defaultManager fileExistsAtPath:dest.path]) {
        NSString *n2 = ext.length ? [NSString stringWithFormat:@"%@ (%d).%@", base, i, ext] : [NSString stringWithFormat:@"%@ (%d)", base, i];
        dest = [dossier URLByAppendingPathComponent:n2]; i++;
    }
    ch(dest);
}
- (void)downloadDidFinish:(WKDownload *)dl {
    NSURL *dossier = [NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject;
    [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"com.apple.DownloadFileFinished" object:dossier.path];
    [NSApp requestUserAttention:NSInformationalRequest];
}
- (void)download:(WKDownload *)dl didFailWithError:(NSError *)e resumeData:(NSData *)rd {
    NSAlert *a = [NSAlert new]; a.messageText = @"Le téléchargement a échoué"; a.informativeText = e.localizedDescription;
    [a beginSheetModalForWindow:self.fenetre completionHandler:nil];
}

// --- choix de fichiers (import Parcoursup, photos, sauvegardes)
- (void)webView:(WKWebView *)w runOpenPanelWithParameters:(WKOpenPanelParameters *)p initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSArray<NSURL *> *))ch {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.allowsMultipleSelection = p.allowsMultipleSelection;
    panel.canChooseDirectories = p.allowsDirectories;
    panel.canChooseFiles = YES;
    [panel beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { ch(r == NSModalResponseOK ? panel.URLs : nil); }];
}

// --- micro (dictée) : accordé à l'appli Admissions seulement
- (void)webView:(WKWebView *)w requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)o initiatedByFrame:(WKFrameInfo *)f type:(WKMediaCaptureType)t decisionHandler:(void (^)(WKPermissionDecision))d API_AVAILABLE(macos(12.0)) {
    d([o.host isEqualToString:kHote] ? WKPermissionDecisionGrant : WKPermissionDecisionPrompt);
}

// --- alert / confirm / prompt du site
- (void)webView:(WKWebView *)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(void))ch {
    NSAlert *a = [NSAlert new]; a.messageText = @"Admissions"; a.informativeText = m; [a addButtonWithTitle:@"OK"];
    [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { ch(); }];
}
- (void)webView:(WKWebView *)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(BOOL))ch {
    NSAlert *a = [NSAlert new]; a.messageText = @"Admissions"; a.informativeText = m;
    [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"];
    [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { ch(r == NSAlertFirstButtonReturn); }];
}
- (void)webView:(WKWebView *)w runJavaScriptTextInputPanelWithPrompt:(NSString *)m defaultText:(NSString *)t initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSString *))ch {
    NSAlert *a = [NSAlert new]; a.messageText = @"Admissions"; a.informativeText = m;
    [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"];
    NSTextField *champ = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 300, 24)]; champ.stringValue = t ?: @"";
    a.accessoryView = champ;
    [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { ch(r == NSAlertFirstButtonReturn ? champ.stringValue : nil); }];
    a.window.initialFirstResponder = champ;
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        static App *delegue; delegue = [App new];
        app.delegate = delegue;
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        [app run];
    }
    return 0;
}
