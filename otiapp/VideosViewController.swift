//
//  VideosViewController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-11-22.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation
import UIKit
import AVKit

class VideosViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, AVPlayerViewControllerDelegate {
    
    @IBOutlet var videosTableView: UITableView!
    @IBOutlet weak var infoOverlayView: UIView!
    @IBOutlet weak var infoOverlayButton: UIBarButtonItem!
    @IBOutlet weak var whiteBackgroundView: UIImageView!
    
    let appDelegate = UIApplication.shared.delegate as! AppDelegate
    let userDefault = UserDefaults.standard
    let fileManager = FileManager.default
    let otiUpload = OTIUpload()
    let otiGlobalFunctions = OTIGlobalFunctions()
    var downloadButton: UIButton?
    var selectedRow : IndexPath? = nil

    override func viewDidLoad() {
        super.viewDidLoad()

        self.otiGlobalFunctions.alwaysAudio()
        self.navigationController?.setNavigationBarHidden(false, animated: false)
        self.videosTableView.delegate = self
        
        let videosShowedOnce = userDefault.bool(forKey: UserDefaultsKey.VideosShownOnce)
        if videosShowedOnce {
            self.infoOverlayButton.image = UIImage(named: "info_open")
            self.infoOverlayView.isHidden = true
            self.whiteBackgroundView.isHidden = true
        } else {
            self.infoOverlayButton.image = UIImage(named: "info_close")
            self.infoOverlayView.isHidden = false
            self.whiteBackgroundView.isHidden = false
            userDefault.set(true, forKey: UserDefaultsKey.VideosShownOnce)
            userDefault.synchronize()
        }
        
        NotificationCenter.default.addObserver(self, selector: #selector(animateRefreshButtonIf), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        self.navigationController?.navigationBar.titleTextAttributes = [NSAttributedString.Key.foregroundColor: OTIColors.Grey]
        self.navigationController?.navigationBar.tintColor = OTIColors.Grey
     
        self.videosTableView.reloadData()
    }
    
    override func viewDidAppear(_ animated: Bool) {
//        print("function: \(#function)")
        
        guard self.downloadButton != nil else {
            return
        }
        
        if appDelegate.videoReviewDownloadInProgress && !self.downloadButton!.isHidden {
//            print("Animating!!")
            self.animateRefreshButton()
//            UIView.animate(withDuration: 0.3, delay: 0.0, options: [.repeat, .curveLinear], animations: {
//                self.downloadButton!.transform = CGAffineTransform(rotationAngle: CGFloat.pi)
//            }, completion: nil)
        } else if !appDelegate.videoReviewDownloadInProgress && !self.downloadButton!.isHidden {
//            print("Not animating!!")
            self.downloadButton!.layer.removeAllAnimations()
        }
        
//        self.animateRefreshButton()

    }
    
    // MARK: - Actions
    @IBAction func handleLongPress(_ sender: UILongPressGestureRecognizer) {
        
        var videoNameTextField: UITextField?
        let p = sender.location(in: self.videosTableView)
        
        guard let indexPath = self.videosTableView.indexPathForRow(at: p) else {
            return }
        
        if indexPath.section == 1  { // Recorded videos section only
            if (sender.state == .began) {
                let videoItem = self.appDelegate.recordedVideos[indexPath.row]
                let alert = UIAlertController(title: "Edit Video Name", message: "Enter a new name for '\(videoItem.displayName ?? "video")' below", preferredStyle: .alert)
                alert.addTextField { (videoName) in
                    videoNameTextField = videoName
                    videoNameTextField!.placeholder = "<Enter new video name here>"
                }
                alert.addAction(UIAlertAction(title: "Update", style: .default, handler: { (updateAction) in
                    if !videoNameTextField!.text!.trimmingCharacters(in: .whitespaces).isEmpty {
                        videoItem.displayName = videoNameTextField?.text
                        self.videosTableView.reloadRows(at: [indexPath], with: .fade)
                    }
                }))
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
                self.present(alert, animated: false)
            }
        }
    }
 
    @IBAction func infoOverlayTapped(_ sender: UITapGestureRecognizer) {
        self.infoOverlayView.isHidden = true
        self.whiteBackgroundView.isHidden = true
    }
    
    @IBAction func infoOverlayButtonPressed(_ sender: UIBarButtonItem) {
        
        if (self.infoOverlayView.isHidden) {
            UIView.animate(withDuration: 0.4, animations: {
                self.infoOverlayView.alpha = 0.7
                self.infoOverlayView.isHidden = false
                self.whiteBackgroundView.isHidden = false
            })
            infoOverlayButton.image = UIImage(named: "info_close")
            
        } else {
            
            UIView.animate(withDuration: 0.4, animations: {
                self.infoOverlayView.alpha = 0.0
                self.infoOverlayView.isHidden = true
                self.whiteBackgroundView.isHidden = true
            })
            
            infoOverlayButton.image = UIImage(named: "info_open")
        }
    }
    
    @objc func animateRefreshButtonIf() {
//        print(#function + "from Notification")
        
        guard self.downloadButton != nil else {
//            print("returning at guard in ...If")
            return
        }
        
        if appDelegate.videoReviewDownloadInProgress && !self.downloadButton!.isHidden {
//            print("Animating!!")
            self.animateRefreshButton()
        } else if !appDelegate.videoReviewDownloadInProgress && !self.downloadButton!.isHidden {
//            print("Not animating!!")
            self.downloadButton!.layer.removeAllAnimations()
        }
    }
    
    func animateRefreshButton() {
//        print(#function)
        
        guard self.downloadButton != nil else {
//            print("returning at guard in ...")
            return
        }
        
        UIView.animate(withDuration: 0.3, delay: 0.0, options: [.repeat, .curveLinear], animations: {
            self.downloadButton!.transform = CGAffineTransform(rotationAngle: CGFloat.pi)
        }, completion: nil)
        
        
    }

    @objc func refreshButtonTapped(sender: UIButton) {
      
        // Alert user - "Do you want to refresh video reviews list?"
        let videoReviewsAlert = UIAlertController(title: "Download video review(s)?", message: "You have one or more video reviews to download.", preferredStyle: .alert)
        let downLoadAction = UIAlertAction(title: "Download", style: .default) { (alert) in
            // Download review videos that are not locally present.
            self.animateRefreshButton()
            if self.userDefault.object(forKey: UserDefaultsKey.UserMail) != nil {
                self.otiGlobalFunctions.listVideoReviewsOnHostAndAct(newReviewsOnly: false)
            }
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel, handler: nil)
        videoReviewsAlert.addAction(downLoadAction)
        videoReviewsAlert.addAction(cancelAction)
        self.present(videoReviewsAlert, animated: true, completion: nil)
    }

    // MARK: - Table view
    func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        
        var rowsInSection = 0
        
        switch section {
        case 0:
            rowsInSection = appDelegate.videoReviews.count
        case 1:
            rowsInSection = appDelegate.recordedVideos.count
        case 2:
            rowsInSection = appDelegate.downloadedCourseVideos.count
        default: ()
//            print("numberOfRowsInSection Error")
        }
        return rowsInSection
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        var cell = UITableViewCell()
        
        switch indexPath.section {
        case 0:
            cell = tableView.dequeueReusableCell(withIdentifier: "VideoReviewCell", for: indexPath)
            let videoItem = appDelegate.videoReviews[indexPath.row]
            let date = videoItem.date?.tableFormatted
            cell.textLabel?.text = videoItem.displayName
            cell.detailTextLabel?.text = date
            let fileSize = self.otiGlobalFunctions.getFileSizeInMB(localFileUrl: fileManager.urlForVideoFile(videoItem: videoItem))
            cell.detailTextLabel?.text?.append(" (\(fileSize) MB)")
            
            if videoItem.existsLocally {
                cell.textLabel?.alpha = 1.0
                cell.detailTextLabel?.alpha = 1.0
                cell.imageView?.image = UIImage(named: "video_camera_green")}
            else if !videoItem.existsLocally || fileManager.urlForVideoFile(videoItem: videoItem) == nil {
                cell.imageView?.image = UIImage(named: "video_camera_grey_wire")
                cell.textLabel?.alpha = 0.5
                cell.detailTextLabel?.alpha = 0.5
            }

        case 1:
            cell = tableView.dequeueReusableCell(withIdentifier: "RecordedVideoCell", for: indexPath)
            let videoItem = appDelegate.recordedVideos[indexPath.row]
            let date = videoItem.date?.tableFormatted
            cell.textLabel?.text = videoItem.displayName
            cell.detailTextLabel?.text = date
            let fileSize = self.otiGlobalFunctions.getFileSizeInMB(localFileUrl: fileManager.urlForVideoFile(videoItem: videoItem))
            cell.detailTextLabel?.text?.append(" (\(fileSize) MB)")

            if videoItem.uploaded {
                cell.imageView?.image = UIImage(named: "video_camera_yellow")
            } else {
                cell.imageView?.image = UIImage(named: "video_camera_grey_wire")
            }

        case 2:
            cell = tableView.dequeueReusableCell(withIdentifier: "CourseVideoCell", for: indexPath)
            let videoItem = appDelegate.downloadedCourseVideos[indexPath.row]
            let date = videoItem.date?.tableFormatted
            cell.textLabel?.text = videoItem.displayName
            cell.detailTextLabel?.text = date
            let fileSize = self.otiGlobalFunctions.getFileSizeInMB(localFileUrl: fileManager.urlForVideoFile(videoItem: videoItem))
            cell.detailTextLabel?.text?.append(" (\(fileSize) MB)")
            
            let tempImage = UIImage(named: "videos")?.withRenderingMode(.alwaysTemplate)
            if videoItem.status == Status.DownloadComplete {
                cell.imageView?.image = tempImage
                cell.imageView?.tintColor = OTIColors.Yellow
            }

        default: ()
//            print("cellForRowAt Error")
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        
        self.selectedRow = indexPath
        
        switch indexPath.section {
        case 0:
            performSegue(withIdentifier: "ReviewedVideoPlayerSegueFromTable", sender: self)
        case 1:
            performSegue(withIdentifier: "RecordedVideoPlayerSegueFromTable", sender: self)
        case 2:
            let videoItem = appDelegate.downloadedCourseVideos[indexPath.row]

            guard let videoURL = fileManager.urlForVideoFile(videoItem: videoItem) else {
                otiGlobalFunctions.simpleAlert(title: "File not found", message: "The video file to play could not be found", viewController: self)
                return
            }
            
            let avPlayer = AVPlayer(url: videoURL)
            let avVC = AVPlayerViewController()
            avVC.delegate = self
            avVC.player = avPlayer
            present(avVC, animated: true, completion: {
                avPlayer.play()
            })
            
        default: ()
//            print("didSelectRowAt Error")
        }
    }
    
    func tableView(_ tableView: UITableView, editActionsForRowAt indexPath: IndexPath) -> [UITableViewRowAction]? {
        
        let upload = UITableViewRowAction(style: .normal, title: "Upload") { action, index in
            
            let videoItem = self.appDelegate.recordedVideos[indexPath.row]
            self.otiUpload.presentUploadAlert(fileName: videoItem.fileName!, shownFromRecordingScene: false)
            tableView.setEditing(false, animated: true)
        }
        upload.backgroundColor = OTIColors.Yellow
        
        let delete = UITableViewRowAction(style: .destructive, title: "Delete") { action, index in
            switch indexPath.section {
            case 0:
                let videoItem = self.appDelegate.videoReviews[indexPath.row]
                            videoItem.deleteLocalVideo()
                if self.otiGlobalFunctions.fileExistOnHost(filename: videoItem.fileName!) {
                    videoItem.existsLocally = false
                } else {
                    self.appDelegate.videoReviews.remove(at: indexPath.row)
                    tableView.deleteRows(at: [indexPath], with: .left)
                }
                
            case 1:
                self.appDelegate.recordedVideos[indexPath.row].deleteLocalVideo()
                self.appDelegate.recordedVideos.remove(at: indexPath.row)
                tableView.deleteRows(at: [indexPath], with: .left)
                
            case 2:
                self.appDelegate.downloadedCourseVideos[indexPath.row].deleteLocalVideo()
                self.appDelegate.downloadedCourseVideos.remove(at: indexPath.row)
                tableView.deleteRows(at: [indexPath], with: .left)
                
            default: ()
//                print("editActionsForRowAt Error")
            }
            tableView.reloadData()
        }
        delete.backgroundColor = UIColor.red
        
        var actionArray = [delete]
        switch indexPath.section {
        case 1:
            actionArray.append(upload)
        default: ()
//            print("actionArray count: \(actionArray.count)")
        }
        return actionArray
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        
        let numberOfDownloadedVideos = appDelegate.downloadedCourseVideos.count
        var sectionTitle = ""
        switch section {
        case 0:
            sectionTitle = "Video Reviews"
        case 1:
            sectionTitle = "Recorded Videos"
        case 2:
            sectionTitle = "Downloaded Course Videos"
            sectionTitle.append(" (\(numberOfDownloadedVideos))")
        default: ()
//            print("sectionTitle Error")
        }
        self.appDelegate.saveVideoArrays()
        return sectionTitle
    }
    
    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
//        print(#function)
        
//        if self.appDelegate.videoReviewDownloadInProgress && self.downloadButton != nil {
//            return
//        }
        
            if let button = view.subviews.last {
                if button.isKind(of: UIButton.self) {
                    button.removeFromSuperview()
                }
            }
        
        if appDelegate.videoReviews.contains(where: {$0.existsLocally == false}) || self.appDelegate.videoReviewDownloadInProgress {
            if section == 0 {
                self.downloadButton = UIButton(frame: CGRect(x: 0, y: 0, width: 22, height: 22))
                self.downloadButton?.setImage(UIImage(named: "refresh_symbol"), for: .normal)
                self.downloadButton?.addTarget(self, action: #selector(self.refreshButtonTapped), for: .touchUpInside)
                view.addSubview(self.downloadButton!)

                // Place button on far right margin of header
                self.downloadButton?.translatesAutoresizingMaskIntoConstraints = false
                self.downloadButton?.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor).isActive = true
                self.downloadButton?.bottomAnchor.constraint(equalTo: view.layoutMarginsGuide.bottomAnchor).isActive = true
                
                if self.appDelegate.videoReviewDownloadInProgress {
                    self.animateRefreshButton()
                }
            }
        }
    }
    
        
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        
        if segue.identifier!.contains("VideoPlayerSegueFromTable") {
            
            let playerVC = segue.destination as! VideoPlayerViewController
            playerVC.segueFromController = ViewControllerNames.VideosTable
            
            guard self.selectedRow != nil else {
                return
            }
            
            // TODO: simplify, make one super class: Video ?
            var videoItem: Any?
            if segue.identifier!.contains("Recorded") {
                 videoItem = appDelegate.recordedVideos[self.selectedRow!.row]
            } else {
                 videoItem = appDelegate.videoReviews[self.selectedRow!.row]
            }
            playerVC.videoItem = videoItem
        }
    }
    
    override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool {
        if identifier.contains("VideoPlayerSegueFromTable") {
            if self.selectedRow == nil {
                return false
            }
        }
        return true
    }
}

// MARK: - Extensions
extension DateFormatter {
    convenience init(dateFormat: String) {
        self.init()
        self.dateFormat =  dateFormat
    }
}

extension Date {
    struct Formatter {
        static let custom = DateFormatter(dateFormat: "dd MMM yyyy, HH:mm")
    }
    var tableFormatted: String {
        return Formatter.custom.string(from: self)
    }
}




