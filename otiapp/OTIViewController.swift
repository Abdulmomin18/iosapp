
//
//  OTIViewController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-11-01.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import AVKit
import Foundation
import WebKit
import Alamofire
import OAuthSwift
import KeychainSwift

class OTIViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, OAuthSwiftURLHandlerType, WKScriptMessageHandler {
    
    // MARK: - Properties
    
    @IBOutlet weak var otiWebview: WKWebView!

    @IBOutlet weak var infoOverlayView: UIView!
    @IBOutlet weak var infoOverlayButton: UIBarButtonItem!
    @IBOutlet weak var webBackButton: UIButton!
    @IBOutlet weak var downloadButton: UIBarButtonItem!
    @IBOutlet weak var versionAndBuildString: UILabel!

    // Login dependent objects
    @IBOutlet weak var showVideosButton: UIBarButtonItem!
    @IBOutlet weak var recordVideoButton: UIBarButtonItem!

    var oauthHandle: OAuthSwiftRequestHandle!

    var loginURLString : String? = nil
    
    var showOverlayHelp = false
    var userMail : String? = nil
    var downloadVideoURLs : [URL] = []
    var queueActive : Bool = false
    var downloadQueue : [URL] = []
    var downloadFinished : [String] = []
    var downloadErrors : [String] = []
    var progressView : UIProgressView? = nil
//    var userContentNotRequested = true
    var notConnectedToInternet = false
    var backgroundDownloadTask: UIBackgroundTaskIdentifier = .invalid
    
    var showVideosButtonSave: UIBarButtonItem?
    
    let globalFunctions = OTIGlobalFunctions()
    let appDelegate = UIApplication.shared.delegate as! AppDelegate
    let userDefault = UserDefaults.standard

    lazy fileprivate var activityIndicator : CustomActivityIndicatorView = {
        let image : UIImage = UIImage(named: "oti_activity_indicator_large")!
        return CustomActivityIndicatorView(image: image)
    }()
    
    let contenRequestString = Constants.OTIContent
    let logoutRequestString = Constants.OTILogout
    var loginRequest = NSMutableURLRequest()
    var contentRequest = NSMutableURLRequest()
    var logoutRequest = NSMutableURLRequest()

    func handle(_ url: URL) {
        
//        print("OTI VC: handle(), url: \(url)")
        
        let req = URLRequest(url: url)
        self.otiWebview.load(req)
    }
    
    private func createWebView() {
        let preferences = WKPreferences()
        preferences.javaScriptEnabled = true
        
        let webConfiguration = WKWebViewConfiguration()
        webConfiguration.preferences = preferences
        webConfiguration.allowsInlineMediaPlayback = true
        webConfiguration.mediaTypesRequiringUserActionForPlayback = []
        
        if #available(iOS 15.4, *) {
            webConfiguration.preferences.isElementFullscreenEnabled = true
        }
        
        // Add message handler for logout
        webConfiguration.userContentController.add(self, name: "logoutHandler")
        
        self.otiWebview = WKWebView(frame: self.view.bounds, configuration: webConfiguration)
        self.otiWebview.navigationDelegate = self
        self.otiWebview.uiDelegate = self
        self.otiWebview.allowsBackForwardNavigationGestures = true
        self.otiWebview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(otiWebview)
    }

    
    // MARK: - View lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
//        print(#function)
        // Do any additional setup after loading the view, typically from a nib.
        
         self.createWebView()

        // For testing purposes...
        //        let keyChain = KeychainSwift()
        //        keyChain.clear()
        //return
        
        self.addLoadingIndicator()
        self.versionAndBuildString.text = self.globalFunctions.versionAndBuildString(option: .infoString)
        self.globalFunctions.alwaysAudio()
        self.contentRequest = NSMutableURLRequest(url: URL(string: self.contenRequestString)!)
        self.logoutRequest = NSMutableURLRequest(url: URL(string: self.logoutRequestString)!)
//        self.noInternetView.isHidden = true
        self.showVideosButtonSave = self.showVideosButton

        // TODO: possibly move to viewDidAppear?
        if !globalFunctions.oauthCredentials() {
            
            // No credentials - show login screen first
            self.showLoginScreen()
            
        } else if globalFunctions.oauthCredentials() {
            
            // Credentials exist -> run login
            oauthHandle = self.otiAPILogin()
        }
        
        self.view.bringSubviewToFront(infoOverlayView)
        self.view.bringSubviewToFront(webBackButton)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
//        print(#function)
        self.adjustButtonStatus()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        if self.otiWebview.isLoading {
            self.otiWebview.stopLoading()
        }
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
//          print(#function)
        
        UINavigationBar.appearance().titleTextAttributes = [NSAttributedString.Key.foregroundColor: OTIColors.Grey]
        self.navigationController?.navigationBar.titleTextAttributes = [NSAttributedString.Key.foregroundColor: OTIColors.Grey]
        self.navigationController?.navigationBar.barTintColor = OTIColors.Yellow
        
        if #available(iOS 15.0, *) {
            let appearance = UINavigationBarAppearance()
            appearance.backgroundColor = OTIColors.Yellow
            appearance.titleTextAttributes = [NSAttributedString.Key.foregroundColor: OTIColors.Grey]
            self.navigationController?.navigationBar.standardAppearance = appearance
            self.navigationController?.navigationBar.compactAppearance = appearance
            self.navigationController?.navigationBar.scrollEdgeAppearance = appearance
        }
    }
    
    override var prefersStatusBarHidden: Bool {
        return false
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be 
        
        print("OTIViewControlller didReceiveMemoryWarning")
    }
    
    
    // MARK: - Actions
    
    fileprivate func hideInfoOverlay() {
        UIView.animate(withDuration: 0.4, animations: {
            self.infoOverlayView.alpha = 0.0
        }) { (true) in
            self.infoOverlayView.isHidden = true
        }
        
        infoOverlayButton.image = UIImage(named: "info_open")
    }
    
    @IBAction func infoOverlayButtonPressed(_ sender: UIBarButtonItem) {
        
        if (self.infoOverlayView.isHidden) {
            UIView.animate(withDuration: 0.4, animations: {
                self.infoOverlayView.alpha = 0.7
                self.infoOverlayView.isHidden = false
            })
            infoOverlayButton.image = UIImage(named: "info_close")
            
        } else {
            
            hideInfoOverlay()
        }
    }
    
    @IBAction func backButtonPressed(_ sender: UIButton) {
        self.otiWebview.goBack()
    }
    
    @IBAction func removeTokenLongPressure(_ sender: UILongPressGestureRecognizer) {
        
        let removeTokenAlert = UIAlertController(title: "Remove token", message: "WARNING! Only press 'Remove' if instructed by OTI to do so. In all other cases press 'OK'", preferredStyle: .alert)
        
        let okAction = UIAlertAction(title: "OK", style: .default, handler: nil)
        let removeTokenAction = UIAlertAction(title: "Remove", style: .destructive, handler: { (UIAlertAction) in

            // Logout and remove authentication token
            let keyChain = KeychainSwift()
            if keyChain.clear() {
                self.globalFunctions.simpleAlert(title: "Token cleared", message: "The token was successfully cleared. You are now being logged out.", viewController: self)
                
                // Clear web view cache
                self.clearWebViewCache()
                
                self.requestLogout()
                self.hideInfoOverlay()
                
                // Navigate to login screen after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    self.navigateToLoginScreen()
                }
            }
        })
        
        removeTokenAlert.addAction(okAction)
        removeTokenAlert.addAction(removeTokenAction)
        
        if !(self.navigationController?.visibleViewController?.isKind(of: UIAlertController.self))! {
            self.present(removeTokenAlert, animated: true, completion: nil)
        }
    }
    
    @IBAction func infoOverlayCloseTap(_ sender: UITapGestureRecognizer) {
//        print(#function)
       hideInfoOverlay()
    }

    @IBAction func acknowledgementsButtonPressed(_ sender: UIButton) {
        
        self.globalFunctions.simpleAlert(title: "Acknowledgements", message: "AlamoFire Software Foundation, OAuthSwift by Dongri Jin, ASBPlayerScrubbing by Philippe Converset at AutreSphere, CustomActivityIndicatorView by Sergey Yuryev at syuryev, stringByDecodingHTMLEntities by Martin R.", viewController: self)
    }
    
    @IBAction func downloadButtonPressed(_ sender: UIBarButtonItem) {
        self.presentDownLoadAlert()
    }
    
    @objc func showVideos()
    {
        self.performSegue(withIdentifier: "ShowVideosSegue", sender: self)
    }
    
    // MARK: - Web View delegates
    
    // This delegate is needed to address links which have target="_blank" a.k.a. 'Open in new Window'
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
//       print(#function + ": \(webView.url?.absoluteString)")
        
        if self.isDeepLink(navigationAction.request.mainDocumentURL) {
            self.handleDeepLink(navigationAction.request.mainDocumentURL!);
            decisionHandler(.cancel)
            return
        } else if let currentUrl = webView.url?.absoluteString {
            
            // Handle logout from web-based account menu
            if currentUrl.contains("action=logout") || currentUrl.contains("logout") {
                // User clicked logout in web menu - handle it natively
                self.requestLogout()
                decisionHandler(.cancel)
                return
            }
            
            // This is for login re-direction when there's no session
            if currentUrl.contains("wp-login.php") && globalFunctions.oauthCredentials() {
//                print(#function + " login re-direction when there's no session")
                self.oauthHandle = self.otiAPILogin()
            }
            
            // This is for the authorization flow
            if currentUrl.contains("wp-login.php") && !globalFunctions.oauthCredentials() { //&& self.oauthCredentials() {
                
                // Save username and password in Keychain
                var userName : String = ""
                var password : String = ""
                
                webView.evaluateJavaScript("document.getElementById('user_login').value") { (result, error) in
                    if error == nil {
                        userName = result as! String
                    }
                }
                webView.evaluateJavaScript("document.getElementById('user_pass').value") { (result, error) in
                    if error == nil {
                        password = result as! String
                    }
                }
                
                if userName.count > 5 && password.count > 5 {
                    let keyChain = KeychainSwift()
                    keyChain.set(userName, forKey: "user_login")
                    keyChain.set(userName, forKey: "user_pass")
                }
            }
            
            // OAuth callback received
            if currentUrl.contains(OtiApiRequestUrl.CallBackUrl) {
                OAuthSwift.handle(url: webView.url!)
                decisionHandler(.cancel)
                return
            }
        }
        decisionHandler(.allow)
    }
    
    private func isDeepLink(_ url: URL?) -> Bool {
        guard let url = url else { return false }
        
        // Don't treat login URLs as deep links
        if url.absoluteString.contains("wp-login.php") {
            return false
        }
        
        switch url.scheme {
        case "http":
            fallthrough
        case "https":
            guard let host = url.host else { return true }
            return !host.hasSuffix("onlinetennisinstruction.com")
        case "oauth-swift":
            return false
        case "fb":
            fallthrough
        case "fb-messenger":
            fallthrough
        case "mailto":
            fallthrough
        case "sms":
            fallthrough
        case "whatsapp":
            fallthrough
        default:
            return true
        }
    }
    
    private func handleDeepLink(_ url: URL) {
        if self.isShareLink(url) || self.isWebLink(url) {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url);
            } else {
                self.showSimpleError("No app installed to open this url")
            }
        } else {
            self.showSimpleError("Invalid link")
        }
    }
    
    private func showSimpleError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Ok", style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }
    
    private func isShareLink(_ url: URL) -> Bool {
        let urlString = url.string
        if !urlString.contains("onlinetennisinstruction.com") {
            return false;
        }
        return urlString.starts(with: "whatsapp://send?text=")
            || urlString.starts(with: "sms://?&body=")
            || urlString.starts(with: "fb://share/?link=")
            || urlString.starts(with: "fb-messenger://share/?link=")
            || urlString.starts(with: "mailto:?body=")
    }
    
    private func isWebLink(_ url: URL) -> Bool {
        return url.scheme == "http" || url.scheme == "https"
    }
    
    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
//        print(#function + ": \(webView.url?.absoluteString)")
        
    }
    
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
//        print(#function + ": \(webView.url?.absoluteString)")
    }
    
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
//        print(#function + ": \(webView.url?.absoluteString)")
        
        if NetworkState.isConnected() {
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
            self.globalFunctions.noInternetAlert(viewController: self)
        }
    }
    
    // borrowed from https://stackoverflow.com/questions/27880650/swift-extract-regex-matches
    func matchVideoUrls(for regex: String, in text: String) -> [URL] {

        do {
            let regex = try NSRegularExpression(pattern: regex)
            let results = regex.matches(in: text,
                                        range: NSRange(text.startIndex..., in: text))
            let strings = results.map { String(text[Range($0.range, in: text)!]).stringByDecodingHTMLEntities }
            let uniqueStrings = Array(Set(strings))
            return uniqueStrings.compactMap { string in URL(string: string) }
        } catch let error {
            print("invalid regex: \(error.localizedDescription)")
            return []
        }
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
//        print(#function + ": \(webView.url?.absoluteString)")
        
        activityIndicator.stopAnimating()
        
        if let urlString = webView.url?.absoluteString {
            
            if urlString == Constants.OTIContent + "/" || urlString == "" || urlString.contains("wp-login") { // TODO: look into this
                self.webBackButton.isHidden = true
            } else {
                self.webBackButton.isHidden = false
            }
            
            if urlString.contains("wp-login") && !globalFunctions.oauthCredentials() {
                
                // If users with old versions have userid and pw in userDefaults...
                if let user = self.userDefault.string(forKey: UserDefaultsKey.UserName), let pw = self.userDefault.string(forKey: UserDefaultsKey.Password) {
                    
                    if user.count > 5 && pw.count > 5 {
                        // Fill in saved user name and password if they exist
                        let fillForm = String(format: "document.getElementById('user_login').value = '\(user)';document.getElementById('user_pass').value = '\(pw)';")
                        webView.evaluateJavaScript(fillForm)
                    } else {
                        let keyChain = KeychainSwift()
                        if let userName = keyChain.get("user_login"), let password = keyChain.get("user_pass") {
                            // Fill in saved user name and password if they exist
                            let fillForm = String(format: "document.getElementById('user_login').value = '\(userName)';document.getElementById('user_pass').value = '\(password)';")
                            webView.evaluateJavaScript(fillForm)
                        }
                    }
                }
            }
        }
        
        
        if webView.isLoading {
            return
        } else {
            
            webView.evaluateJavaScript("document.documentElement.outerHTML") { (result, error) in
                if error == nil {
                    let htmlString = result as! String
                    //                    print("htmlString: \(htmlString)")
                    
                    // Hide elements that are marked "banner include-nav"
                    if (htmlString.contains("banner include-nav")) {
                        webView.evaluateJavaScript("document.getElementsByClassName('banner include-nav')[0].style.display = 'none'")
                    }
                    
                    // Treat elements that are marked with oti_app_hide
                    if (htmlString.contains(" oti_app_hide")) {
                        webView.evaluateJavaScript("document.getElementsByClassName('element-container cf oti_app_hide')[0].style.display = 'none'")
                        
                        // Get video url from html    https://.{0,60}s3.{0,40}amazonaws.{0,120}.m(p4|4v)
                        self.downloadVideoURLs = self.matchVideoUrls(for: "https://.{0,120}.amazonaws.com.{0,90}.m(p4|4v)", in: htmlString)
                        self.downloadButton.isEnabled = !self.downloadVideoURLs.isEmpty
                    }
                }
            }
        }
                
        self.adjustButtonStatus()
        
        // Show overlay help view if first time
        if globalFunctions.oauthCredentials() {
            let appHasLaunchedOnce = userDefault.bool(forKey: UserDefaultsKey.AppLaunch)
            if appHasLaunchedOnce {
                self.infoOverlayView.isHidden = true
                self.infoOverlayButton.image = UIImage(named: "info_open")
                self.showOverlayHelp = false
            } else {
                userDefault.set(true, forKey: UserDefaultsKey.AppLaunch)
                userDefault.synchronize()
                self.infoOverlayView.isHidden = false
                self.infoOverlayButton.image = UIImage(named: "info_close")
                self.showOverlayHelp = true
            }
        }
    }
    
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
//        print(#function + ": \(webView.url!.absoluteString)")
    }
    
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
//        print(#function + ": \(webView.url?.absoluteString)")
        self.activityIndicator.stopAnimating()
    }
   
    // MARK: - Download
    func presentDownLoadAlert() {
        
        let videoDownloadAlert = UIAlertController(title: "Download Course Videos?", message: "Please press 'Download' if you want to download this course for off-line viewing.", preferredStyle: .alert)
        let downloadAction = UIAlertAction(title: "Download", style: .default, handler: { (UIAlertAction) in
            self.downloadQueue.append(contentsOf: self.downloadVideoURLs)
            self.downloadVideoURLs.removeAll()
            self.downloadButton.isEnabled = false
            // Download video
            self.globalFunctions.dispatchQueue().async { () -> Void in
                self.downLoadFile()
            }
        })
        
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel, handler: { (UIAlertAction) in
            // Dismiss
        })
        
        videoDownloadAlert.addAction(downloadAction)
        videoDownloadAlert.addAction(cancelAction)
        
        DispatchQueue.main.async { () -> Void in
            self.present(videoDownloadAlert, animated: true, completion: nil)
        }
    }
    
    func downloadNextFile(currentFile: Int = 0) {
        if self.downloadQueue.isEmpty {
            return
        }
        
        self.queueActive = true
        
        if currentFile >= self.downloadQueue.count {
            self.handleDownloadsComplete()
            return
        }
        
        if self.backgroundDownloadTask == .invalid {
            self.backgroundDownloadTask = UIApplication.shared.beginBackgroundTask(withName: "backgroundTask") {
                UIApplication.shared.endBackgroundTask(self.backgroundDownloadTask)
                self.backgroundDownloadTask = .invalid
            }
        }
        
        let url = self.downloadQueue[currentFile]
        let downLoadedVideoFilename = url.lastPathComponent
        let destination: DownloadRequest.Destination = {_,_ in
            
            let cachesURL = FileManager.cachesDir()
            let tempURL = URL(fileURLWithPath: cachesURL)
            let fileURL = tempURL.appendingPathComponent(downLoadedVideoFilename)
            return (fileURL, [.removePreviousFile])
        }
        
        AF.download(url, to: destination)
            
            .responseData { response in
                
                if response.error == nil {
                    let message = "The file \(downLoadedVideoFilename) was successfully downloaded."
                    self.downloadFinished.append(message)
                    print(message)
                    
                    let courseVideoItem = DownLoadedCourseVideo(date: Date(), fileName: downLoadedVideoFilename)
                    courseVideoItem.status = Status.DownloadComplete
                    self.appDelegate.downloadedCourseVideos.append(courseVideoItem)
                    self.appDelegate.downloadedCourseVideos.sort {
                        $0.fileName!.compare($1.fileName!, options: .numeric) == .orderedAscending
                    }
                    self.appDelegate.saveVideoArrays()
                    self.globalFunctions.reloadDataInVideosTableView()
                    
                } else {
                    let message = "The file \(downLoadedVideoFilename) was not downloaded: \(response.error!.localizedDescription)"
                    self.downloadErrors.append(message)
                    print(message)
                }
                
                self.downloadNextFile(currentFile: currentFile + 1)
            }
            
            .downloadProgress { (progress) in
                if self.progressView != nil {
                    let numFiles = Float(self.downloadQueue.count)
                    let progressOffset = Float(currentFile) / numFiles
                    self.progressView!.progress = progressOffset + Float(progress.fractionCompleted) / numFiles
                }
            }
    }
    
    func handleDownloadsComplete() {
        let numSuccesses = self.downloadFinished.count
        let numFailures = self.downloadErrors.count
        self.downloadQueue.removeAll()
        self.downloadFinished.removeAll()
        self.downloadErrors.removeAll()
        
        DispatchQueue.main.async { () -> Void in
            self.appDelegate.setNetworkActivityIndicatorVisible(visible: false)
        }
        
        if self.backgroundDownloadTask != .invalid {
            UIApplication.shared.endBackgroundTask(self.backgroundDownloadTask)
            self.backgroundDownloadTask = .invalid
        }
        
        self.queueActive = false
        
        guard let vc = UIApplication.shared.keyWindow?.rootViewController else {
            return
        }
        
        var message = "\(numSuccesses) videos have successfully downloaded."
        if !self.downloadErrors.isEmpty {
            message += " \(numFailures) downloads have failed."
        }
        
        if self.globalFunctions.isAlertPresent(viewController: vc) {
            DispatchQueue.main.async { () -> Void in
                vc.presentedViewController?.dismiss(animated: true, completion: {
                    self.globalFunctions.simpleAlert(title: "Videos downloaded", message: message, viewController: vc)
                })
            }
        } else {
            DispatchQueue.main.async { () -> Void in
                self.globalFunctions.simpleAlert(title: "Videos downloaded", message: message, viewController: vc)
            }
        }
    }
    
    func downLoadFile() {
        if self.progressView == nil {
            // Set up progress view (for use in alert)
            let margin:CGFloat = 0.0
            let rect = CGRect(x: margin, y: 143.0, width: 270, height: 2.0)
            self.progressView = UIProgressView(frame: rect)
        }
        
        DispatchQueue.main.async {
            // Set up download alert
            let progressAlertView = UIAlertController(title: "Video download started", message: "Your videos are being downloaded. You can close this dialog. The download will safely continue in the background and you will be notified when it is complete.", preferredStyle: .alert)
            progressAlertView.addAction(UIAlertAction(title: "Close", style: .cancel, handler: nil))
            
            self.present(progressAlertView, animated: true, completion: {
                progressAlertView.view.addSubview(self.progressView!)
            })
            
            self.appDelegate.setNetworkActivityIndicatorVisible(visible: true)
            
            if !self.queueActive {
                self.downloadNextFile()
            }
            
        }
    }

    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        
        if segue.identifier == "VideoPlayerSegueFromTable" {
            let videoPlayerVC = segue.destination as! VideoPlayerViewController
            videoPlayerVC.segueFromController = ViewControllerNames.VideosTable
        }
    }
    
    @IBAction func videoRecorderUnwindAction(unwindSegue: UIStoryboardSegue) {

    }
    
    // MARK: - WKScriptMessageHandler
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "logoutHandler" {
            // Handle logout from JavaScript
            if let messageBody = message.body as? String, messageBody == "logout" {
                DispatchQueue.main.async {
                    self.requestLogout()
                }
            }
        }
    }
    
    // MARK: - Help methods
    fileprivate func oauthAuthorize() {
//          print(#function)
           // If Access Token doesn't exist => authorize to get Access Token
           oauthHandle = appDelegate.oauthSwift.authorize(
           withCallbackURL: URL(string: "oauth-swift://oauth-callback/oti")!) { result in
               switch result {
               case .success( (_, _, _)):
//                   print("new outhToken: \(credential.oauthToken)")
//                   print("new oauthTokenSecret: \(credential.oauthTokenSecret)")

                   // Persist Access Token
                   let keychain = KeychainSwift()
                   keychain.set(self.appDelegate.oauthSwift.client.credential.oauthToken, forKey: "OTI_token")
                   keychain.set(self.appDelegate.oauthSwift.client.credential.oauthTokenSecret, forKey: "OTI_token_secret")

                   // Get user email address
                   DispatchQueue.global().async {
                       self.globalFunctions.storeUserEmail()
                   }

                   // Get video reviews, if any
                   self.globalFunctions.listVideoReviewsOnHostAndAct(newReviewsOnly: true)

                   // Load content
                   self.requestUserContent()

               case .failure(let error):
                   self.globalFunctions.oauthErrorAlert(error: error, viewController: self)
               }
           }
       }

    
    fileprivate func otiAPILogin() -> OAuthSwiftRequestHandle? {
      if NetworkState.isConnected() {
//        print(#function + "url: \(OtiApiRequestUrl.OAuthLogin)")
        return appDelegate.oauthSwift.client.get(OtiApiRequestUrl.OAuthLogin) { result in
            
//            print(#function + "before switch")
            
            switch result {
            case .success(let response):
                
                let jsonData = response.data
                do {
                    if let loginString = try JSONSerialization.jsonObject(with: jsonData, options: .allowFragments) as? String {
                        print("login successful: " + loginString)
                        let loginRequest = NSMutableURLRequest(url: URL(string: loginString)!)
                        self.otiWebview.load(loginRequest as URLRequest)
                        
                        // Get user email address
                        DispatchQueue.global().async {
                            self.globalFunctions.storeUserEmail()
                        }
                    }
                } catch {
                    self.globalFunctions.simpleAlert(title: "Login string error", message: "Error serializing the login string.", viewController: self)
                }
            case .failure(let error):
                print(#function + " oauthErrorAlert 1: " + error.description)
                self.globalFunctions.oauthErrorAlert(error: error, viewController: self)
                
                // Logout and remove authentication token
                let keyChain = KeychainSwift()
                if keyChain.clear() {
                    self.requestLogout()
                    
                    // Clear cache and navigate to login screen
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self.clearWebViewCache()
                        self.navigateToLoginScreen()
                    }
                }
            }
        }
        } else {
            self.globalFunctions.noInternetAlert(viewController: self)
        }
        return nil
    }
    
    fileprivate func otiApiRequest(method: OtiApiRequest) {
//          print(#function)
        let keychain = KeychainSwift()
        // If Access Token exist
        if let oToken = keychain.get("token"), let oTokenSecret = keychain.get("token_secret") {
            // Set credentials
            appDelegate.oauthSwift.client.credential.oauthToken = oToken
            appDelegate.oauthSwift.client.credential.oauthTokenSecret = oTokenSecret
            
        } else {
            // If Access Token doesn't exist => authorize to get Access Token
            self.oauthHandle = appDelegate.oauthSwift.authorize(
            withCallbackURL: URL(string: Constants.OTIRestApiCallBackUrl)!) { result in
                switch result {
                case .success( (_, _, _)):
//                    print("new outhToken: \(credential.oauthToken)")
//                    print("new oauthTokenSecret: \(credential.oauthTokenSecret)")
                    
                    // Persist Access Token
                    let keychain = KeychainSwift()
                    keychain.set(self.appDelegate.oauthSwift.client.credential.oauthToken, forKey: "token")
                    keychain.set(self.appDelegate.oauthSwift.client.credential.oauthTokenSecret, forKey: "token_secret")
                    
                case .failure(let error):
                    print("OAuth1 error otiApiRequest: \(error.localizedDescription), code: \(error.errorCode)")
                    return
                }
            }
        }
        // Run OTI API request
        switch method {
        case .OTILogin:
            self.oauthHandle = otiAPILogin()
//        case .GetVideoReview:
//            self.oauthHandle = otiAPILogin()
//        case .PostRecordedVideo:
//            self.oauthHandle = otiAPILogin()
        default:
            ()
        }
    }
    
    @objc func reloadWebview(notification: Notification) {
        self.otiWebview.reload()
    }
    
    func saveUserNameAndPassword(data: Data) {
        guard let dataString = String(data: data, encoding: .utf8) else {
            return
        }
        
        guard let startRange = dataString.range(of: "log="),
            let userNameEndRange = dataString.range(of: "&pwd=") else {
                return
        }
        var endRange: Range<String.Index>?
        if dataString.contains("rememberme") {
            endRange = dataString.range(of: "&rememberme=")
        } else if dataString.contains("&wp-submit=") {
            endRange = dataString.range(of: "&wp-submit=")
        } else {
            return
        }
        
        if startRange.upperBound < endRange!.lowerBound {
            
            guard let userName = String(dataString[(startRange.upperBound)..<(userNameEndRange.lowerBound)]).stringByDecodingHTMLEntities.removingPercentEncoding,
                let password = String(dataString[(userNameEndRange.upperBound)..<(endRange!.lowerBound)]).stringByDecodingHTMLEntities.removingPercentEncoding else {
                    return
            }
            
            self.userDefault.set(userName, forKey: UserDefaultsKey.UserName)
            self.userDefault.set(password, forKey: UserDefaultsKey.Password)
            self.userDefault.synchronize()
        }
    }
    
//    func isIos10Plus() -> Bool {
//        let iosVersionString = UIDevice.current.systemVersion
//        guard let versionInt = Int(iosVersionString.firstWord(separator: ".")) else {
//            return false
//        }
//        if versionInt >= 10 {
//            return true
//        } else {
//            return false
//        }
//    }
    
    func adjustButtonStatus() {
//        print("adjustButtonStatus")
        
        let appHasUploadedOnce = userDefault.bool(forKey: UserDefaultsKey.UploadedOnce)
        
        if globalFunctions.oauthCredentials() {
            
            if appDelegate.videoReviewDownloadInProgress == false {
                // Make sure that button with folder is shown button
                globalFunctions.changeShowVideosButtonImageInOTIViewController(imageName: "folder", animate: false)
            } else {
                // Make sure that animated refresh symbol is shown
                globalFunctions.changeShowVideosButtonImageInOTIViewController(imageName: "folder_refresh", animate: true)
            }
            self.showVideosButton.isEnabled = true

            self.recordVideoButton.isEnabled = true
            if appHasUploadedOnce {
                self.recordVideoButton.image = UIImage(named: "video_camera")
            } else {
                let redVideoCameraImage : UIImage? = UIImage(named:"video_camera_red")!.withRenderingMode(.alwaysOriginal)
                self.recordVideoButton.image = redVideoCameraImage
            }
            
        } else {
            
            self.showVideosButton.isEnabled = false
            
            self.recordVideoButton.isEnabled = false
            if appHasUploadedOnce {
                self.recordVideoButton.image = UIImage(named: "video_camera")
            } else {
                let redVideoCameraImage : UIImage? = UIImage(named:"video_camera_red")!.withRenderingMode(.automatic)
                self.recordVideoButton.image = redVideoCameraImage
            }
        }
    }
    
    func requestUserContent() {
        if NetworkState.isConnected() {
                if self.globalFunctions.oauthCredentials() {
                    self.otiWebview.load(contentRequest as URLRequest)
                } else {
                    self.otiApiRequest(method: .OTILogin)
                }
        } else {
            self.globalFunctions.noInternetAlert(viewController: self)
        }
    }
    
    func requestLogout () {
        if NetworkState.isConnected() {
            // Clear credentials first
            let keyChain = KeychainSwift()
            keyChain.clear()
            
            // Clear web view cache
            self.clearWebViewCache()
            
            // Load logout URL
            self.otiWebview.load(logoutRequest as URLRequest)
            
            // Navigate to login screen after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.navigateToLoginScreen()
            }
        } else {
            self.globalFunctions.noInternetAlert(viewController: self)
        }
    }
    
    private func clearWebViewCache() {
        // Clear web view cache and cookies
        let dataStore = WKWebsiteDataStore.default()
        dataStore.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
            dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: records) {
                print("Web view cache cleared")
            }
        }
        
        // Clear HTTP cookies
        let cookieStorage = HTTPCookieStorage.shared
        for cookie in cookieStorage.cookies ?? [] {
            cookieStorage.deleteCookie(cookie)
        }
    }
    
    private func showLoginScreen() {
        // Clear the web view content
        self.otiWebview.loadHTMLString("", baseURL: nil)
        
        // Show login form by loading the login URL
        let loginURL = URL(string: Constants.OTIContent + "/wp-login.php")!
        let loginRequest = URLRequest(url: loginURL)
        self.otiWebview.load(loginRequest)
    }
    
    // Public method to start OAuth authentication manually
    func startOAuthAuthentication() {
        // Set this view controller as handler for OAuth authorization flow
        appDelegate.oauthSwift.authorizeURLHandler = self as OAuthSwiftURLHandlerType
        
        // Start the OAuth authorization flow
        self.oauthAuthorize()
    }
    
    private func navigateToLoginScreen() {
        // Clear the web view content
        self.otiWebview.loadHTMLString("", baseURL: nil)
        
        // Show login form by loading the login URL
        let loginURL = URL(string: Constants.OTIContent + "/wp-login.php")!
        let loginRequest = URLRequest(url: loginURL)
        self.otiWebview.load(loginRequest)
    }
    
    private func restartAuthenticationFlow() {
        // Clear any existing web view content
        self.otiWebview.loadHTMLString("", baseURL: nil)
        
        // Check if we have credentials
        if !globalFunctions.oauthCredentials() {
            // Set this view controller as handler for OAuth authorization flow
            appDelegate.oauthSwift.authorizeURLHandler = self as OAuthSwiftURLHandlerType
            
            // Start the OAuth authorization flow
            self.oauthAuthorize()
        } else {
            // Credentials exist -> run login
            oauthHandle = self.otiAPILogin()
        }
    }
    
    @IBAction func requestUserContentHome(_ sender: Any) {
        //        print(#function)
            self.requestUserContent()
    }
    
    func addLoadingIndicator () {
        self.view.addSubview(activityIndicator)
        activityIndicator.center = self.view.center
    }
    
#if DEBUG
    // allow self signed certifiactes during development
    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let cred = URLCredential(trust: challenge.protectionSpace.serverTrust!)
        completionHandler(.useCredential, cred)
    }
#endif
}

// MARK: - Extensions

extension FileManager {
    
    struct Directory {
        static let Document = "Document"
        static let Caches = "Caches"
    }
    
    func urlForDocumentsDirectoryFile(fileName: String?) -> URL? {
        return self.urlForLocalDirectoryFile(fileName: fileName, directory: Directory.Document)
    }
    
    func urlForCachesDirectoryFile(fileName: String?)  -> URL? {
        return self.urlForLocalDirectoryFile(fileName: fileName, directory: Directory.Caches)
    }
    
    func urlForVideoFile(videoItem: Any?)  -> URL? {
        var URLToReturn: URL?
        if let video = videoItem as? RecordedVideo {
            URLToReturn = self.urlForLocalDirectoryFile(fileName: video.fileName, directory: Directory.Document)
        } else if let video = videoItem as? OTIVideo {
            URLToReturn = self.urlForLocalDirectoryFile(fileName: video.fileName, directory: Directory.Caches)
        }
        else if let video = videoItem as? DownLoadedCourseVideo {
            URLToReturn = self.urlForLocalDirectoryFile(fileName: video.fileName, directory: Directory.Caches)
        }
        return URLToReturn
    }
    
    func pathForLocalDirectory(videoItem: Any?) -> String? {
        var pathToReturn = ""
        if (videoItem as? RecordedVideo) != nil {
            pathToReturn =  FileManager.documentsDir()
        } else {
            pathToReturn =  FileManager.cachesDir()
        }
        return pathToReturn
    }
    
    private func urlForLocalDirectoryFile(fileName: String?, directory: String) -> URL? {
        
        guard fileName != nil else {
            return nil
        }
        
        var path = ""
        
        if directory == Directory.Document {
            path = FileManager.documentsDir()
        } else if directory == Directory.Caches {
            path = FileManager.cachesDir()
        }
        
        path = path.stringByAppendingPathComponent(path: fileName!)
        
        if self.fileExists(atPath: path) {
//            print("FILE AVAILABLE: \(path)")
        } else {
//            print("FILE NOT AVAILABLE")
            return nil
        }
        return URL(fileURLWithPath: path)
    }
    
    class func documentsDir() -> String {
        let paths = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true) as [String]
        return paths[0]
    }
    
    class func cachesDir() -> String {
        let paths = NSSearchPathForDirectoriesInDomains(.cachesDirectory, .userDomainMask, true) as [String]
        return paths[0]
    }
}


extension String {
    func stringByAppendingPathComponent(path: String) -> String {
        let nsSt = self as NSString
        return nsSt.appendingPathComponent(path)
    }
}

// Mapping from XML/HTML character entity reference to character
// From http://en.wikipedia.org/wiki/List_of_XML_and_HTML_character_entity_references
private let characterEntities : [ String : Character ] = [
    // XML predefined entities:
    "&quot;"    : "\"",
    "&amp;"     : "&",
    "&apos;"    : "'",
    "&lt;"      : "<",
    "&gt;"      : ">",
    
    // HTML character entity references:
    "&nbsp;"    : "\u{00a0}",
    // ...
    "&diams;"   : "♦",
]

extension String {
    
    // Thanks Martin R!
    
    /// Returns a new string made by replacing in the `String`
    /// all HTML character entity references with the corresponding
    /// character.
    var stringByDecodingHTMLEntities : String {

        // ===== Utility functions =====

        // Convert the number in the string to the corresponding
        // Unicode character, e.g.
        //    decodeNumeric("64", 10)   --> "@"
        //    decodeNumeric("20ac", 16) --> "€"
        func decodeNumeric(_ string : String, base : Int) -> Character? {
            guard let code = UInt32(string, radix: base),
                let uniScalar = UnicodeScalar(code) else { return nil }
            return Character(uniScalar)
        }

        // Decode the HTML character entity to the corresponding
        // Unicode character, return `nil` for invalid input.
        //     decode("&#64;")    --> "@"
        //     decode("&#x20ac;") --> "€"
        //     decode("&lt;")     --> "<"
        //     decode("&foo;")    --> nil
        func decode(_ entity : String) -> Character? {

            if entity.hasPrefix("&#x") || entity.hasPrefix("&#X"){
                return decodeNumeric(String(entity[entity.index(entity.startIndex, offsetBy: 3) ..< entity.index(entity.endIndex, offsetBy: -1)]), base: 16)
            } else if entity.hasPrefix("&#") {
                return decodeNumeric(String(entity[entity.index(entity.startIndex, offsetBy: 2) ..< entity.index(entity.endIndex, offsetBy: -1)]), base: 10)
            } else {
                return characterEntities[entity]
            }
        }

        // ===== Method starts here =====

        var result = ""
        var position = startIndex

        // Find the next '&' and copy the characters preceding it to `result`:
        while let ampRange = self.range(of: "&", range: position ..< endIndex) {
            result.append(String(self[position ..< ampRange.lowerBound]))
            position = ampRange.lowerBound

            // Find the next ';' and copy everything from '&' to ';' into `entity`
            if let semiRange = self.range(of: ";", range: position ..< endIndex) {
                let entity = self[position ..< semiRange.upperBound]
                position = semiRange.upperBound

                if let decoded = decode(String(entity)) {
                    // Replace by decoded character:
                    result.append(decoded)
                } else {
                    // Invalid entity, copy verbatim:
                    result.append(String(entity))
                }
            } else {
                // No matching ';'.
                break
            }
        }
        // Copy remaining characters to `result`:
        result.append(String(self[position ..< endIndex]))
        return result
    }
}

// MARK: - IBDesignables
@IBDesignable
class MyCustomView: UIView {
    @IBInspectable var cornerRadius: CGFloat = 0 {
        didSet {
            layer.cornerRadius = cornerRadius
            layer.masksToBounds = cornerRadius > 0
        }
    }
    @IBInspectable var borderWidth: CGFloat = 0 {
        didSet {
            layer.borderWidth = borderWidth
        }
    }
    @IBInspectable var borderColor: UIColor? {
        didSet {
            layer.borderColor = borderColor?.cgColor
        }
    }
}

@IBDesignable
class MyCustomButton: UIButton {
    @IBInspectable var cornerRadius: CGFloat = 0 {
        didSet {
            layer.cornerRadius = cornerRadius
            layer.masksToBounds = cornerRadius > 0
        }
    }
    @IBInspectable var borderWidth: CGFloat = 0 {
        didSet {
            layer.borderWidth = borderWidth
        }
    }
    @IBInspectable var borderColor: UIColor? {
        didSet {
            layer.borderColor = borderColor?.cgColor
        }
    }
}

extension Bundle {
    var releaseVersionNumber: String? {
        return infoDictionary?["CFBundleShortVersionString"] as? String
    }
    var buildVersionNumber: String? {
        return infoDictionary?["CFBundleVersion"] as? String
    }
}

// Gives control of the status bar appearance to the top controller
//extension UINavigationController {
//    override open var childViewControllerForStatusBarHidden: UIViewController? {
//        return self.topViewController
//    }
//}
