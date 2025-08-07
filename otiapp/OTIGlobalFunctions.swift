//
//  OTIGlobalFunctions.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-06.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation
import UIKit
import KeychainSwift
import OAuthSwift
import Alamofire

enum VersionStringDisplay {
    case infoString
    case agentString
}

class OTIGlobalFunctions : NSObject {
    
    let appDelegate = UIApplication.shared.delegate as! AppDelegate
    let userDefault = UserDefaults.standard
    var downloadStarts = 0
    var folderButton: UIBarButtonItem?
    var videoReviewListDownloadRetryCounter = 0
    var videoReviewDownloadRetryCounter = 0
    var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    
    // MARK: - General methods
    func dismissCurrentAlert(viewController : UIViewController, completion: (() -> Void)?) {
        
//        let vcClass = String(describing: type(of: viewController))
//        if vcClass == "UIAlertController" {
//            viewController.dismiss(animated: true, completion: completion)
//        }
        
        if let presentedViewController = viewController.presentedViewController {
            let className = String(describing: type(of: presentedViewController))
            if className == "UIAlertController" {
                presentedViewController.dismiss(animated: true, completion: completion)
            }
        }
    }
    
    func isAlertPresent(viewController : UIViewController) -> Bool {
        
        let vcClass = String(describing: type(of: viewController))
        if vcClass == "UIAlertController" {
            return true
        }
        
        if let presentedViewController = viewController.presentedViewController {
            let className = String(describing: type(of: presentedViewController))
            if className == "UIAlertController" {
                return true
            }
        }
        return false
    }
    
    func simpleAlert(title : String, message : String, viewController : UIViewController) {
        let alertVC = UIAlertController(title: title, message: message, preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: nil)
        alertVC.addAction(okAction)
        viewController.present(alertVC, animated: true, completion: nil)
    }
    
    func noInternetAlert(viewController : UIViewController) {
        let alertVC = UIAlertController(title: "No Internet Connection", message: "Make sure your device is connected to the internet.", preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: nil)
        alertVC.addAction(okAction)
        viewController.present(alertVC, animated: true, completion: nil)
    }
    
    func oauthErrorAlert(error : Error, viewController : UIViewController) {
        
        var messageString = "Something went wrong when interacting with the OTI server. Error message: "
        
        if let errorType = error as? OAuthSwiftError {
            if let underlyingErrorMessage = errorType.underlyingError?.localizedDescription {
                messageString += underlyingErrorMessage
            } else {
                messageString = error.localizedDescription
            }
        }
        
        let alertVC = UIAlertController(title: "OTI API Error", message: messageString, preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: nil)
        alertVC.addAction(okAction)
        viewController.present(alertVC, animated: true, completion: nil)
    }
    
    func sequenceNumber() -> Int {
        
        let storedSequenceNumber = self.userDefault.integer(forKey: UserDefaultsKey.SequentialNumber)
        self.userDefault.set(storedSequenceNumber + 1, forKey: UserDefaultsKey.SequentialNumber)
        self.userDefault.synchronize()
        
        return storedSequenceNumber + 1
    }
    
    func dispatchQueue() -> DispatchQueue {
        return DispatchQueue.global(qos: .default)
    }
    
    func alwaysAudio() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print(error)
        }
    }
    
    func versionAndBuildString(option: VersionStringDisplay ) -> String {
        
        guard let version = Bundle.main.releaseVersionNumber,
            let build = Bundle.main.buildVersionNumber else {
                return "Version and build not available"
        }
        var versionAndBuildString = ""
        if option == .infoString {
            versionAndBuildString = "V "
            versionAndBuildString = versionAndBuildString.appending(version)
            versionAndBuildString = versionAndBuildString.appending(" (\(build))")
        } else if option == .agentString {
            let ver = version.replacingOccurrences(of: ".", with: "")
            versionAndBuildString = "OTI_ios_app_v\(ver)_\(build)"
        }
        return versionAndBuildString
    }
    
    func currentViewController() -> UIViewController? {
        guard let vc = UIApplication.shared.keyWindow?.rootViewController else {
            print("No view controller to present alert in.")
            return nil
        }
        
        // TODO: instantiate web view if current view cotroller is NOT a web view?
        
        let className = String(describing: type(of: vc))
        if className == "OTINavigationController" {
            let navVC = vc as! UINavigationController
            return navVC.visibleViewController!
        } else {
            return vc
        }
    }
    
    func getFileSizeInMB(localFileUrl: URL?) -> String {
        var fileSizeInMBString = "..."
        do {
            if let fileURL = localFileUrl {
                let localPath = fileURL.path
                let attr: NSDictionary = try FileManager.default.attributesOfItem(atPath: localPath) as NSDictionary
                fileSizeInMBString = String(format: "%.f", Double(attr.fileSize())/1024.0/1024.0)
            }
        } catch {
            self.simpleAlert(title: "File Error", message: "Could not retrieve file attributes." , viewController: self.currentViewController()!)
        }
        return fileSizeInMBString
    }
    
    // MARK: - video review methods
    func fileExistOnHost(filename: String) -> Bool {
        
        if self.appDelegate.videoReviewsOnHost.contains(filename) {
            return true
        }
        return false
    }
    
    func listVideoReviewsOnHostAndAct(newReviewsOnly: Bool) {
        
//        print(#function + " returning")
//        return
        
        if !NetworkState.isConnected() {
            return // Fail silently
        }
        
        // Return if download already in progress
        if appDelegate.videoReviewDownloadInProgress {return}
        
        // Check if any video reviews for this user
        appDelegate.oauthSwift.client.get(OtiApiRequestUrl.GetVideoReviews) { result in
            switch result {
            case .success(let response):
                
                // Reset videoReviewsOnHost array
                self.appDelegate.videoReviewsOnHost.removeAll()
                
                let jsonData = response.data
                do {
                    if let json = try JSONSerialization.jsonObject(with: jsonData, options: .allowFragments) as? [[String : Any]] {
                        for dict in json {
                            // Need key, name, size?, strokeType, lastModifies?
                            if let videoKey = dict["key"] as? String,
                                //                                let vieoReview = dict["videoReview"] as? [String : Any],
                                let file = dict["file"] as? [String : Any], let fileName =  file["name"] as? String,
                                //                                let strokeType = vieoReview["strokeType"] as? String,
                                let dateString = file["lastModified"] as? String {
                                //                                print("videoKey: \(videoKey), vieoReview: \(vieoReview), file: \(fileName), name: \(fileName), strokeType: \(strokeType), lastModified: \(dateString)")
                                let fileURL = URL(fileURLWithPath: videoKey)
                                if fileURL.lastPathComponent.contains(".mp4") || fileURL.lastPathComponent.contains(".mov")  {
                                    self.appDelegate.videoReviewsOnHost.append(fileURL.lastPathComponent)
                                    let resultArray = self.appDelegate.videoReviews.filter { $0.fileName == fileName } // fileURL.lastPathComponent
                                    self.appDelegate.oauthSwift.client.get(OtiApiRequestUrl.GetVideoReviews + "/" + fileName + "/download") { result in
                                        switch result {
                                        case .success(let response):
                                            let jsonData = response.data
                                            do {
                                                if let videoFileUrl = try JSONSerialization.jsonObject(with: jsonData, options: .allowFragments) as? String {
                                                    
                                                    // Download file
                                                    // TODO: explain...
                                                    if newReviewsOnly {
                                                        if resultArray.isEmpty
                                                        {
                                                            self.downLoadVideoReview(downLoadUrlString: videoFileUrl, fileName: fileName, dateString: dateString)
                                                        }
                                                    } else {
                                                        if resultArray[0].existsLocally == false
                                                        {
                                                            self.downLoadVideoReview(downLoadUrlString: videoFileUrl, fileName: fileName, dateString: dateString)
                                                        }
                                                    }
                                                }
                                            } catch {
                                                print("json error (video download url): \(error)")
                                            }
                                        case .failure(let error):
//                                            print("Error downloading video review list: \(error)")
                                            self.oauthErrorAlert(error: error, viewController: self.currentViewController()!)
                                        }
                                    }
                                }
                            }
                        }
                    }
                } catch  {
                    print("json error (video reviews list): \(error)")
                }
            case .failure(let error):
                if error._code == NSURLErrorTimedOut {
                    if self.videoReviewListDownloadRetryCounter < 3 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            // delay 0.3 sec
                            // print("retrying list download after 0.3 sec")
                            self.listVideoReviewsOnHostAndAct(newReviewsOnly: newReviewsOnly)
                            self.videoReviewListDownloadRetryCounter += 1
                        }
                    } else {
                        // print("Error downloading video review list: \(error)")
                        self.videoReviewListDownloadRetryCounter = 0
                    }
                } else {
                    self.simpleAlert(title: "Error downloading video review", message: "Something went wrong. Please try again.", viewController: self.currentViewController()!)
                }
            }
        }
    }
    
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
    
    fileprivate func adjustDownloadIndicators() {
        DispatchQueue.main.async {
            self.downloadStarts -= 1
            if self.downloadStarts == 0 {
                self.appDelegate.setNetworkActivityIndicatorVisible(visible: false)
                self.appDelegate.videoReviewDownloadInProgress = false
                self.changeShowVideosButtonImageInOTIViewController(imageName: "folder", animate: false)
            }
            self.reloadDataInVideosTableView()
        }
    }
    
    fileprivate func downLoadVideoReviewRetry(downLoadUrlString: String, fileName: String, dateString: String, error: Error) {
        if self.videoReviewDownloadRetryCounter < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                // delay 0.3 sec
//                print("retrying review download after 0.3 sec: time \(self.videoReviewDownloadRetryCounter)")
                self.downLoadVideoReview(downLoadUrlString: downLoadUrlString, fileName: fileName, dateString: dateString)
                self.videoReviewDownloadRetryCounter += 1
            }
        } else {
            self.adjustDownloadIndicators()
            self.simpleAlert(title: "Error downloading video review", message: "Please try again.", viewController: self.currentViewController()!)
            self.videoReviewDownloadRetryCounter = 0
        }
    }
    
    func downLoadVideoReview(downLoadUrlString: String, fileName: String, dateString: String) {
     //   print(#function + ": \(fileName)")
        
        DispatchQueue.main.async {
            if self.downloadStarts == 0 {
                self.appDelegate.setNetworkActivityIndicatorVisible(visible: true)
                self.changeShowVideosButtonImageInOTIViewController(imageName: "folder_refresh", animate: true)
            }
            self.downloadStarts += 1
            self.appDelegate.videoReviewDownloadInProgress = true
        }
        
        self.registerBackgroundTask()
        
        let destination: DownloadRequest.Destination = {_,_ in
            let cachesURL = FileManager.cachesDir()
            let tempURL = URL(fileURLWithPath: cachesURL)
            let downloadingFileURL = tempURL.appendingPathComponent(fileName)
            return (downloadingFileURL, [.removePreviousFile])
        }
        
        AF.download(URL(string: downLoadUrlString)!, to: destination)
            .validate(statusCode: 200..<299)
            //            .downloadProgress(closure: { progress in
            //                print("progress: \(fileName): \(progress.fractionCompleted)")
            //            })
            //            .response { result in
            //
            //                print("result: \(result)")
            //
            //            }
            .responseData { response in
                
                switch (response.result) {
                case .success:
                    if response.error == nil {
                        
                        self.endBackgroundTask()
                        
                        // Update array if exist previously else create new item
                        if self.appDelegate.videoReviews.contains(where: {$0.fileName == fileName}) {
                            
                            let videoItem = self.appDelegate.videoReviews.filter {$0.fileName == fileName}.first
                            if videoItem != nil {
                                videoItem!.existsLocally = true
                            }
                        } else {
                            let videoReview = VideoReview(date: self.stringToDate(dateString: dateString), fileName: fileName)
                            //                        videoReview.strokeType = TODO: add strokeType
                            
                            self.appDelegate.videoReviews.append(videoReview)
                        }
                        self.appDelegate.videoReviews.sort {
                            $0.fileName!.compare($1.fileName!, options: .numeric) == .orderedAscending
                        }
                        self.appDelegate.saveVideoArrays()
                        
                    } else {

                        guard let reqResponse = response.response else { return } // Returning silently
                        
                        if reqResponse.statusCode == 403 {
                            self.simpleAlert(title: "Error downloading video review", message: "Access to the video review file was denied, the download request has probably expired. Please try again.", viewController: self.currentViewController()!)
                            return
                        } else {
                            guard let errorMessage = response.error?.localizedDescription else {
                                
                                self.simpleAlert(title: "Error downloading video review", message: "Something went wrong. Please try again.", viewController: self.currentViewController()!)
                                return
                            }
                            self.simpleAlert(title: "Error downloading video review", message: "Error message: \(errorMessage) Please try again.", viewController: self.currentViewController()!)
                        }
                    }
                    self.adjustDownloadIndicators()
                    
                case .failure(let error):
                    if error._code == NSURLErrorTimedOut {
                        self.downLoadVideoReviewRetry(downLoadUrlString: downLoadUrlString, fileName: fileName, dateString: dateString, error: error)
                    }
                }
        }
    }
    
    func stringToDate(dateString: String) -> Date {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'+00:00'"
        
        guard let reviewDate = dateFormatter.date(from: dateString) else {
//            print ("Error in dateString")
            return Date()
        }
        
        return reviewDate
    }

    func reloadDataInVideosTableView() {
//        print(#function)
        if let videoVC = self.currentViewController() {
            if videoVC.isKind(of: VideosViewController.self) {
                let videoV = self.currentViewController() as! VideosViewController
                videoV.videosTableView.reloadData()
            }
        }
    }
    
    func changeShowVideosButtonImageInOTIViewController(imageName: String, animate: Bool) {
        if let OTIVC = self.currentViewController() {
            if OTIVC.isKind(of: OTIViewController.self) {
                let vc = self.currentViewController() as! OTIViewController
                if animate {
                    folderButton = vc.navigationItem.rightBarButtonItems?.removeFirst()
                    let button = UIButton(frame: CGRect(x: 0, y: 0, width: 48, height: 48))
                    button.setImage(UIImage(named: imageName), for: .normal)
                    button.addTarget(vc, action: #selector(vc.showVideos), for: .touchUpInside)
                    vc.navigationItem.rightBarButtonItems?.insert(UIBarButtonItem(customView: button), at: 0)
                    UIView.animate(withDuration: 0.3, delay: 0.0, options: [.repeat, .curveLinear, .allowUserInteraction], animations: {
                        vc.navigationItem.rightBarButtonItem?.customView?.transform = CGAffineTransform(rotationAngle: CGFloat.pi)
                        vc.view.layoutIfNeeded()
                    }, completion: nil)
                } else {
                    if vc.showVideosButtonSave != nil {
                        vc.navigationItem.rightBarButtonItems?.removeFirst()
                        vc.navigationItem.rightBarButtonItems?.insert(vc.showVideosButtonSave!, at: 0)
                    } 
                }
            }
        }
    }
    
    
    // MARK: - OAuth methods
    func oauthCredentials() -> Bool {
     //   print(#function)
        let keychain = KeychainSwift()
        if let oToken = keychain.get("OTI_token"), let oTokenSecret = keychain.get("OTI_token_secret") {
            appDelegate.oauthSwift.client.credential.oauthToken = oToken
            appDelegate.oauthSwift.client.credential.oauthTokenSecret = oTokenSecret
            
            return true
        }
        return false
    }
    
    func storeUserEmail() {
    //    print(#function + ": getting user email...")
        if NetworkState.isConnected() { // Fail silently if no network
            if self.oauthCredentials() {  // Sets credentials
                appDelegate.oauthSwift.client.get(OtiApiRequestUrl.GetCurrentUser) { result in
                    switch result {
                    case .success(let response):
                        let jsonData = response.data
                        do {
                            guard let json = try JSONSerialization.jsonObject(with: jsonData, options: .allowFragments) as? [String:AnyObject] else {
                                return
                            }
                            let userEmail = json["email"] as! String
                            self.userDefault.set(userEmail, forKey: UserDefaultsKey.UserMail)
                            self.userDefault.synchronize()
                            
                            // Get video reviews if none have been fetched
                            if self.appDelegate.videoReviews.isEmpty {
                                if self.oauthCredentials() {
                                    self.listVideoReviewsOnHostAndAct(newReviewsOnly: true)
                                }
                            }
                        } catch {
                            print("storeUserEmail error")
                        }
                    case .failure(let error):
                        if let vc = self.currentViewController() {
                            self.oauthErrorAlert(error: error, viewController: vc)
                        } else {
                            print("No view controller...")
                        }
                    }
                }
            } else {
                print("No access token!!!")
            }
        }
    }
}

    extension String {
        func lastWord(separator: String) -> String {
            let words = self.components(separatedBy: separator)
            return words.last!
        }
        func firstWord(separator: String) -> String {
            let words = self.components(separatedBy: separator)
            return words.first!
        }
    }


