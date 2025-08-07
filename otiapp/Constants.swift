//
//  Constants.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-01.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation

#if RELEASE
let API_ENDPOINT = "https://content.onlinetennisinstruction.com"
#elseif STAGING
let API_ENDPOINT = "https://staging.onlinetennisinstruction.com"
#else
let API_ENDPOINT = "https://develop.onlinetennisinstruction.com"
#endif

struct Constants {
    
    static let OAuthConsumerKey = "f1Aj0Eh75juO"
    static let OAuthConsumerSecret = "GZ8DOSJSOG5oVnjHqqgNYPPwicuivAC0k4pZHyxb94BvkglM"
    static let DelayTimerSoundsOn = false
//    static let IdNotFound = "kIdNotFound"
    static let OTIRestApiCallBackUrl = "oauth-swift://oauth-callback/oti"
    static let OTIContent = API_ENDPOINT
    static let OTILogout = API_ENDPOINT + "/wp-login.php?action=logout&redirect_to=wp-login.php"
    static let OAuthCredentialsOTI = "kOAuthCredentialsOTI"
}

struct UserDefaultsKey {
    static let AppLaunch = "kAppHasLaunchedOnce"
    static let VideoRecorderShownOnce = "kVideoRecorderShownOnce"
    static let VideosShownOnce = "kVideosShownOnce"
    static let UploadedOnce = "kUploadedOnce"
    static let UserMail = "kUserMail"
    static let StaySignedIn = "kStaySignedIn"
    static let Password = "kPassword"
    static let UserName = "kUserName"
    static let SequentialNumber = "kSequentialNumber"
    static let RecordedVideosArray = "kRecordedVideosArray"
    static let DelayTimerSet = "kDelayTimerSet"
    static let DoNotShowVideoAlertAgain = "kDoNotShowVideoAlertAgain"
}

struct KeyPaths {
    static let rate = "rate"
    static let VideosArray = "videosArray"
    static let CourseVideosArray = "coursesArray"
    static let VideoReviewsArray = "reviewsArray"
    static let DownLoadedVideoReviewsArray = "downloadedReviewsArray"
}

struct ViewControllerNames {
    static let VideoRecorder = "kVideoRecorder"
    static let VideosTable = "kVideosTable"
}

struct SegueNames {
    static let BackToVideoRecorderViewController = "BackToVideoRecorderViewController"
    static let BackToVideosTableViewController = "BackToVideosTableViewController"
}

struct OTIColors {
    static let Yellow = UIColor(red: 244.0/255.0, green: 228.0/255.0, blue: 55.0/255.0, alpha: 1.0)
    static let Grey = UIColor(red: 97.0/255.0, green: 97.0/255.0, blue: 97.0/255.0, alpha: 1.0)
    static let Green = UIColor(red: 122.0/255.0, green: 92.0/255.0, blue: 42.0/255.0, alpha: 1.0)
}

enum Status : String {
    case Unknown = "Unknown"
    case DownloadComplete = "DownloadComplete"
    case DownloadInitiated = "DownloadInitiated"
    case DownloadInterrupted = "DownloadInterrupted"
    case UploadComplete = "UploadComplete"
    case UploadInitiated = "UploadInitiated"
    case UploadInterrupted = "UploadInterrupted"
    case Shown = "Shown"
    case NoCamera = "NoCamera"
    case CameraAndMicrophoneEnabled = "CameraAndMicrophoneEnabled"
    case CameraNotEnabled = "CameraNotEnabled"
    case MicrophoneNotEnabled = "MicrophoneNotEnabled"
}

enum VideoType : String {
    case DownLoadedCourse  = "DownLoadedCourse"
    case VideoReview = "VideoReview"
    case RecordedVideo = "RecordedVideo"
}

struct OtiApiRequestUrl {
    static let GetVideoReviews = API_ENDPOINT + "/wp-json/oti-api/1.0/users/current/video-reviews"
    static let GetCurrentUser = API_ENDPOINT + "/wp-json/oti-api/1.0/users/current"
    static let OAuthLogin = API_ENDPOINT + "/wp-json/oti-api/1.0/oauth1/login"
    static let UploadRecordedVideos = API_ENDPOINT +  "/wp-json/oti-api/1.0/users/current/recorded-videos"
    static let CallBackUrl = Constants.OTIRestApiCallBackUrl
}

enum OtiApiRequest : String {
    case OTILogin = "OTILogin"
    case GetVideoReview = "GetVideoReview"
    case PostRecordedVideo = "PostRecordedVideo"
}

enum StrokeType : String {
    case Forehand = "Forehand"
    case Backhand = "Backhand"
    case BackhandSlice = "BackhandSlice"
    case Volley = "Volley"
    case Serve = "Serve"
    case Overhead = "Overhead"
}

