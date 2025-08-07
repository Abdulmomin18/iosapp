//
//  OTIUpload.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-09.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation
//import AWSCore
//import AWSS3
import OAuthSwift
import KeychainSwift

class OTIUpload : NSObject, URLSessionTaskDelegate {
    
    let globalFunctions = OTIGlobalFunctions()
    let appDelegate = UIApplication.shared.delegate as! AppDelegate
    let userDefault = UserDefaults.standard

    var progressView = UIProgressView()
    var uploadProgress = 0.0
    var destPath = "/"
    var localFileName : String?
    var uploadedOnce = false
    var retryCounter = 0
    var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    
    override init() {
        super.init()
        appDelegate.oauthSwift.client.sessionFactory.delegate = self
    }
    
     // MARK: - Upload with OTI REST API
    func uploadFile(fileName: String) {
//        print("OTIUpload: uploadFile \(fileName)")
        
        if NetworkState.isConnected() {
            
            guard globalFunctions.oauthCredentials() else {
                DispatchQueue.main.async(execute: {() -> Void in
                    self.globalFunctions.simpleAlert(title: "Missing Credentials", message: "Cannot connect to server due to missing credentials. Restart the app to obtain new credentials.", viewController: self.globalFunctions.currentViewController()!)
                })
                return
            }
            
            var oauthHandle: OAuthSwiftRequestHandle!
            
            let fileManager = FileManager.default
            if let fileToUploadUrl = fileManager.urlForDocumentsDirectoryFile(fileName: fileName) {
                
                do {
                    let videoData = try Data(contentsOf: fileToUploadUrl)
                    let fileData = OAuthSwiftMultipartData(name: "file", data: videoData, fileName: fileName, mimeType: "multipart/form-data")
                    let multiparts = [fileData]
                    let parameters: OAuthSwift.Parameters = [ : ]
                    
                    self.registerBackgroundTask()
                    
                    oauthHandle = appDelegate.oauthSwift.client.postMultiPartRequest(OtiApiRequestUrl.UploadRecordedVideos, method: .POST, parameters: parameters , multiparts: multiparts)  { result in
                        switch result {
                        case .success( _):
                            
//                            print("Upload success")
                            
                            self.endBackgroundTask()
                            
                            // Update videoItem in recordedVideos array
                            for videoItem in self.appDelegate.recordedVideos where videoItem.fileName == fileName {
                                videoItem.uploaded = true
                                self.appDelegate.saveVideoArrays()
                            }
                            
                            // Save uploaded_once
                            self.userDefault.set(true, forKey: UserDefaultsKey.UploadedOnce)
                            self.userDefault.synchronize()
                            self.showUploadSuccessAlert()
                            
                            self.retryCounter = 0
                            
                        case .failure(let error):
                            
                            print("Upload error b3: \(error.description)")
                            
                            if self.retryCounter < 1 {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    // delay 0.3 sec
//                                    print("retrying upload after 0.3 sec")
                                    self.uploadFile(fileName: fileName)
                                    self.retryCounter += 1
                                }
                            }
                            else
                            {
//                                print("after else...")
                                DispatchQueue.main.async {
//                                    // Dismiss any alerts
//                                    if let alertController = self.globalFunctions.currentViewController() {
//                                        print("Dismissing alert")
//                                        if alertController is UIAlertController {
//                                            alertController.dismiss(animated: true, completion: nil)
//                                        }
//                                    } else {
//                                        print("No alerts!")
//                                    }
                                    self.showUploadErrorAlert(fileName: fileName, errorString: "OAuth upload error")
//                                    self.globalFunctions.oauthErrorAlert(error: error, viewController: self.globalFunctions.currentViewController()!)
                                    return
                                }
                                self.retryCounter = 0
                            }
                        }
                    }
                    showUploadStartedAlert(fileToUploadUrl)
                } catch (let error){
                    self.globalFunctions.simpleAlert(title: "File Error", message: "Error in file to upload: \(error.localizedDescription)", viewController: self.globalFunctions.currentViewController()!)
                }
            } else {
                DispatchQueue.main.async {() -> Void in
                    self.globalFunctions.simpleAlert(title: "Upload Error", message: "Request or upload URL error." , viewController: self.globalFunctions.currentViewController()!)
                }
            }
        } else {
            DispatchQueue.main.async {
                self.globalFunctions.noInternetAlert(viewController: self.globalFunctions.currentViewController()!)
            }
        }
    }
    
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        let uploadProgress:Float = Float(totalBytesSent) / Float(totalBytesExpectedToSend)
        DispatchQueue.main.async {() -> Void in
            self.progressView.progress = uploadProgress
        }
    }

    // MARK: - Helpers
    func registerBackgroundTask() {
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackgroundTask()
        }
        assert(backgroundTask != .invalid)
    }

    func endBackgroundTask() {
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    fileprivate func showUploadStartedAlert(_ fileToUploadUrl: URL) {
        DispatchQueue.main.async { () -> Void in
 
            self.appDelegate.setNetworkActivityIndicatorVisible(visible: true)
            self.progressAlert(title: "Upload started",
                               message: "Your video (\(self.globalFunctions.getFileSizeInMB(localFileUrl: fileToUploadUrl)) MB) is being uploaded to Online Tennis Instruction. You can close this dialog. The upload will safely continue in the background and you will be notified when it is complete.",
                viewController: self.globalFunctions.currentViewController()!)
        }
    }
    
    fileprivate func showUploadSuccessAlert() {
        DispatchQueue.main.async { () -> Void in
           
            self.appDelegate.setNetworkActivityIndicatorVisible(visible: false)
            self.globalFunctions.reloadDataInVideosTableView()
            
            // Dismiss alert if any
            if self.globalFunctions.isAlertPresent(viewController: self.globalFunctions.currentViewController()!) {
                self.globalFunctions.dismissCurrentAlert(viewController: self.globalFunctions.currentViewController()!, completion: {
                    self.globalFunctions.simpleAlert(title: "Video Uploaded", message: "Your video was successfully uploaded!", viewController: self.globalFunctions.currentViewController()!)
                })
            } else {
                self.globalFunctions.simpleAlert(title: "Video Uploaded", message: "Your video was successfully uploaded!", viewController: self.globalFunctions.currentViewController()!)
            }
        }
    }
    
//    fileprivate func showUploadErrorAlert(fileName: String, errorString: String) {
//        DispatchQueue.main.async { () -> Void in
//            self.appDelegate.setNetworkActivityIndicatorVisible(visible: false)
//            // Dismiss alert if any and then present error alert
//            if self.globalFunctions.isAlertPresent(viewController: self.globalFunctions.currentViewController()!) {
//                self.globalFunctions.dismissCurrentAlert(viewController: self.globalFunctions.currentViewController()!, completion: {
//                    self.globalFunctions.simpleAlert(title: "Upload Failed", message: "\(fileName) upload was not completed. Error: \(errorString). Please try again.", viewController: self.globalFunctions.currentViewController()!)
//                })
//            } else {
//                // Present error alert
//                self.globalFunctions.simpleAlert(title: "Upload Failed", message: "\(fileName) upload was not completed. Error: \(errorString). Please try again.", viewController: self.globalFunctions.currentViewController()!)
//            }
//        }
//    }
    
    fileprivate func showUploadErrorAlert(fileName: String, errorString: String) {
        DispatchQueue.main.async { () -> Void in
            self.appDelegate.setNetworkActivityIndicatorVisible(visible: false)
            // Dismiss any alerts and then present error alert
            while self.globalFunctions.isAlertPresent(viewController: self.globalFunctions.currentViewController()!) {
                self.globalFunctions.dismissCurrentAlert(viewController: self.globalFunctions.currentViewController()!, completion: nil)
            }
            self.globalFunctions.simpleAlert(title: "Upload Failed", message: "\(fileName) upload was not completed. Error: \(errorString). Please try again.", viewController: self.globalFunctions.currentViewController()!)
        }
    }
    
    func otiDestPath() -> String {
        
        var destinationPath = ""
        if var userMailAddress = userDefault.string(forKey: UserDefaultsKey.UserMail) {
            
            userMailAddress = userMailAddress.replacingOccurrences(of: "@", with: "_at_")
            userMailAddress = userMailAddress.replacingOccurrences(of: ".", with: "_dot_")
            destinationPath = self.destPath.appending(userMailAddress)
            
        } else {
            destinationPath = self.destPath.appending("unKnownUserName")
        }
        
        let date = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "_HH_mm_dd_MM_yyyy"
        let result = formatter.string(from: date)
        destinationPath = destinationPath.appending("\(result).mp4")
        return destinationPath
    }
    
    func uploadFileName() -> String {
        var fileName = "Recorded_video_"
        let date = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "HH_mm_dd_MM_yyyy"
        let result = formatter.string(from: date)
        fileName = fileName.appending("\(result).mp4")
        return fileName
    }
    
    func userCatalogKey() -> String {
        var userKey = ""
        if var userMailAddress = userDefault.string(forKey: UserDefaultsKey.UserMail) {
            
            // For test:
            // userMailAddress = "jambo.tut@gtest.not"
            
            userMailAddress = userMailAddress.replacingOccurrences(of: "@", with: "_at_")
            userMailAddress = userMailAddress.replacingOccurrences(of: ".", with: "_dot_")
            userKey = userMailAddress
            
        } else {
            userKey = "unKnownUserName"
        }
        return userKey
    }
    
    func presentUploadAlert(fileName: String, shownFromRecordingScene: Bool) {
        
        var alertMessage = "Please press 'Send Video' if you want to upload this video for review now."
        if shownFromRecordingScene {
            alertMessage = alertMessage.appending(" You may also upload it later (from the Videos screen).")
        }
        
        let videoSendAlert = UIAlertController(title: "Send Video?", message: alertMessage, preferredStyle: .alert)
        let sendAction = UIAlertAction(title: "Send Video", style: .default, handler: { (UIAlertAction) in
            
            // Send video to OTI
            self.globalFunctions.dispatchQueue().async { () -> Void in
                self.uploadFile(fileName: fileName)
            }
        })
        
        let cancelAction = UIAlertAction(title: "Later", style: .cancel, handler: { (UIAlertAction) in
            // Dismiss
        })
        
        videoSendAlert.addAction(sendAction)
        videoSendAlert.addAction(cancelAction)
        
        // Dismiss alert if any, present error alert
        if self.globalFunctions.isAlertPresent(viewController: globalFunctions.currentViewController()!) {
            self.globalFunctions.dismissCurrentAlert(viewController: globalFunctions.currentViewController()!, completion: {
                    self.globalFunctions.currentViewController()?.present(videoSendAlert, animated: true, completion: nil)
                })
        } else {
            globalFunctions.currentViewController()?.present(videoSendAlert, animated: true, completion: nil)
        }
    }
    
    func progressAlert(title : String, message : String, viewController : UIViewController) {
        
        let progressAlertVC = UIAlertController(title: title, message: message, preferredStyle: .alert)
        let closeAction = UIAlertAction(title: "Close", style: .cancel, handler: nil)
        progressAlertVC.addAction(closeAction)
        
        // Set up progress view (for use in alert)
        let margin:CGFloat = 0.0
        let rect = CGRect(x: margin, y: 143.0, width: 270, height: 2.0)
        progressView = UIProgressView(frame: rect)
        
        viewController.present(progressAlertVC, animated: true, completion:  {
            // Add progressbar after alert is shown
            progressAlertVC.view.addSubview(self.progressView)
        })
    }
}

extension FileManager {
    
    func fileSizeAtPath(path: String) -> Int {
        var fSize = 0
        do {
            let attr: NSDictionary = try FileManager.default.attributesOfFileSystem(forPath: path) as NSDictionary
            fSize = Int(attr.fileSize())
        } catch {
            print(error.localizedDescription)
        }
        return fSize
    }
}
