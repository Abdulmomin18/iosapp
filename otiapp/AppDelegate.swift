//
//  AppDelegate.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-10-31.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import Firebase
import OAuthSwift

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var globalFunctions: OTIGlobalFunctions? = nil
    let userDefault = UserDefaults.standard
    let persistentCookieNames = ["ot", "wo", "_g", "my", "WL", "wl", "lo", "sm", "PH", "wp"]
    
    var window: UIWindow?
    var offLineMode = false
    var activityIndicatorSetVisibleCount = 0
    var videoReviewDownloadInProgress = false
    
    var downloadedCourseVideos = [DownLoadedCourseVideo]()
    var filePathForCourseVideos : String {
        let cachesDirURL = URL(string: FileManager.cachesDir())
        return (cachesDirURL?.appendingPathComponent(KeyPaths.CourseVideosArray).path)!
    }
    
    var recordedVideos = [RecordedVideo]()
    var filePathForRecordedVideos : String {
        let docDirURL = URL(string: FileManager.documentsDir())
        return (docDirURL?.appendingPathComponent(KeyPaths.VideosArray).path)!
    }
    
    var videoReviews = [VideoReview]()
    var filePathForVideoReviews : String {
        let docDirURL = URL(string: FileManager.cachesDir())
        return (docDirURL?.appendingPathComponent(KeyPaths.VideoReviewsArray).path)!
    }
    
    var videoReviewsOnHost = [String]()
    
    var oauthSwift: OAuth1Swift!
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        
        self.globalFunctions = OTIGlobalFunctions()
        
        // Get stored videos
        if let recordedStrokeVideos = NSKeyedUnarchiver.unarchiveObject(withFile: filePathForRecordedVideos) as? [RecordedVideo] {
            self.recordedVideos = recordedStrokeVideos
        }
        if let courseVideos = NSKeyedUnarchiver.unarchiveObject(withFile: filePathForCourseVideos) as? [DownLoadedCourseVideo] {
            self.downloadedCourseVideos = courseVideos
        }
        if let reviewedVideos = NSKeyedUnarchiver.unarchiveObject(withFile: filePathForVideoReviews) as? [VideoReview] {
            self.videoReviews = reviewedVideos
            
            // TODO: remove after test
//           self.videoReviews.removeAll()
//           NSKeyedArchiver.archiveRootObject(videoReviews, toFile:  filePathForVideoReviews)
            //
        }
        
        self.offLineMode = self.downloadedCourseVideos.count + self.recordedVideos.count + self.videoReviews.count > 0
        
        // Set user agent that distinguishes app usage from Safari usage
        self.userDefault.register(defaults: ["UserAgent": self.globalFunctions!.versionAndBuildString(option: .agentString)])
        
        // Create an OAuth1Swift instance and retain it
        oauthSwift = OAuth1Swift(
            consumerKey:    Constants.OAuthConsumerKey,
            consumerSecret: Constants.OAuthConsumerSecret,
            requestTokenUrl: Constants.OTIContent + "/" + "oauth1/request",
            authorizeUrl:    Constants.OTIContent + "/" + "oauth1/authorize",
            accessTokenUrl:  Constants.OTIContent + "/" + "oauth1/access"
        )
        #if DEBUG
        oauthSwift.client.sessionFactory.delegate = self
        #endif
        
        FirebaseApp.configure()
        return true
    }
    
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        
        if let presentedViewController = self.topMostViewController() {
            let className = String(describing: type(of: presentedViewController))            
            if className == "AVFullScreenViewController" {
                return .allButUpsideDown
            }
        }
       
        if UIDevice.current.model == "iPhone" {
            return .portrait
        } else {
            return .all
        }
    }
    
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        
//        print("in background handleEventsForBackgroundURLSession: \(identifier)")
        
        // Handle background up- and down-loading
//        self.globalFunctions!.backgroundCompletionHandler = completionHandler

    }
    
    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and invalidate graphics rendering callbacks. Games should use this method to pause the game.
        
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
        self.saveVideoArrays()
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the active state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
        
      // print("applicationDidBecomeActive - checking email...")
        
        if self.userDefault.object(forKey: UserDefaultsKey.UserMail) != nil {
    //        print("User has email!")
            // Check if user has any video reviews
            if globalFunctions!.oauthCredentials() {
                globalFunctions!.listVideoReviewsOnHostAndAct(newReviewsOnly: true)
            }
        } else {
     //       print("User does not have email!")
        }
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
        self.saveVideoArrays()
    }
    
    // MARK: - Helpers
    func saveVideoArrays() {
        let saveResultRecVideos = NSKeyedArchiver.archiveRootObject(recordedVideos, toFile: filePathForRecordedVideos)
        let saveResultCourseVideos = NSKeyedArchiver.archiveRootObject(downloadedCourseVideos, toFile: filePathForCourseVideos)
        let saveResultVideoReviews = NSKeyedArchiver.archiveRootObject(videoReviews, toFile:  filePathForVideoReviews)

        if !saveResultRecVideos || !saveResultCourseVideos || !saveResultVideoReviews {
            print("Error saving videos")
        }
    }
    
    func setNetworkActivityIndicatorVisible(visible: Bool) {
        
        if visible {
            activityIndicatorSetVisibleCount += 1
        } else {
            activityIndicatorSetVisibleCount -= 1
        }
        
        // If you have more closes than opens, make sure not to enter into minus numbers
        if activityIndicatorSetVisibleCount < 0 {
            activityIndicatorSetVisibleCount = 0
        }
        UIApplication.shared.isNetworkActivityIndicatorVisible = activityIndicatorSetVisibleCount > 0
    }
    
    func topMostViewController() -> UIViewController? {
        let topController = UIApplication.shared.keyWindow?.rootViewController
        return topController?.presentedViewController ?? nil
    }
}

#if DEBUG
extension AppDelegate: URLSessionDelegate {
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(URLSession.AuthChallengeDisposition.useCredential, URLCredential(trust: challenge.protectionSpace.serverTrust!))
    }
}
#endif
