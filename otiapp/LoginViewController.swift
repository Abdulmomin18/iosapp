//
//  LoginViewController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-10-31.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import Alamofire

class LoginViewController: UIViewController, UITextFieldDelegate, UIWebViewDelegate {
   
    @IBOutlet weak var loginView: UIView!
    @IBOutlet weak var hiddenWebView: UIWebView!
    @IBOutlet weak var userNameTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var staySignedInSwitch: UISwitch!
    @IBOutlet weak var noInternetView: UIView!
    @IBOutlet var offlineModeButton: UIButton!
    @IBOutlet weak var connectionErrorString: UILabel!
    
    var userName = ""
    var password = ""
    var doLogin = true
    var seguePerformed = false
    var forcedLogin = false
    var notConnectedToInternet = false
    var lostPasswordAlert = UIAlertController()
    var loggingInAlert = UIAlertController()
    
    let loginRequestString  = "http://content.onlinetennisinstruction.com/wp-login.php"
    let contenRequestString = "http://content.onlinetennisinstruction.com/"
    var loginRequest = NSMutableURLRequest()
    var contentRequest = NSMutableURLRequest()
    
    let globalFunctions = OTIGlobalFunctions()
    let userDefault = UserDefaults.standard
    let appDelegate = UIApplication.shared.delegate as! AppDelegate

    lazy fileprivate var activityIndicator : CustomActivityIndicatorView = {
        let image : UIImage = UIImage(named: "oti_activity_indicator_large")!
        return CustomActivityIndicatorView(image: image)
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view, typically from a nib.
        
        addLoadingIndicator(horizontalCenter: self.view.center.x)
        
        if userIsLoggedIn() {
            self.loginDone = true
            self.dismissLoggingInAlertandPerformSegue()
        } else {
            self.clearSettingsCookies()
            self.globalFunctions.currentVC = self
            self.noInternetView.isHidden = true
            
            let staySignedIn = userDefault.bool(forKey: UserDefaultsKey.StaySignedIn)
            if staySignedIn {
                staySignedInSwitch.setOn(true, animated: false)
            } else {
                staySignedInSwitch.setOn(false, animated: false)
            }
            
            guard let userName : String = userDefault.object(forKey: UserDefaultsKey.UserName) as! String?,
                let password : String = userDefault.object(forKey: UserDefaultsKey.Password) as! String?  else {
                    return
            }
            passwordTextField.text = password
            self.userName = userName
            self.password = password
            self.autoLogin = true
            self.loginAction()

        }
        
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        self.seguePerformed = false
        self.forcedLogin = false
        
        if let userName = userDefault.string(forKey: UserDefaultsKey.UserName) {
            self.userNameTextField.text = userName
        }
        
        if canDoAutoLogin() && doLogin  { // doLogin always true except when logout is performed from OTI VC
            self.loginView.isHidden = true
            self.loginAction()
        } else {
            // When doing manual log in and when getting back after explicit log out
            self.loginView.isHidden = false
            staySignedInSwitch.setOn(false, animated: false)
            self.userDefault.set(false, forKey: UserDefaultsKey.StaySignedIn)
            self.userDefault.removeObject(forKey: UserDefaultsKey.Password)
            self.userDefault.removeObject(forKey: UserDefaultsKey.StaySignedIn)
            self.passwordTextField.text?.removeAll()
        }
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
        
        print("loginVC: didReceiveMemoryWarning")
    }
    
    // MARK: - Actions
    @IBAction func loginButton(_ sender: UIButton) {
        
        self.saveUsernameAndPassword()

        // Dismiss the keyboard
        self.loginView.endEditing(true)
        
        loginAction()
    }
    
    @IBAction func staySignedInSwitchChanged(_ sender: UISwitch) {
        
        let alertTitle = "Information"
        var alertMessage = ""
        
        if sender.isOn {
            alertMessage = "Your password is now saved and you will not need to re-type it the next time you log in."
            self.loginView.endEditing(true)
        } else {
            alertMessage = "Your password is now removed. You will need to re-type it the next time."
        }
        
        let userAlert = UIAlertController(title: alertTitle, message: alertMessage, preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
            // Dismiss
        })
        userAlert.addAction(okAction)
        self.present(userAlert, animated: true, completion: {
            // Remove password if switch is off
            if sender.isOn == false {
                self.passwordTextField.text?.removeAll()
                self.userDefault.removeObject(forKey: UserDefaultsKey.Password)
                self.userDefault.removeObject(forKey: UserDefaultsKey.StaySignedIn)
                self.userDefault.synchronize()
            }
        })
    }
    
    @IBAction func lostYourPasswordButtonPressed (_ sender: UIButton) {
        
        let lostPasswordAlert = UIAlertController(title: "Get new password",
                                                  message: "Please enter your username or email address. You will receive an email with a link to create a new password.",
                                                  preferredStyle: .alert)
        
        let getNewPasswordAction = UIAlertAction(title: "Get New Password",
                                                 style: .default,
                                                 handler: { alert -> Void in
                                                    
                                                    
                                                    let userText = lostPasswordAlert.textFields?[0].text
                                                    self.requestNewPassword(user: userText!)
                                                    self.displayLostPasswordAlert()
                                                    self.activityIndicator.startAnimating()
        })
        
        getNewPasswordAction.isEnabled = false
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel, handler: nil)
        lostPasswordAlert.addTextField(configurationHandler: {(textField : UITextField!) -> Void in
            textField.placeholder = "name@mail.com"
            if let mailAddress = self.userDefault.string(forKey: UserDefaultsKey.UserMail) {
                textField.text = mailAddress
                getNewPasswordAction.isEnabled = true
            }
        })
        
        NotificationCenter.default.addObserver(forName: NSNotification.Name.UITextFieldTextDidChange, object:lostPasswordAlert.textFields?[0],
                                               queue: OperationQueue.main) { (notification) -> Void in
                                                
                                                let textFieldName = lostPasswordAlert.textFields![0] as UITextField
                                                getNewPasswordAction.isEnabled = self.isValidUserName(testStr: textFieldName.text!)
        }
        lostPasswordAlert.addAction(getNewPasswordAction)
        lostPasswordAlert.addAction(cancelAction)
        present(lostPasswordAlert, animated: true, completion: nil)
    }
    
    @IBAction func offlineModeButtonPressed(_ sender: UIButton) {
        self.forcedLogin = true
        self.performSegue(withIdentifier: SegueNames.BackFromLoginViewController, sender: self)
    }
    
    // MARK: - Login methods
    func loginAction() {
        self.doLogin = true
        activityIndicator.startAnimating()
        self.displayLoggingInAlert()
        
        DispatchQueue.global().async {
            self.loginUser()
        }
    }
    
    func requestNewPassword(user: String) {
        let postString = "user_login=\(user)"
        let postData = postString.data(using: String.Encoding.utf8, allowLossyConversion: true)
        let request : NSMutableURLRequest = NSMutableURLRequest(url: URL(string: "http://content.onlinetennisinstruction.com/wp-login.php?action=lostpassword")!)
        request.httpMethod = "POST"
        request.httpBody = postData
        hiddenWebView.loadRequest((request as NSMutableURLRequest) as URLRequest)
    }
    
    func loginUser() {
        
        print("Login VC loginUser")
        
        if self.userIsLoggedIn() == false {
            
            loginRequest = NSMutableURLRequest(url: URL(string: self.loginRequestString)!)
            contentRequest = NSMutableURLRequest(url: URL(string: self.contenRequestString)!)
            //        let request : NSMutableURLRequest = NSMutableURLRequest(url: URL(string: "http://www.sellfie.se/wp-admin")!)
            if self.userIsLoggedIn() {
                self.hiddenWebView.loadRequest(contentRequest as URLRequest)
            } else {
                self.hiddenWebView.loadRequest(loginRequest as URLRequest)
            }
        } else {
        
        
        //        let postString = "log=\(self.userName)&pwd=\(self.password)"
        //        let postData = postString.data(using: String.Encoding.utf8, allowLossyConversion: true)
        //        let urlString = "http://content.onlinetennisinstruction.com/wp-login.php"
        //
        //        Alamofire.upload(postData!, to: urlString).response { response in // method defaults to `.post`
        //
        //            if let error = response.error {
        //                print("Error: \(error.localizedDescription)")
        //
        //                self.activityIndicator.stopAnimating()
        //                self.globalFunctions.simpleAlert(title: "Log In Failed", message: "The Log In request failed: \(error.localizedDescription)", viewController: self)
        //            } else {
        //
        //                self.activityIndicator.stopAnimating()
//        if self.userIsLoggedIn() { // Log in successful
            
            print("Login VC Logged in!")
            
            self.dismissLoggingInAlertandPerformSegue()
            
        }
        
//        else { // Log in failed
//            
//            // Dismiss alert if any
//            if let presentedViewController = self.presentedViewController {
//                let className = String(describing: type(of: presentedViewController))
//                if className == "UIAlertController" {
//                    presentedViewController.dismiss(animated: true, completion: nil)
//                }
//            }
//            
//            // Present login failed alert
//            let userAlert = UIAlertController(title: "Could not login", message: "Username or password was not correct. Please try again. Press 'Lost your password?' if you don't remember your password.", preferredStyle: .alert)
//            let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
//                // Dismiss
//            })
//            userAlert.addAction(okAction)
//            self.present(userAlert, animated: true, completion: {
//                // Remove password
//                self.passwordTextField.text?.removeAll()
//            })
//        }
    }
    

    
    func userIsLoggedIn() -> Bool {
        var userLoginStatusFlag = false
        loopLabelOTI:
            if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies {
                if cookie.name.hasPrefix("wordpress_logged_in_") {
                    userLoginStatusFlag = true
                    break loopLabelOTI
                }
            }
        }
        return userLoginStatusFlag
    }
    
     // MARK: - Web View Delegates
//    func webViewDidStartLoad(_ webView: UIWebView) {
//        print("Login VC webViewDidStartLoad")
//    }
    
    func webView(_ webView: UIWebView, shouldStartLoadWith request: URLRequest, navigationType: UIWebViewNavigationType) -> Bool {
//         print("Login VC shouldStartLoadWith")
        return true
    }
    
    func webViewDidFinishLoad(_ webView: UIWebView) {
        print("Login VC webViewDidFinishLoad url: \(webView.request?.url?.absoluteString)")
        
        activityIndicator.stopAnimating()
        
        if webView.isLoading {
            return
        }
        
        if self.lostPasswordRequest(request: webView.request!) {
            return
        }
        if self.checkEmailConfirmation(request: webView.request!) {
            self.dismissLostPasswordAlert()
            return
        }
        
        if userIsLoggedIn() { // Login successful
            
            print("Login VC webViewDidFinishLoad logged in")
            
            self.loginDone = true
            self.dismissLoggingInAlertandPerformSegue()
            
        } else
//            if self.loginRequest(request: webView.request!) 
        { // Login failed
        
            // fill data
            let savedUsername = self.userName
            let savedPassword = self.password
            
            let fillForm = String(format: "document.getElementById('user_login').value = '\(savedUsername)';document.getElementById('user_pass').value = '\(savedPassword)';")
            webView.stringByEvaluatingJavaScript(from: fillForm)
            
            //check checkboxes
            webView.stringByEvaluatingJavaScript(from: "document.getElementById('remember_me').checked = true;")
            
            //submit form
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                webView.stringByEvaluatingJavaScript(from: "document.forms[\"loginform\"].submit();")
            }
            
//            self.userLoggedOut = false

            
//            self.loginView.isHidden = false
//            
//            // Remove visible alert
//            let className = String(describing: type(of: self.presentedViewController!))
//            if className == "UIAlertController" {
//                let presentedVC = self.presentedViewController!
//                presentedVC.dismiss(animated: true, completion: nil)
//            }
//
//            // Present login failed alert
//            let userAlert = UIAlertController(title: "Could not login", message: "Username or password was not correct. Please try again. Press 'Lost your password?' if you don't remember your password.", preferredStyle: .alert)
//            let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
//                // Dismiss
//            })
//            userAlert.addAction(okAction)
//            self.present(userAlert, animated: true, completion: {
//                // Remove password
//                self.passwordTextField.text?.removeAll()
//            })
        }
    }
    
    func webView(_ webView: UIWebView, didFailLoadWithError error: Error) {
//        print("LoginVC didFailLoadWithError error code: \((error as NSError).code), \(error.localizedDescription)")
        
        activityIndicator.stopAnimating()
        self.showRequestError(error: error)
    }

    // MARK: - Text Field Delegates
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        
        if textField == userNameTextField {
            textField.resignFirstResponder()
            passwordTextField.becomeFirstResponder()
            return true
        }
        textField.resignFirstResponder()
        
        self.saveUsernameAndPassword()
        
        loginAction()
        
        return false
    }
    
    func textFieldShouldClear(_ textField: UITextField) -> Bool {
        
        if textField == userNameTextField {
            userDefault.removeObject(forKey: UserDefaultsKey.UserName)
        }
        if textField == passwordTextField {
            userDefault.removeObject(forKey: UserDefaultsKey.Password)
        }
        userDefault.synchronize()
        return true
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        
        if segue.identifier == "BackFromLoginVC" {
            let otiVC = segue.destination as! OTIViewController
            otiVC.notConnectedToInternet = self.notConnectedToInternet
//            otiVC.forcedLogin = self.forcedLogin
            
            if self.userIsLoggedIn() {
                let stayLoggedIn = userDefault.bool(forKey: UserDefaultsKey.StaySignedIn)
                if stayLoggedIn == false {
                    self.passwordTextField.text?.removeAll()
                }
                
                // Get user email address from WLM API
                DispatchQueue.global().async {                    
                    self.globalFunctions.storeUserEmail()
                }
            }
            self.seguePerformed = true
        }
    }
    
    // MARK: - Helpers
    func clearSettingsCookies() {
        
        //        print("Clearing settings cookies....")
        
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies! {
            if cookie.name.hasPrefix("wp-settings") {
                storage.deleteCookie(cookie)
            }
        }
    }

    //  User name validation code method
    func isValidUserName(testStr:String) -> Bool {
        guard !testStr.isEmpty else {
            return false
        }
        return true
    }
    
    func dismissPresentedAlert() -> Bool {
        if let presentedViewController = self.presentedViewController {
            let className = String(describing: type(of: presentedViewController))
            if className == "UIAlertController" {
                presentedViewController.dismiss(animated: true, completion: nil)
                return true
            }
        }
        return false
    }
    
    func canDoAutoLogin() -> Bool {
        guard let userName : String = userDefault.object(forKey: UserDefaultsKey.UserName) as! String?,
            let password : String = userDefault.object(forKey: UserDefaultsKey.Password) as! String?  else {
                return false
        }
        passwordTextField.text = password
        self.userName = userName
        self.password = password
        return true
    }
    
    func lostPasswordRequest(request: URLRequest) -> Bool {
        if let requestURLString = request.url?.absoluteString {
            if requestURLString.contains("action=lostpassword")  {
                return true
            }
        }
        return false
    }
    
    func checkEmailConfirmation(request: URLRequest) -> Bool {
        if let requestURLString = request.url?.absoluteString {
            if requestURLString.contains("checkemail=confir") {
                return true
            }
        }
        return false
    }

    func displayLostPasswordAlert() {
        self.lostPasswordAlert = UIAlertController(title: "Sending email...", message: "", preferredStyle: .alert)
        self.present(self.lostPasswordAlert, animated: true, completion: nil)
    }
    
    func dismissLostPasswordAlert() {
        DispatchQueue.main.async {
            self.lostPasswordAlert.dismiss(animated: true, completion: {
                self.globalFunctions.simpleAlert(title: "Check your email for the confirmation link.", message: "", viewController: self)
            })
        }
    }
    
    func displayLoggingInAlert() {
        DispatchQueue.main.async {
            self.loggingInAlert = UIAlertController(title: "Logging in...", message: "", preferredStyle: .alert)
            self.appDelegate.offLineMode = self.appDelegate.downloadedCourseVideos.count + self.appDelegate.recordedVideos.count > 0
            if self.appDelegate.offLineMode == true {
                let offlineAction = UIAlertAction(title: "Offline Mode", style: .default, handler: { (UIAlertAction) in
                    self.forcedLogin = true
                    self.performSegue(withIdentifier: SegueNames.BackFromLoginViewController, sender: self)
                })
                let cancelAction = UIAlertAction(title: "Close", style: .cancel, handler: nil)
                self.loggingInAlert.addAction(offlineAction)
                self.loggingInAlert.addAction(cancelAction)
            }
            self.present(self.loggingInAlert, animated: true, completion: nil)
        }
    }
    
    func dismissLoggingInAlertandPerformSegue() {
        if self.globalFunctions.isAlertPresent(viewController: self) {
            self.presentedViewController?.dismiss(animated: true, completion: {
                self.performSegue(withIdentifier: SegueNames.BackFromLoginViewController, sender: self)
            })
        } else {
            DispatchQueue.main.async {
                self.performSegue(withIdentifier: SegueNames.BackFromLoginViewController, sender: self)
            }
        }
    }
    
    func addLoadingIndicator (horizontalCenter: CGFloat) {
        self.view.addSubview(activityIndicator)
        activityIndicator.center = CGPoint(x: horizontalCenter, y: self.loginView.center.y)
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



